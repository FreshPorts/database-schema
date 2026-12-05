-- port_dependencies_options: dependencies which a port has only when one of
-- its options is changed from the default (FreshPorts/freshports#15)
--
-- port_dependencies holds what each port needs with its options at their
-- defaults.  This table holds what one changed option adds.  For example,
-- enabling LDAP in security/gnupg adds databases/openldap26-client.  The
-- website lists these under "This port is required by", naming the option.
--
-- They are kept out of port_dependencies on purpose: compare-index.sh
-- compares that table with the ports INDEX, which holds only default
-- dependencies, and would report every one of these rows as stale.
--
-- One row per port, dependency, type and option.  Each option is changed on
-- its own, so a dependency which needs two changed options is not found.
--
-- Filled by FreshPorts::Port (port_dependencies_options.pm) whenever a port
-- is refreshed, and for existing ports by scripts/set-option-depends.pl.
-- Until either has run, the table is empty and no page changes.
--
-- Cache clearing: a row added or deleted queues the pages of both ports, by
-- the functions port_dependencies already uses.  The trigger function on
-- ports, port_dependencies_clear_cache(), is replaced: when a port changes,
-- it now also queues the ports in this table which it depends upon.
--
-- Run as postgres, before the website, modules and jail script which use it.
-- Grants are also in permissions.sql; triggers are also in ri.txt.
--
-- To undo, first load port_dependencies_clear_cache() as it was, then
-- DROP TABLE port_dependencies_options;

BEGIN;

-- Everything created here must be owned by postgres, whoever runs this file.
-- LOCAL: the role goes back to what it was at the end of the transaction.
SET LOCAL ROLE postgres;

CREATE TABLE port_dependencies_options (
    port_id integer NOT NULL,
    port_id_dependent_upon integer NOT NULL,
    dependency_type character(1) NOT NULL,
    option_name text NOT NULL,
    when_enabled boolean NOT NULL
);

ALTER TABLE ONLY port_dependencies_options
    ADD CONSTRAINT port_dependencies_options_pkey PRIMARY KEY (port_id, port_id_dependent_upon, dependency_type, option_name);

CREATE INDEX port_dependencies_options_upon_idx ON port_dependencies_options USING btree (port_id_dependent_upon);

ALTER TABLE ONLY port_dependencies_options
    ADD CONSTRAINT port_dependencies_options_port_id_dependent_upon_fkey FOREIGN KEY (port_id_dependent_upon) REFERENCES ports(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY port_dependencies_options
    ADD CONSTRAINT port_dependencies_options_port_id_fkey FOREIGN KEY (port_id) REFERENCES ports(id) ON UPDATE CASCADE ON DELETE CASCADE;

COMMENT ON TABLE  port_dependencies_options                 IS 'dependencies a port has only when one of its options is changed from its default (#15)';
COMMENT ON COLUMN port_dependencies_options.dependency_type IS 'as in port_dependencies: A B E F L P R T';
COMMENT ON COLUMN port_dependencies_options.option_name     IS 'the option which, changed on its own, adds the dependency';
COMMENT ON COLUMN port_dependencies_options.when_enabled    IS 'true: the dependency comes with enabling the option; false: with disabling it';

GRANT SELECT                         ON port_dependencies_options TO GROUP www;
GRANT SELECT, INSERT, UPDATE, DELETE ON port_dependencies_options TO GROUP commits;
GRANT SELECT                         ON port_dependencies_options TO reading;

GRANT SELECT ON ALL TABLES    IN SCHEMA public TO rsyncer;
GRANT SELECT ON ALL SEQUENCES IN SCHEMA public TO rsyncer;

CREATE OR REPLACE FUNCTION port_dependencies_clear_cache() RETURNS TRIGGER AS $$
   DECLARE
      l_cache_clearing_ports_id   int8;
      l_port      text;
      l_category  text;
      l_row_count bigint;
   BEGIN
      IF TG_OP = 'UPDATE' OR TG_OP = 'INSERT' THEN

         INSERT INTO cache_clearing_ports (port_id, category, port)

            SELECT PA.id   AS port_id,
                   C.name  AS category,
                   PA.name AS port
              FROM (SELECT port_id_dependent_upon
                      FROM port_dependencies
                     WHERE port_id = NEW.id
                     UNION
                    SELECT port_id_dependent_upon
                      FROM port_dependencies_options
                     WHERE port_id = NEW.id) PD,
                   ports_all         PA,
                   ports_categories  PC,
                   categories        C
             WHERE PD.port_id_dependent_upon = PA.id
               AND PA.id                     = PC.port_id
               AND C.id                      = PC.category_id

         ON CONFLICT ON CONSTRAINT cache_clearing_ports_category_port_idx DO NOTHING;

         GET DIAGNOSTICS l_row_count = ROW_COUNT;
         IF l_row_count > 0 THEN
               NOTIFY port_updated;
         END IF;
      END IF;

      IF TG_OP = 'DELETE' THEN

         INSERT INTO cache_clearing_ports (port_id, category, port)

            SELECT PA.id   AS port_id,
                   C.name  AS category,
                   PA.name AS port
              FROM (SELECT port_id_dependent_upon
                      FROM port_dependencies
                     WHERE port_id = OLD.id
                     UNION
                    SELECT port_id_dependent_upon
                      FROM port_dependencies_options
                     WHERE port_id = OLD.id) PD,
                   ports_all         PA,
                   ports_categories  PC,
                   categories        C
             WHERE PD.port_id_dependent_upon = PA.id
               AND PA.id                     = PC.port_id
               AND C.id                      = PC.category_id

         ON CONFLICT ON CONSTRAINT cache_clearing_ports_category_port_idx DO NOTHING;

         GET DIAGNOSTICS l_row_count = ROW_COUNT;
         IF l_row_count > 0 THEN
               NOTIFY port_updated;
         END IF;

      END IF;

      -- when a port changes, add an entry to the cache clearing table
      RETURN NEW;
   END
$$ LANGUAGE 'plpgsql';

  DROP TRIGGER IF EXISTS port_dependencies_options_insert_clear_cache ON port_dependencies_options;
CREATE TRIGGER port_dependencies_options_insert_clear_cache
    AFTER INSERT ON port_dependencies_options
    FOR EACH ROW
    EXECUTE PROCEDURE port_dependencies_insert_clear_cache();

  DROP TRIGGER IF EXISTS port_dependencies_options_delete_clear_cache ON port_dependencies_options;
CREATE TRIGGER port_dependencies_options_delete_clear_cache
    AFTER DELETE ON port_dependencies_options
    FOR EACH ROW
    EXECUTE PROCEDURE port_dependencies_delete_clear_cache();

COMMIT;
