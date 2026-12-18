-- Drop WatchersAlsoWatched_live(), the old way of finding the ports listed
-- under "People watching this port, also watch:".
--
-- It worked the answer out from watch_list_element on every call.  Since
-- updates-2026-10-17-watchers-also-watched.ddl, the website's function,
-- WatchersAlsoWatched(), reads the table watchers_also_watched instead, which
-- is rebuilt nightly.  The old function was kept only for checking the new
-- one and as a quick way back.  Nothing calls it.
--
-- PostgreSQL does not record which functions a function calls, so DROP would
-- succeed even if WatchersAlsoWatched() had been pointed back at the old
-- function, and port pages would then fail.  The check below looks for that
-- first, and stops without dropping anything.
--
-- Also removed from sp.txt.
--
-- To undo: run the CREATE FUNCTION WatchersAlsoWatched_live statement from
-- updates-2026-10-17-watchers-also-watched.ddl (only that statement).

\set ON_ERROR_STOP on

BEGIN;

SET LOCAL ROLE postgres;

DO $$
DECLARE
  l_callers text;
BEGIN
  SELECT string_agg(oid::regprocedure::text, ', ')
    INTO l_callers
    FROM pg_proc
   WHERE prosrc ILIKE '%watchersalsowatched\_live%'
     AND proname <> 'watchersalsowatched_live';

  IF l_callers IS NOT NULL THEN
    RAISE EXCEPTION 'WatchersAlsoWatched_live() is still called by: %', l_callers;
  END IF;
END
$$;

DROP FUNCTION IF EXISTS WatchersAlsoWatched_live(int);

COMMIT;
