-- Reactivate port subdirectories that were marked deleted but have files again
--
-- Before the 2021 move to git, FreshPorts read the SVN commit emails.
-- When a commit removed the last file in a directory, SVN listed the
-- directory itself as deleted, and FreshPorts set that directory's
-- element.status to 'D'.  Example: on 2019-10-19, git commit 49e953a4
-- (commit_log message_id 201910192143.x9JLh02l077864@repo.freebsd.org)
-- removed the only patch in devel/emscripten/files/, so
-- /ports/head/devel/emscripten/files (element 942782) became 'D'.
--
-- Later commits added files to many of those directories again.  When a
-- file is added, ingress (modules/xml_munge_git.pm) sets that file to
-- 'A' but never looks at its parent directories, so they stayed 'D'.
-- The next emscripten commit to touch it (68f4c0d0) added a patch there,
-- and it has had files ever since, yet it is still 'D'.  On freshports.org (2026-12-09) 62925 active elements under
-- /ports/ sat directly below a deleted directory.
--
-- One visible symptom: the case-insensitive URL fallback in
-- rewrite/url-parser.php logs "Multiple matches found on case
-- insensitive search" when it finds two active elements and cannot tell
-- which one is live.
--
-- What this changes: a directory goes back to 'A' when all of these hold:
--   - it is 'D' and has an active child, or it is a 'D' ancestor of one
--     (e.g. files/ below a refilled files/foo/);
--   - it is inside a port, i.e. below /ports/head/<category>/<port>/ or
--     /ports/branches/<branch>/<category>/<port>/;
--   - that port's own directory is 'A'.
--
-- What this does not change:
--   - port directories themselves.  A port's status follows its
--     Makefile (check_siblings trigger in ri.txt), and ports.status
--     follows element.status (element_ports_status trigger).  Neither is
--     touched here.
--   - anything inside a deleted port.  Those are the opposite problem:
--     files left 'A' after their port was deleted, e.g.
--     /ports/head/astro/py-RO/Makefile.  That needs its own fix.
--   - anything outside /ports/ (src, doc: SVN-era leftovers).
--
-- Run as postgres, on each host's database (dvl first).
--
-- Undo: the ids changed are listed by the SELECT below.  Save that
-- output first if you may want to put them back to 'D'.

\set ON_ERROR_STOP on

BEGIN;

CREATE TEMP TABLE reactivate_dirs ON COMMIT DROP AS
WITH RECURSIVE up (id, parent_id) AS (
   -- deleted directories with at least one active child
   SELECT DISTINCT D.id, D.parent_id
     FROM element C
     JOIN element D ON D.id = C.parent_id
    WHERE C.status = 'A'
      AND D.status = 'D'
      AND D.directory_file_flag = 'D'
   UNION
   -- and their deleted ancestors
   SELECT A.id, A.parent_id
     FROM up
     JOIN element A ON A.id = up.parent_id
    WHERE A.status = 'D'
)
SELECT up.id,
       EP.pathname,
       substring(EP.pathname FROM '^(/ports/(?:head|branches/[^/]+)/[^/]+/[^/]+)/.+$') AS port_root
  FROM up
  JOIN element_pathname EP ON EP.element_id = up.id;

-- Keep only directories inside a port whose own directory is active,
-- and never a port directory itself.
DELETE FROM reactivate_dirs R
 WHERE R.port_root IS NULL
    OR EXISTS (SELECT 1 FROM ports P WHERE P.element_id = R.id)
    OR NOT EXISTS (SELECT 1
                     FROM element_pathname PEP
                     JOIN element          PE ON PE.id = PEP.element_id
                    WHERE PEP.pathname = R.port_root
                      AND PE.status    = 'A');

-- What is about to change.
SELECT count(*) AS directories_to_reactivate FROM reactivate_dirs;

SELECT id, pathname
  FROM reactivate_dirs
 ORDER BY pathname;

UPDATE element
   SET status = 'A'
 WHERE id IN (SELECT id FROM reactivate_dirs);

-- Should be 0: no deleted directory inside an active port still has an
-- active child.
SELECT count(*) AS still_deleted_with_active_child
  FROM element C
  JOIN element          D   ON D.id           = C.parent_id
  JOIN element_pathname EP  ON EP.element_id  = D.id
  JOIN element_pathname PEP ON PEP.pathname   = substring(EP.pathname FROM '^(/ports/(?:head|branches/[^/]+)/[^/]+/[^/]+)/.+$')
  JOIN element          PE  ON PE.id          = PEP.element_id
 WHERE C.status  = 'A'
   AND D.status  = 'D'
   AND PE.status = 'A'
   AND NOT EXISTS (SELECT 1 FROM ports P WHERE P.element_id = D.id);

COMMIT;
