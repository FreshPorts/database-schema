-- Delete the wip, paralell and python:2.7 categories (follows FreshPorts/freshports#265).
--
-- What it does: removes three virtual categories that are not real ports
-- categories.  None of them is in VALID_CATEGORIES in Mk/bsd.port.mk, and
-- no Makefile in the ports tree lists them in CATEGORIES (checked
-- 2026-11-28).  They came from old ports whose CATEGORIES line had a typo
-- (paralell for parallel) or a value that does not belong there
-- (python:2.7, wip).  They show on /categories.php as categories.
-- On 2026-11-28 they were in these databases:
--
--   wip        test, stage, r720-02, x8dtu
--   paralell   dvl, dev, r720-02, x8dtu, prod
--   python:2.7 dvl, dev, r720-02, x8dtu, prod
--
-- Why it also changes ports rows: the trigger ports_ports_categories
-- (function ports_categories_set) runs on every UPDATE of a ports row.
-- It reads ports.categories, the port's CATEGORIES text, and creates any
-- category named there that does not exist.  Deleting only the
-- categories row would bring it back the next time one of those ports
-- is updated for any reason.  So, for each name, this script:
--
--   1. removes that word from ports.categories on every port which has
--      it.  The UPDATE fires the usual ports triggers: ports_categories
--      is rebuilt without the word, and those ports' pages are queued
--      for cache clearing.
--   2. deletes the categories row.  Any ports_categories rows still
--      pointing at it are removed with it (ON DELETE CASCADE); the
--      script reports how many.
--
-- It refuses, with an error and no changes, if any port has one of these
-- as its primary category (ports.category_id): deleting the category
-- would delete that port and its commit history (ON DELETE CASCADE).
-- Virtual categories should never be primary, so this is only a guard.
--
-- Every FreshPorts database is separate (dvl, dev, test, stage, r720-02,
-- x8dtu, prod).  Run this once on each, as postgres, in the order
-- dvl -> dev -> test -> stage -> r720-02 -> x8dtu -> prod:
--
--   psql -U postgres -d <db> -f updates-2026-11-28-delete-junk-virtual-categories.ddl
--
-- It is safe to run more than once: a name not found is reported with a
-- NOTICE and skipped.  Everything runs in one transaction.
--
-- Undo: the NOTICEs print each deleted categories row and, for each port
-- changed, its id and its old categories text.  Put those back with
-- UPDATE ports SET categories = '<old text>' WHERE id = <id>; for each
-- port.  That UPDATE recreates the category by itself (with a new id
-- and 'no description supplied'), which is how these rows were made in
-- the first place.

\set ON_ERROR_STOP on

BEGIN;

-- don't queue behind a long-running query; fail and try again later
SET LOCAL lock_timeout = '10s';

DO $delete_junk_categories$
DECLARE
	l_names   CONSTANT text[] := ARRAY['wip', 'paralell', 'python:2.7'];
	l_name    text;
	l_cat     categories%ROWTYPE;
	l_primary bigint;
	l_port    record;
	l_ports   bigint;
	l_stale   bigint;
BEGIN
	FOREACH l_name IN ARRAY l_names LOOP
		SELECT * INTO l_cat FROM categories WHERE name = l_name;

		IF NOT FOUND THEN
			RAISE NOTICE 'category % not found: already deleted, or never in this database', l_name;
			CONTINUE;
		END IF;

		SELECT count(*) INTO l_primary FROM ports WHERE category_id = l_cat.id;

		IF l_primary > 0 THEN
			RAISE EXCEPTION 'category % (id %) is the primary category of % ports; deleting it would delete them too.  Nothing changed.',
				l_name, l_cat.id, l_primary;
		END IF;

		-- 1. take the word out of each port's CATEGORIES text.  The text
		--    is split on white space and compared word by word, so
		--    'python:2.7' needs no regex escaping and 'python' is untouched.
		l_ports := 0;
		FOR l_port IN
			SELECT id, categories
			  FROM ports
			 WHERE l_name = ANY (regexp_split_to_array(btrim(categories), '\s+'))
			 ORDER BY id
		LOOP
			UPDATE ports
			   SET categories = NULLIF(array_to_string(array_remove(regexp_split_to_array(btrim(l_port.categories), '\s+'), l_name), ' '), '')
			 WHERE id = l_port.id;

			l_ports := l_ports + 1;
			RAISE NOTICE 'category %: port id=% old categories=%',
				l_name, l_port.id, quote_literal(l_port.categories);
		END LOOP;

		-- 2. what still points at it after the trigger rebuilt
		--    ports_categories; these go with the category
		SELECT count(*) INTO l_stale FROM ports_categories WHERE category_id = l_cat.id;

		DELETE FROM categories WHERE id = l_cat.id;

		RAISE NOTICE 'deleted category: id=% is_primary=% element_id=% name=% description=% (% ports changed, % other ports_categories rows removed)',
			l_cat.id, l_cat.is_primary, l_cat.element_id, quote_literal(l_cat.name), quote_literal(l_cat.description),
			l_ports, l_stale;
	END LOOP;
END
$delete_junk_categories$;

-- what is left: expect 0 rows.  This is only a report; COMMIT runs next.
SELECT id, name
  FROM categories
 WHERE name IN ('wip', 'paralell', 'python:2.7');

COMMIT;
