-- Conflict links, stage 1 of 2: trigram indexes on ports, and
-- PortConflictMatches(), which the website calls to link each CONFLICTS,
-- CONFLICTS_BUILD and CONFLICTS_INSTALL entry to the ports it matches.
--
-- See https://github.com/FreshPorts/freshports/issues/103
--
-- Before this, matches came from the table ports_conflicts_matches.  Only
-- a manual refill ever filled it (last done on dev in 2018), so the
-- website's "Conflicts Matches" list was stale and stayed switched off,
-- while every port page still queried the table.  The refill function,
-- port_conflicts(), tested each pattern against every package name ever
-- committed (commit_log_ports), took about 35 s, and matched deleted
-- ports and long-gone versions.
--
-- PortConflictMatches(port_id) works the matches out when it is called,
-- against live ports on head (ports_active) only, so there is nothing to
-- keep up to date.  For each entry in the port's CONFLICTS* values it
-- returns the entry, as written in the Makefile, and each port whose
-- package name, or package name-version, the entry matches.  An entry
-- such as glx-utils matches the package name; libbfd-[0-9]* matches the
-- name-version.  This is how pkg reads them: by package name, never by
-- origin.  The port itself is left out.  An entry which matches nothing
-- returns no row; that is normal when the conflicting port has been
-- deleted (devel/binutils and libbfd, on 2026-12-01).
--
-- The entries are read from the ports row itself, not from
-- ports_conflicts, so the result always agrees with what the page shows.
-- Each one is turned into a regex with glob_to_regex(), the same function
-- the ports_conflicts trigger uses, and looked up with its own query.
-- That query has the regex written into it (EXECUTE format(... %L)) so
-- that PostgreSQL plans it for that regex and uses the indexes below.  A
-- first version, one SQL query joining the entries to ports_active, did
-- not: about 1.5 s per port on dvl.  An entry which is not a valid
-- pattern is skipped with a WARNING; the other entries still match.
--
-- Speed: the two GIN trigram indexes let PostgreSQL find the matching
-- rows without testing every row of ports.  For devel/binutils on dvl:
-- 548 ms cold and 92 ms warm without them, 1.2 ms with them.  pg_trgm
-- is already in use (ports_depends_build_trgm_idx and others), so CREATE
-- EXTENSION IF NOT EXISTS below is a no-op.  The expression index matches only
-- a query written exactly as package_name || '-' || version, which is
-- how PortConflictMatches() writes it.
--
-- Building the indexes locks ports against writes for a few seconds, so
-- don't run this while a commit is being processed.  lock_timeout makes
-- it give up, rather than queue behind one; just run it again.
--
-- Order, per host: run this BEFORE the website release which calls
-- PortConflictMatches() reaches that host.  Until then nothing calls it.
-- (That website release can also be deployed first, with
-- CONFLICTS_LINK_TO_PORTS set to false in constants.local.php; it then
-- shows the entries unlinked and does not call the function.)
-- Stage 2, updates-2026-12-01-conflicts-matches-2-retire.ddl, comes
-- after that release.
--
-- Run as postgres, so the function and indexes are owned by postgres:
--
--   psql -U postgres -f updates-2026-12-01-conflicts-matches-1-function.ddl -d <db>
--
-- Running it twice is harmless.
--
-- Undo:
--
--   DROP FUNCTION IF EXISTS PortConflictMatches(integer);
--   DROP INDEX IF EXISTS ports_package_name_trgm_idx;
--   DROP INDEX IF EXISTS ports_package_name_version_trgm_idx;

\set ON_ERROR_STOP on

BEGIN;

SET LOCAL lock_timeout = '10s';

CREATE EXTENSION IF NOT EXISTS pg_trgm;

CREATE INDEX IF NOT EXISTS ports_package_name_trgm_idx
    ON ports USING gin (package_name gin_trgm_ops);

CREATE INDEX IF NOT EXISTS ports_package_name_version_trgm_idx
    ON ports USING gin ((package_name || '-' || version) gin_trgm_ops);

CREATE OR REPLACE FUNCTION PortConflictMatches(integer)
RETURNS TABLE (conflicts_type text, item text, category text, port text)
    LANGUAGE plpgsql STABLE
    AS $$
  DECLARE
    a_port_id ALIAS FOR $1;

    r       record;
    l_regex text;
  BEGIN
    FOR r IN
      SELECT DISTINCT T.type, I.entry
        FROM ports P,
             LATERAL (VALUES ('conflicts',         P.conflicts),
                             ('conflicts_build',   P.conflicts_build),
                             ('conflicts_install', P.conflicts_install)) AS T(type, value),
             regexp_split_to_table(T.value, E'\\s+') AS I(entry)
       WHERE P.id = a_port_id
         AND I.entry <> ''
       ORDER BY 1, 2
    LOOP
      l_regex := '^(' || glob_to_regex(r.entry) || ')$';

      -- The regex goes into the query text, not a parameter, so that each
      -- query is planned for it and can use the trigram indexes on ports.
      -- With a parameter, or a join, the planner may scan all of ports
      -- instead: about 1.5 s per port on dvl, against about 1 ms.
      BEGIN
        RETURN QUERY EXECUTE format(
          'SELECT %L::text, %L::text, PA.category::text, PA.name::text
             FROM ports_active PA
            WHERE PA.id <> %s
              AND (PA.package_name                      ~ %L
                OR PA.package_name || ''-'' || PA.version ~ %L)
            ORDER BY 3, 4',
          r.type, r.entry, a_port_id, l_regex, l_regex);
      EXCEPTION
        WHEN invalid_regular_expression THEN
          RAISE WARNING 'PortConflictMatches(%): skipping %, not a valid pattern: %', a_port_id, r.entry, SQLERRM;
      END;
    END LOOP;
  END;
$$;

COMMENT ON FUNCTION PortConflictMatches(integer) IS
  'For each CONFLICTS, CONFLICTS_BUILD and CONFLICTS_INSTALL entry of a port: the live head ports whose package name or name-version it matches. Used by the website for the conflict links. See https://github.com/FreshPorts/freshports/issues/103';

COMMIT;
