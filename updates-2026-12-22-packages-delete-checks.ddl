-- Two checks before a package is called deleted
-- (follow-up to https://github.com/FreshPorts/freshports/issues/449)
--
-- 1. package_notifications_delete(), the trigger which records a deleted
--    package for the subscribers' mails, now skips a port which still has
--    another package in that repo.  A port has one package per flavor, so
--    when py311-foo went and py312-foo stayed, the mail said the port was
--    "deleted".
--
-- 2. PackagesDeleteForMissingRepos(), run once a day, deletes the packages of
--    repos which have been missing from pkg.freebsd.org for 7 days.  It looked
--    only at the time of the first check which failed (missing_since).  If one
--    check failed and the hourly checks then stopped, for a week of downtime
--    say, the next daily run would delete every package of that repo.  Now the
--    newest check must be at least 7 days after the first failed one, and from
--    the last day.
--
--    packages-delete-missing-repos.py needs no change.  With --grace-days 0
--    --dry-run it still lists every repo whose last check got no date, unless
--    that check is more than a day old.
--
-- Run as postgres, which owns both functions.  CREATE OR REPLACE keeps the
-- owner, the grants and the trigger.  No rows change.
--
-- Also in ri.txt (1) and sp.txt (2).
--
-- To undo, restore the previous versions from ri.txt and sp.txt before this
-- change.

\set ON_ERROR_STOP on

BEGIN;

SET LOCAL ROLE postgres;

CREATE OR REPLACE FUNCTION package_notifications_delete() RETURNS TRIGGER AS $$
   BEGIN
        -- by definition, this is a delete
        --
        -- Skip the row when its ABI or port is gone: deleting an ABI (see
        -- refresh-abi.sh) or a port cascades to packages, and the insert
        -- would fail the foreign keys on package_notifications, e.g.
        -- Key (abi_id)=(24) is not present in table "abi".
        -- re https://github.com/FreshPorts/freshports/issues/642
        --
        -- This used to test NEW.abi_id.  NEW is always NULL in a DELETE
        -- trigger, so no delete was ever recorded and subscribers never
        -- saw "delete" in their package notifications.
        -- re https://github.com/FreshPorts/freshports/issues/449
        --
        -- Skip it too while the port still has a package in this repo.  A
        -- port can have several, one per flavor (py311-foo, py312-foo), and
        -- when one goes the port has not left the repo build, which is what
        -- "delete" tells subscribers.  This is an AFTER trigger, so every
        -- row the statement deletes is already gone when this looks.
        --
        IF EXISTS (SELECT 1 FROM abi   WHERE id = OLD.abi_id)
       AND EXISTS (SELECT 1 FROM ports WHERE id = OLD.port_id)
       AND NOT EXISTS (SELECT 1
                         FROM packages
                        WHERE port_id     = OLD.port_id
                          AND abi_id      = OLD.abi_id
                          AND package_set = OLD.package_set) THEN
                insert into package_notifications(abi_id, package_set, port_id, action, version_previous)
                values (OLD.abi_id, OLD.package_set, OLD.port_id, 'delete', OLD.package_version)
                ON CONFLICT ON CONSTRAINT package_notifications_abi_set_port_idx DO NOTHING;
        END IF;

        RETURN OLD;
   END
$$ LANGUAGE 'plpgsql';

CREATE OR REPLACE FUNCTION PackagesDeleteForMissingRepos(a_grace interval DEFAULT '7 days')
    RETURNS TABLE(abi_name text, package_set package_sets, missing_since timestamp with time zone, deletes integer)
    LANGUAGE sql
    VOLATILE
AS $BODY$
  -- Delete the packages rows of every repo which has had no date from
  -- pkg.freebsd.org (see packages_last_checked.missing_since) for longer
  -- than a_grace.  One package_imports row is written for each repo, so the
  -- deletion shows in the import history.  Returns one row per repo.
  -- re https://github.com/FreshPorts/freshports/issues/449
  --
  -- missing_since alone does not show that a repo stayed missing: when the
  -- hourly checks stop (a host which is down, no network), it keeps its
  -- value and grows old with nobody looking.  So the newest check must be at
  -- least a_grace after the first one which got no date, and be from the
  -- last day.  A check which gets a date sets missing_since to NULL.
  WITH gone AS (
    DELETE FROM packages P
     USING packages_last_checked PLC
     WHERE PLC.abi_id        = P.abi_id
       AND PLC.package_set   = P.package_set
       AND PLC.last_checked >= PLC.missing_since + a_grace
       AND PLC.last_checked >  CURRENT_TIMESTAMP - interval '1 day'
    RETURNING P.abi_id, P.package_set
  ),
  counts AS (
    SELECT abi_id, package_set, count(*)::integer AS deletes
      FROM gone
     GROUP BY abi_id, package_set
  ),
  logged AS (
    INSERT INTO package_imports (abi_id, package_set, date, inserts, updates, deletes, last_checked, repo_date, import_date, processed_date)
    SELECT C.abi_id, C.package_set, CURRENT_TIMESTAMP, 0, 0, C.deletes,
           PLC.last_checked, PLC.repo_date, PLC.import_date, CURRENT_TIMESTAMP
      FROM counts C
      JOIN packages_last_checked PLC ON PLC.abi_id = C.abi_id AND PLC.package_set = C.package_set
  )
  SELECT abi.name, C.package_set, PLC.missing_since, C.deletes
    FROM counts C
    JOIN abi                       ON abi.id = C.abi_id
    JOIN packages_last_checked PLC ON PLC.abi_id = C.abi_id AND PLC.package_set = C.package_set
   ORDER BY abi.name, C.package_set;
$BODY$;

COMMENT ON FUNCTION PackagesDeleteForMissingRepos(interval) IS 'Deletes the packages rows of repos missing from pkg.freebsd.org for longer than the interval (packages_last_checked.missing_since), as long as the hourly checks are still running (last_checked), logs each in package_imports, returns abi_name, package_set, missing_since, deletes. Called daily by packages-delete-missing-repos.py. See https://github.com/FreshPorts/freshports/issues/449';

COMMIT;
