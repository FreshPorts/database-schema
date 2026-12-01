-- Conflict links, stage 2 of 2: retire ports_conflicts_matches and drop
-- port_conflicts(), its refill function.
--
-- See https://github.com/FreshPorts/freshports/issues/103
--
-- Stage 1 (updates-2026-12-01-conflicts-matches-1-function.ddl) added
-- PortConflictMatches(), which works conflict matches out when a page
-- asks.  Nothing reads ports_conflicts_matches after that, so this:
--
--   1. drops port_conflicts(bigint, text).  It only ever filled this
--      table by hand, and it returns the table's row type, so it would
--      block the drop later.  Its source is in git (sp.txt history).
--   2. renames ports_conflicts_matches to zz_retired_ports_conflicts_matches,
--      with a comment starting 'Retired YYYY-MM-DD', the same way as
--      updates-2026-11-14-retire-unused-tables-1-rename.ddl.  Anything
--      still using the old name fails loudly instead of the data going away.
--
-- ports_conflicts and its trigger are not changed.
--
-- Order, per host: run this only AFTER that host runs the website release
-- which stops reading ports_conflicts_matches (Port::ConflictMatches() is
-- gone, and www/ports-conflicts.php uses PortConflictMatches()).  An older
-- website queries the table on every port page; after this, those pages
-- would fail.
--
-- It stops, changing nothing, if any function other than port_conflicts()
-- or any view mentions ports_conflicts_matches.  Running it twice is
-- harmless: the second run says the table is already retired.
--
-- Run as postgres:
--
--   psql -U postgres -f updates-2026-12-01-conflicts-matches-2-retire.ddl -d <db>
--
-- Drop the retired table no sooner than 30 days later:
--
--   DROP TABLE zz_retired_ports_conflicts_matches;
--
-- Undo, before that drop: rename it back, clear the comment, and recreate
-- port_conflicts() from sp.txt in git before this change.
--
--   ALTER TABLE zz_retired_ports_conflicts_matches RENAME TO ports_conflicts_matches;
--   COMMENT ON TABLE ports_conflicts_matches IS NULL;

\set ON_ERROR_STOP on

BEGIN;

SET LOCAL lock_timeout = '10s';

DO $retire$
DECLARE
	l_users text;
BEGIN
	IF to_regclass('public.ports_conflicts_matches') IS NULL THEN
		IF to_regclass('public.zz_retired_ports_conflicts_matches') IS NOT NULL THEN
			RAISE NOTICE 'ports_conflicts_matches is already retired; nothing to do';
		ELSE
			RAISE NOTICE 'ports_conflicts_matches is not in this database; nothing to do';
		END IF;
		DROP FUNCTION IF EXISTS port_conflicts(bigint, text);
		RETURN;
	END IF;

	SELECT string_agg(name, ', ' ORDER BY name)
	  INTO l_users
	  FROM (SELECT p.proname || '()' AS name
	          FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
	         WHERE n.nspname = 'public'
	           AND p.prosrc ILIKE '%ports_conflicts_matches%'
	           AND p.proname <> 'port_conflicts'
	        UNION
	        SELECT 'view ' || v.viewname
	          FROM pg_views v
	         WHERE v.schemaname = 'public'
	           AND v.definition ILIKE '%ports_conflicts_matches%') AS u;

	IF l_users IS NOT NULL THEN
		RAISE EXCEPTION 'not retiring ports_conflicts_matches: still used by %', l_users;
	END IF;

	DROP FUNCTION IF EXISTS port_conflicts(bigint, text);

	ALTER TABLE public.ports_conflicts_matches RENAME TO zz_retired_ports_conflicts_matches;

	EXECUTE format('COMMENT ON TABLE public.zz_retired_ports_conflicts_matches IS %L',
	               'Retired ' || to_char(current_date, 'YYYY-MM-DD')
	               || ': replaced by PortConflictMatches(); see https://github.com/FreshPorts/freshports/issues/103');

	RAISE NOTICE 'ports_conflicts_matches renamed to zz_retired_ports_conflicts_matches; port_conflicts() dropped';
END
$retire$;

COMMIT;
