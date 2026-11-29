-- Delete the CVSROOT and Keywords rows from categories (FreshPorts/freshports#265).
--
-- What it does: removes two rows which are not categories.  CVSROOT and
-- Keywords are top-level directories in the ports repository.  Before
-- 2021-04-20, commit processing treated every top-level directory as a
-- category, so a commit touching CVSROOT/ or Keywords/ created a
-- category row for it.  They show up on /categories.php as categories
-- with "No description supplied (pkg/COMMENT not found)" and no ports.
--
-- They will not come back: since 2021-04-20,
-- ingress scripts get-list-of-current-categories.sh lists only top-level
-- directories whose name starts with a lower-case letter, and
-- verifyport.pm creates a category only for a name in that list.
--
-- Only the categories rows go.  The element rows for the CVSROOT and
-- Keywords directories stay: commits still refer to files under them,
-- and watch lists refer to elements, not categories.  Their
-- category_stats rows go with them (ON DELETE CASCADE).
--
-- ports.category_id and ports_categories.category_id are also
-- ON DELETE CASCADE, so deleting a category with ports in it would
-- delete those ports and their commit history.  This script refuses to
-- delete a category which has any ports or ports_categories rows; it
-- raises an error and changes nothing.
--
-- Every FreshPorts database is separate (dvl, dev, test, stage, r720-02,
-- x8dtu, prod).  Run this once on each, as postgres, in the order
-- dvl -> dev -> test -> stage -> r720-02 -> x8dtu -> prod:
--
--   psql -U postgres -d <db> -f updates-2026-11-28-delete-cvsroot-keywords-categories.ddl
--
-- It is safe to run more than once: a name not found is reported with a
-- NOTICE and skipped.  Everything runs in one transaction.
--
-- Undo: the NOTICE for each deleted row prints the whole row.  Put it
-- back with an INSERT INTO categories (id, is_primary, element_id, name,
-- description) VALUES (...) using those values.  category_stats fills
-- in again on the next refresh.

\set ON_ERROR_STOP on

BEGIN;

-- don't queue behind a long-running query; fail and try again later
SET LOCAL lock_timeout = '10s';

DO $delete_categories$
DECLARE
	l_names CONSTANT text[] := ARRAY['CVSROOT', 'Keywords'];
	l_name  text;
	l_cat   categories%ROWTYPE;
	l_ports bigint;
	l_pc    bigint;
BEGIN
	FOREACH l_name IN ARRAY l_names LOOP
		-- the name match is case-sensitive on purpose: there is no
		-- lower-case cvsroot or keywords category, and there must never
		-- be a chance of matching a real one
		SELECT * INTO l_cat FROM categories WHERE name = l_name;

		IF NOT FOUND THEN
			RAISE NOTICE 'category % not found: already deleted, or never in this database', l_name;
			CONTINUE;
		END IF;

		SELECT count(*) INTO l_ports FROM ports            WHERE category_id = l_cat.id;
		SELECT count(*) INTO l_pc    FROM ports_categories WHERE category_id = l_cat.id;

		IF l_ports > 0 OR l_pc > 0 THEN
			RAISE EXCEPTION 'category % (id %) has % ports and % ports_categories rows; deleting it would delete them too.  Nothing changed.',
				l_name, l_cat.id, l_ports, l_pc;
		END IF;

		DELETE FROM categories WHERE id = l_cat.id;

		RAISE NOTICE 'deleted category: id=% is_primary=% element_id=% name=% description=%',
			l_cat.id, l_cat.is_primary, l_cat.element_id, quote_literal(l_cat.name), quote_literal(l_cat.description);
	END LOOP;
END
$delete_categories$;

-- what is left: expect 0, as every real category name starts with a
-- lower-case letter.  Anything else is worth a look before COMMIT runs
-- next (Ctrl-C will not stop it; it is only a report).
SELECT count(*) AS categories_not_lower_case
  FROM categories
 WHERE name !~ '^[a-z]';

COMMIT;
