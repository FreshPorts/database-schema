-- Remove the stray /ports/branches/main tree (#366)
--
-- Until modules commit ce41a74 (2023-03-22, modules 2.0.23), the
-- slave-port refresh looked ports up under /ports/branches/main/ instead
-- of /ports/head/.  Each lookup that found nothing created a new element
-- there, and a new port row for it.  The website only ever reads
-- /ports/head/, so these rows are never shown.  ce41a74 stopped new ones
-- being made; this removes the ones left behind.
--
-- On freshports.dvl (2026-12-08) the tree was 4404 elements and 1323
-- ports.  No commit refers to any of them: commit_log_ports,
-- commit_log_elements and commit_log_ports_elements all have 0 rows for
-- the tree.  This file checks that again and stops if any do.
--
-- 19 watch list entries pointed at /ports/branches/main ports.  Where the
-- same watch list does not already have the /ports/head/ copy of that
-- port, the entry is moved to it, so nobody loses a watch.  The rest are
-- removed with the tree.  Each removal raises a
-- "into watch_list_element_delete" NOTICE and queues a cache clear for
-- that port's page; both are expected.
--
-- Deleting the top /ports/branches/main element removes everything
-- below it: element.parent_id is ON DELETE CASCADE, and the
-- on_delete_remove_children trigger does the same.  ports,
-- element_pathname, ports_categories, ports_origin, ports_conflicts and
-- package_flavors rows go with them (all ON DELETE CASCADE).
--
-- The /ports/branches/<year>Q<n> quarterly branches are not touched.
--
-- Run as postgres, on each host's database (dvl first).
--
-- There is no undo short of restoring from a backup.  The rows are never
-- read, so there should be nothing to undo.

\set ON_ERROR_STOP on

BEGIN;

-- Stop if any commit refers to the tree.
DO $$
DECLARE
   l_count bigint;
BEGIN
   SELECT count(*) INTO l_count
     FROM commit_log_ports CLP
     JOIN ports            P  ON P.id          = CLP.port_id
     JOIN element_pathname EP ON EP.element_id = P.element_id
    WHERE EP.pathname LIKE '/ports/branches/main/%';
   IF l_count > 0 THEN
      RAISE EXCEPTION 'commit_log_ports has % rows for /ports/branches/main ports; not removing', l_count;
   END IF;

   SELECT count(*) INTO l_count
     FROM commit_log_elements CLE
     JOIN element_pathname    EP ON EP.element_id = CLE.element_id
    WHERE EP.pathname = '/ports/branches/main'
       OR EP.pathname LIKE '/ports/branches/main/%';
   IF l_count > 0 THEN
      RAISE EXCEPTION 'commit_log_elements has % rows for /ports/branches/main; not removing', l_count;
   END IF;

   SELECT count(*) INTO l_count
     FROM commit_log_ports_elements CLPE
     JOIN element_pathname          EP ON EP.element_id = CLPE.element_id
    WHERE EP.pathname = '/ports/branches/main'
       OR EP.pathname LIKE '/ports/branches/main/%';
   IF l_count > 0 THEN
      RAISE EXCEPTION 'commit_log_ports_elements has % rows for /ports/branches/main; not removing', l_count;
   END IF;
END $$;

-- What is about to go.
SELECT count(*) AS elements_to_remove
  FROM element_pathname
 WHERE pathname = '/ports/branches/main'
    OR pathname LIKE '/ports/branches/main/%';

-- Move watches to the /ports/head/ copy of the port, unless that watch
-- list already has it.
UPDATE watch_list_element WLE
   SET element_id = H.element_id
  FROM element_pathname EP,
       element_pathname H
 WHERE EP.element_id = WLE.element_id
   AND EP.pathname LIKE '/ports/branches/main/%'
   AND H.pathname    = replace(EP.pathname, '/ports/branches/main/', '/ports/head/')
   AND NOT EXISTS (SELECT 1
                     FROM watch_list_element W2
                    WHERE W2.watch_list_id = WLE.watch_list_id
                      AND W2.element_id    = H.element_id);

-- Remove the tree.
DELETE FROM element
 WHERE id = (SELECT element_id
               FROM element_pathname
              WHERE pathname = '/ports/branches/main');

-- Both should be 0.
SELECT (SELECT count(*)
          FROM element_pathname
         WHERE pathname = '/ports/branches/main'
            OR pathname LIKE '/ports/branches/main/%') AS elements_left,
       (SELECT count(*)
          FROM watch_list_element WLE
          JOIN element_pathname   EP ON EP.element_id = WLE.element_id
         WHERE EP.pathname LIKE '/ports/branches/main/%') AS watches_left;

COMMIT;
