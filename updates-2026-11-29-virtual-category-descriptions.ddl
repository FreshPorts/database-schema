-- Give virtual categories a real description (dlangille/freshports#27).
--
-- What it does: replaces the placeholder text 'no description supplied'
-- with a real description for 13 virtual categories.
--
-- Why they have the placeholder: a virtual category is never a directory
-- in the ports tree, so the ingress code never creates it.  It is
-- created by the trigger ports_ports_categories (function
-- ports_categories_set, in ri.txt) the first time a port lists it in
-- CATEGORIES, and that trigger always uses 'no description supplied'.
-- Primary categories are fine: they get COMMENT from their Makefile.
--
-- Where the text comes from: the table "Current List of Categories" in
-- the Porter's Handbook (doc repo,
-- documentation/content/en/books/porters-handbook/makefiles/_index.adoc,
-- read 2026-11-29), with the AsciiDoc link markup removed.  The
-- handbook does not list kde-plasma6lts; its text is based on the
-- comment for it in Mk/Uses/kde.mk ("part of Plasma 6 LTS release").
--
-- Not changed, because nothing documents them: kde-devel (in
-- Mk/Uses/kde.mk, but no port uses it), and erlang and kde-kde4 (no
-- longer used).  They keep the placeholder.
--
-- It only changes a row whose description is still exactly
-- 'no description supplied', so it never overwrites a description
-- someone has set.  A name that is not in this database, or already has
-- a description, is reported with a NOTICE and skipped.  The databases
-- differ a little in which categories they have, which is fine.
--
-- Every FreshPorts database is separate (dvl, dev, test, stage, r720-02,
-- x8dtu, prod).  Run this once on each, as postgres, in the order
-- dvl -> dev -> test -> stage -> r720-02 -> x8dtu -> prod:
--
--   psql -U postgres -f updates-2026-11-29-virtual-category-descriptions.ddl -d <db>
--
-- It is safe to run more than once.  Everything runs in one transaction.
--
-- Undo: UPDATE categories SET description = 'no description supplied'
-- WHERE name = '<name>'; for each name reported as updated.

\set ON_ERROR_STOP on

BEGIN;

-- don't queue behind a long-running query; fail and try again later
SET LOCAL lock_timeout = '10s';

CREATE TEMPORARY TABLE new_category_descriptions (
	name        text PRIMARY KEY,
	description text NOT NULL
) ON COMMIT DROP;

INSERT INTO new_category_descriptions (name, description) VALUES
	('budgie',           'Software related to the Budgie desktop environment.'),
	('docs',             'Meta-ports for FreeBSD documentation.'),
	('education',        'Education-related software.'),
	('enlightenment',    'Ports related to the Enlightenment window manager.'),
	('kde-applications', 'Applications from the KDE Project.'),
	('kde-frameworks',   'Add-on libraries from the KDE Project for programming with Qt.'),
	('kde-plasma',       'Desktop from the KDE Project.'),
	('kde-plasma6lts',   'Desktop from the KDE Project, Plasma 6 LTS release.'),
	('mate',             'Ports related to the MATE desktop environment, a fork of GNOME 2.'),
	('net-vpn',          'Virtual Private Network applications.'),
	('tcl',              'Ports that use Tcl to run.'),
	('tk',               'Ports that use Tk to run.'),
	('wayland',          'Ports to support the Wayland display server.');

DO $virtual_category_descriptions$
DECLARE
	l_new record;
	l_cat categories%ROWTYPE;
BEGIN
	FOR l_new IN SELECT name, description FROM new_category_descriptions ORDER BY name LOOP
		SELECT * INTO l_cat FROM categories WHERE name = l_new.name;

		IF NOT FOUND THEN
			RAISE NOTICE 'category % not found: never in this database', l_new.name;
		ELSIF l_cat.description IS DISTINCT FROM 'no description supplied' THEN
			RAISE NOTICE 'category % (id %) skipped: already has description %',
				l_new.name, l_cat.id, quote_literal(l_cat.description);
		ELSE
			UPDATE categories SET description = l_new.description WHERE id = l_cat.id;
			RAISE NOTICE 'category % (id %) updated: %', l_new.name, l_cat.id, quote_literal(l_new.description);
		END IF;
	END LOOP;
END
$virtual_category_descriptions$;

-- what still has the placeholder: expect only kde-devel, erlang and
-- kde-kde4, where this database has them.  This is only a report;
-- COMMIT runs next.
SELECT id, is_primary, name, description
  FROM categories
 WHERE description = 'no description supplied'
 ORDER BY name;

COMMIT;
