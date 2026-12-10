-- Mark files and directories inside deleted ports as deleted
--
-- When a port is deleted, FreshPorts sets the port's own directory
-- element to 'D' (modules/port.pm).  It does not always do the same to
-- the elements below it, so some of a deleted port's files and
-- subdirectories are still 'A'.  Example: astro/py-RO, replaced by
-- astro/py-ro.  /ports/head/astro/py-RO is 'D' but
-- /ports/head/astro/py-RO/Makefile (element 358925) is still 'A'.
--
-- One visible symptom: a request for /astro/py-ro/makefile (wrong case)
-- makes the website's case-insensitive URL fallback find two active
-- Makefiles, py-RO/Makefile and py-ro/Makefile.  It cannot tell which is
-- live, so it logs "Multiple matches found on case insensitive search"
-- and returns 404.
--
-- What this changes: every 'A' element below a port directory that is
-- 'D' becomes 'D'.  "Below" means at any depth: Makefile, distinfo,
-- files/, files/patch-*, and so on.
--
-- What this does not change:
--   - the port directories themselves (already 'D'), so ports.status and
--     the port pages are unchanged.  Marking a Makefile 'D' fires the
--     check_siblings trigger, which copies the Makefile's status to its
--     port directory; that is already 'D', so it does nothing.
--   - active ports, categories, and anything outside a port.
--   - commit history: commit_log_elements still refers to every element.
--
-- Check first: a deleted port whose Makefile is still 'A' could mean the
-- port directory is wrong, not the Makefile.  The second SELECT below
-- lists those ports.  Before running this for real, do a dry run (this
-- file with COMMIT changed to ROLLBACK) and check every /ports/head/
-- port in that list against a current ports tree: each should be
-- missing from the tree.  If one exists, its port directory is the wrong
-- one; stop and fix that port instead.
--
-- Run as postgres, on each host's database (dvl first).
--
-- Undo: the ids changed are listed by the last SELECT before the UPDATE.
-- Save that output first if you may want to put them back to 'A'.

\set ON_ERROR_STOP on

BEGIN;

CREATE TEMP TABLE deleted_port_children ON COMMIT DROP AS
WITH RECURSIVE down (id) AS (
   -- direct children of deleted port directories
   SELECT C.id
     FROM ports   P
     JOIN element PE ON PE.id       = P.element_id
     JOIN element C  ON C.parent_id = PE.id
    WHERE PE.status = 'D'
   UNION
   -- and everything below them
   SELECT C.id
     FROM down
     JOIN element C ON C.parent_id = down.id
)
SELECT E.id, EP.pathname
  FROM down
  JOIN element          E  ON E.id          = down.id
  JOIN element_pathname EP ON EP.element_id = E.id
 WHERE E.status = 'A';

-- What is about to change.
SELECT count(*) AS elements_to_delete FROM deleted_port_children;

-- Deleted ports whose Makefile is still active: check these against
-- the ports tree.  Each should be gone from the tree.
SELECT count(*) AS deleted_ports_with_active_makefile
  FROM deleted_port_children
 WHERE pathname ~'^/ports/(head|branches/[^/]+)/[^/]+/[^/]+/Makefile$';

SELECT regexp_replace(pathname, '/Makefile$', '') AS port_with_active_makefile
  FROM deleted_port_children
 WHERE pathname ~ '^/ports/(head|branches/[^/]+)/[^/]+/[^/]+/Makefile$'
 ORDER BY 1;

-- The undo list.
SELECT id, pathname
  FROM deleted_port_children
 ORDER BY pathname;

UPDATE element
   SET status = 'D'
 WHERE id IN (SELECT id FROM deleted_port_children);

-- Should be 0: no active element below a deleted port directory.
WITH RECURSIVE down (id) AS (
   SELECT C.id
     FROM ports   P
     JOIN element PE ON PE.id       = P.element_id
     JOIN element C  ON C.parent_id = PE.id
    WHERE PE.status = 'D'
   UNION
   SELECT C.id
     FROM down
     JOIN element C ON C.parent_id = down.id
)
SELECT count(*) AS still_active_in_deleted_ports
  FROM down
  JOIN element E ON E.id = down.id
 WHERE E.status = 'A';

COMMIT;
