-- Add graph 33, "Time From Commit To FreshPorts"
-- (https://github.com/FreshPorts/freshports/issues/141)
--
-- This row puts the graph in the menu on graphs2.php, which draws it in the
-- browser, as it does graphs 31 and 32.  The query is not in the row: it is
-- in www/generate_content.php, under the label used here.
--
-- Run this AFTER the www release which has that query.  Before it, choosing
-- the graph would draw nothing, and graphs.php would list a graph which
-- graph.php cannot draw.
--
-- The id is given, not taken from the sequence, because graphs.php and
-- graph.php leave the graph out by its number.  If a host already has a
-- graph 33, this stops with an error and changes nothing.
--
-- Run as postgres, on each host's database (dvl first).
--
-- To undo: DELETE FROM graphs WHERE id = 33;

\set ON_ERROR_STOP on

BEGIN;

INSERT INTO graphs (id, title, query, label, is_clickable, json)
VALUES (33, 'Time From Commit To FreshPorts', '', 'commitDelay()', false, true);

-- keep the sequence ahead of the ids in use
SELECT setval('graphs_id_seq', (SELECT max(id) FROM graphs));

COMMIT;
