-- ports_categories_set(): always keep the port's own category, and clear
-- the cache for the categories a port has just joined
--
-- See https://github.com/FreshPorts/freshports/issues/750
-- and https://github.com/FreshPorts/freshports/issues/17
--
-- Two row-level AFTER UPDATE triggers on ports fire on the same event:
--
--   ports_clear_cache       queues cache_clearing_ports rows by joining
--                           through ports_categories
--   ports_ports_categories  (this function) rebuilds ports_categories from
--                           ports.categories, the port's CATEGORIES text
--
-- PostgreSQL fires them in name order, so ports_clear_cache runs first and
-- sees the old ports_categories rows.  When a port's CATEGORIES changed,
-- the categories it left were cleared, but a category it joined (often a
-- virtual one) kept a stale cached page until something else in that
-- category changed: days, for a quiet category.
--
-- Also, the rows were built only from ports.categories.  If that was NULL,
-- or did not name the port's own directory category, the port had no row
-- for ports.category_id.  ports_clear_cache then queued nothing at all for
-- it, and missing-port-categories.sh mailed about it hourly (issue #17).
--
-- What changes:
--
--   1. The port's own category (ports.category_id) always gets a row.
--   2. After rebuilding the rows, the function queues cache_clearing_ports
--      for every category the port is now in and, if it queued anything,
--      sends NOTIFY port_updated, which fp-listen acts on.  Rows already
--      queued by ports_clear_cache (the categories the port was in before)
--      hit the (category, port) constraint and are skipped, so when the
--      categories did not change this adds nothing and sends no NOTIFY.
--      On INSERT, ports_clear_cache does not fire; this now queues the new
--      port's categories, so a new port shows up on its category pages
--      without waiting for something else to clear them.
--   3. CATEGORIES is split with string_to_array and empty names are
--      skipped, instead of stopping at the first empty name, so two spaces
--      in a row no longer drop the categories after them.
--
-- Unchanged: rows are rebuilt on every INSERT and UPDATE, so a missing row
-- is still repaired the next time the port is updated for any reason; a
-- category named in CATEGORIES that does not exist is still created with
-- 'no description supplied' (see updates-2026-11-29-virtual-category-
-- descriptions.ddl); the trigger itself is not changed.
--
-- What anyone sees: nothing until a port is next inserted or updated by
-- commit processing.  Then the pages of any category it has just joined
-- are rebuilt.  Running this .ddl updates no rows and clears no cache.
--
-- Run as postgres, so the function stays owned by postgres.
--
-- Also in ri.txt.
--
-- To undo: run the previous definition of ports_categories_set() from
-- ri.txt as of the commit before this one.

\set ON_ERROR_STOP on

BEGIN;

CREATE OR REPLACE FUNCTION ports_categories_set() RETURNS TRIGGER AS $$
   DECLARE
      l_category      text;
      l_category_id   int8;
      l_row_count     bigint;
   BEGIN
      DELETE
        FROM ports_categories
       WHERE port_id = NEW.id;

      -- the port's own category, whatever CATEGORIES says
      INSERT INTO ports_categories (port_id, category_id)
           VALUES (NEW.id, NEW.category_id)
      ON CONFLICT DO NOTHING;

      IF NEW.categories IS NOT NULL THEN
         -- let us not get carried away: at most 100 names
         FOR l_category IN
            SELECT name
              FROM unnest(string_to_array(NEW.categories, ' ')) WITH ORDINALITY AS t(name, n)
             WHERE name <> ''
             ORDER BY n
             LIMIT 100
         LOOP
            SELECT id
              INTO l_category_id
              FROM categories
             WHERE name = l_category;

            IF NOT FOUND THEN
               RAISE NOTICE ' we need to create category % ', l_category;
               l_category_id := CreateCategory(l_category, 'no description supplied', FALSE);
            END IF;

            INSERT INTO ports_categories (port_id, category_id)
                 VALUES (NEW.id, l_category_id)
            ON CONFLICT DO NOTHING;
         END LOOP;
      END IF;

      -- ports_clear_cache ran before us and saw the old rows; queue the
      -- current ones.  Those it already queued are skipped by the constraint.
      INSERT INTO cache_clearing_ports (port_id, category, port)
        SELECT PA.id   AS port_id,
               C.name  AS category,
               PA.name AS port
          FROM ports_all        PA,
               ports_categories PC,
               categories       C
         WHERE PA.id = NEW.id
           AND PA.id = PC.port_id
           AND C.id  = PC.category_id
      ON CONFLICT ON CONSTRAINT cache_clearing_ports_category_port_idx DO NOTHING;

      GET DIAGNOSTICS l_row_count = ROW_COUNT;
      IF l_row_count > 0 THEN
         NOTIFY port_updated;
      END IF;

      RETURN NEW;
   END
$$ LANGUAGE 'plpgsql';

COMMIT;
