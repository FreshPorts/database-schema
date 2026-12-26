-- Package build statistics for the status page
-- (https://github.com/FreshPorts/freshports/issues/286)
--
-- GetPackageBuildStats() gives, for each ABI and package set: the number of
-- builds in the past year, the average number of days between them, and how
-- many packages a typical build adds, updates, and removes.  /--/status/
-- shows it.
--
-- www could not read package_imports, so it gets SELECT.  The function runs
-- as the caller, as GetPackageStatus() does.
--
-- Run as postgres, on every database, before the www release which uses it.
-- Without the function, that page leaves the table out.  No rows change.
--
-- Also in sp.txt and permissions.sql.
--
-- To undo:
--   DROP FUNCTION GetPackageBuildStats();
--   REVOKE SELECT ON package_imports FROM www;

\set ON_ERROR_STOP on

BEGIN;

SET LOCAL ROLE postgres;

CREATE OR REPLACE FUNCTION GetPackageBuildStats() RETURNS TABLE (abi_name text,
package_set text, builds bigint, days_between numeric, added bigint, updated bigint, removed bigint) AS $$
   -- One row for each ABI and package set with a build in the past year.
   -- added, updated, and removed are medians: the first import of an ABI adds
   -- every package, and the first build of a new quarterly branch changes
   -- thousands, which would distort an average.
   --
   -- A build is a distinct repo_date.  A repo imported twice counts once.
   -- The rows written by PackagesDeleteForMissingRepos() have no repo_date,
   -- so they are not counted.
   --
   -- re https://github.com/FreshPorts/freshports/issues/286
   WITH build AS (
      SELECT abi_id,
             package_set,
             repo_date,
             sum(inserts) AS inserts,
             sum(updates) AS updates,
             sum(deletes) AS deletes
        FROM package_imports
       WHERE repo_date > CURRENT_TIMESTAMP - interval '1 year'
       GROUP BY abi_id, package_set, repo_date
   )
   SELECT abi.name,
          build.package_set::text,
          count(*),
          round((extract(epoch FROM max(build.repo_date) - min(build.repo_date)) / 86400
                 / nullif(count(*) - 1, 0))::numeric, 1),
          percentile_disc(0.5) WITHIN GROUP (ORDER BY build.inserts),
          percentile_disc(0.5) WITHIN GROUP (ORDER BY build.updates),
          percentile_disc(0.5) WITHIN GROUP (ORDER BY build.deletes)
     FROM build JOIN abi ON abi.id = build.abi_id
 GROUP BY abi.name, build.package_set
 ORDER BY abi.name, build.package_set;
$$ LANGUAGE SQL STABLE;

GRANT SELECT ON package_imports TO www;

COMMIT;
