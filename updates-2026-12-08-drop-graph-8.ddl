-- Drop graph 8, "Largest commits (number of files)" (#374)
--
-- graph.php has refused to draw graph 8 for years ("Sorry, graph 8 is
-- broken"), and graphs.php has hidden it since 2.16.42.  Its query
-- joined every row of commit_log_elements to commit_log before picking
-- the 20 largest commits, too slow to draw on a page request, and the
-- 2022 attempt to fix it put the columns in the wrong order for
-- graph.php (label, value, URL).  It is not being fixed; remove it.
--
-- Graphs 31 and 32 stay: they are hidden from graphs.php too, but
-- graphs2.php draws them from their rows here (json = true).
--
-- Run this BEFORE the www release that takes graph 8 out of
-- www/graphs/graph.php and www/graphs.php.  Otherwise, on that host,
-- graphs.php would list graph 8 again and graph.php would run its old
-- query.  After this, graph.php?id=8 gets "GRAPH: invalid id".
--
-- Nothing refers to graphs.id: no foreign keys.
--
-- Run as postgres, on each host's database (dvl first).

\set ON_ERROR_STOP on

BEGIN;

SELECT id, title FROM graphs WHERE id = 8;

DELETE FROM graphs WHERE id = 8;

COMMIT;
