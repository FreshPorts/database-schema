-- Conflict links, stage 3: drop zz_retired_ports_conflicts_matches.
--
-- See https://github.com/FreshPorts/freshports/issues/103
--
-- Stage 2 (updates-2026-12-01-conflicts-matches-2-retire.ddl) renamed
-- ports_conflicts_matches to zz_retired_ports_conflicts_matches, because
-- PortConflictMatches() works the conflict matches out when a page asks.
-- This drops the renamed table, and nothing else.  Nothing anyone sees on
-- the website changes; the data in the table is gone for good.
--
-- updates-2026-11-14-retire-unused-tables-2-drop.ddl does not drop it: that
-- script has its own list of tables, and only reports this one as still
-- retired.
--
-- Run it once on each database, as postgres, no sooner than 30 days after
-- stage 2 ran there:
--
--   dvl, dev                              retired 2026-12-01, from 2026-12-31
--   test, stage, r720-02, x8dtu, prod     retired 2026-12-06, from 2027-01-05
--
--   psql -U postgres -f updates-2026-12-22-conflicts-matches-3-drop.ddl -d <db>
--
-- It stops with an error, changing nothing, if:
--   - the table's comment does not start 'Retired YYYY-MM-DD' (set by
--     stage 2), or that date is less than 30 days ago
--   - anything depends on the table, such as a view, a foreign key, or a
--     function which returns its row type.  DROP TABLE is used without
--     CASCADE, so PostgreSQL refuses.
--
-- Dropping the table also drops its foreign keys to ports and
-- ports_conflicts, which briefly locks those two tables; lock_timeout stops
-- it waiting behind commit processing.  If it times out, run it again.
--
-- Running it twice is harmless: the second run says there is nothing to do.
-- If the table was never retired, and still has its original name, it is
-- left alone.
--
-- Undo: there is none, other than restoring the table from a pg_dump taken
-- before this.

\set ON_ERROR_STOP on

BEGIN;

SET LOCAL lock_timeout = '10s';

DO $drop$
DECLARE
	l_min_days CONSTANT int := 30;
	l_table    regclass := to_regclass('public.zz_retired_ports_conflicts_matches');
	l_date     date;
	l_size     text;
BEGIN
	IF l_table IS NULL THEN
		IF to_regclass('public.ports_conflicts_matches') IS NOT NULL THEN
			RAISE NOTICE 'ports_conflicts_matches has not been retired in this database; left alone';
		ELSE
			RAISE NOTICE 'zz_retired_ports_conflicts_matches is not in this database; nothing to do';
		END IF;
		RETURN;
	END IF;

	l_date := substring(obj_description(l_table, 'pg_class') FROM '^Retired (\d{4}-\d{2}-\d{2})')::date;

	IF l_date IS NULL THEN
		RAISE EXCEPTION 'not dropping %: its comment does not start ''Retired YYYY-MM-DD''', l_table;
	END IF;

	IF current_date - l_date < l_min_days THEN
		RAISE EXCEPTION 'not dropping %: retired % (% days ago); wait until %',
			l_table, l_date, current_date - l_date, l_date + l_min_days;
	END IF;

	l_size := pg_size_pretty(pg_total_relation_size(l_table));

	DROP TABLE public.zz_retired_ports_conflicts_matches;

	RAISE NOTICE 'zz_retired_ports_conflicts_matches: dropped (retired %, %)', l_date, l_size;
END
$drop$;

COMMIT;
