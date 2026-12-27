-- port_dependencies_arch: dependencies which differ from amd64 on another
-- architecture (FreshPorts/freshports#752)
--
-- port_dependencies holds what each port needs on amd64.  This table holds
-- only what is different on each other arch: a row with present = true is a
-- dependency that arch has and amd64 does not; present = false is one amd64
-- has and that arch does not.  A port with no differences has no rows.
--
-- For example, on aarch64 security/hashcat has a BUILD dependency on
-- devel/sse2neon (present = true), and devel/libvirt has no RUN dependency on
-- sysutils/dmidecode (present = false).
--
-- Default dependencies only.  Dependencies which come with a changed option
-- (port_dependencies_options, #15) are known for amd64 only.
--
-- amd64 is never stored here: the CHECK constraint refuses it.
--
-- They are kept out of port_dependencies on purpose: compare-index.sh
-- compares that table with the ports INDEX, which is built on amd64.
--
-- Filled by FreshPorts::Port (port_dependencies_arch.pm) whenever a port is
-- refreshed, for each arch in $FreshPorts::Config::DependencyArches, and for
-- every port, over and over, by scripts/recheck-arch-depends.sh.  Until
-- either has run, the table is empty and no page changes.
--
-- Cache clearing: a row added or deleted queues the pages of both ports, by
-- the functions port_dependencies already uses (they read only port_id and
-- port_id_dependent_upon, which this table has).  The trigger function on
-- ports, port_dependencies_clear_cache(), is replaced: when a port changes,
-- it now also queues the ports in this table which it depends upon.
--
-- Run as postgres, before the website, modules and jail script which use it.
-- Grants are also in permissions.sql; triggers are also in ri.txt.
--
-- To undo, first load port_dependencies_clear_cache() as it was (from
-- updates-2026-12-02-port-dependencies-options.ddl), then
-- DROP TABLE port_dependencies_arch;

BEGIN;

-- Everything created here must be owned by postgres, whoever runs this file.
-- LOCAL: the role goes back to what it was at the end of the transaction.
SET LOCAL ROLE postgres;

CREATE TABLE port_dependencies_arch (
    port_id integer NOT NULL,
    port_id_dependent_upon integer NOT NULL,
    dependency_type character(1) NOT NULL,
    arch text NOT NULL,
    present boolean NOT NULL,
    CONSTRAINT port_dependencies_arch_not_amd64 CHECK (arch <> 'amd64')
);

ALTER TABLE ONLY port_dependencies_arch
    ADD CONSTRAINT port_dependencies_arch_pkey PRIMARY KEY (port_id, port_id_dependent_upon, dependency_type, arch);

CREATE INDEX port_dependencies_arch_upon_idx ON port_dependencies_arch USING btree (port_id_dependent_upon);

ALTER TABLE ONLY port_dependencies_arch
    ADD CONSTRAINT port_dependencies_arch_port_id_dependent_upon_fkey FOREIGN KEY (port_id_dependent_upon) REFERENCES ports(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY port_dependencies_arch
    ADD CONSTRAINT port_dependencies_arch_port_id_fkey FOREIGN KEY (port_id) REFERENCES ports(id) ON UPDATE CASCADE ON DELETE CASCADE;

COMMENT ON TABLE  port_dependencies_arch                 IS 'default dependencies which differ from amd64 on another arch (#752)';
COMMENT ON COLUMN port_dependencies_arch.dependency_type IS 'as in port_dependencies: A B E F L P R T';
COMMENT ON COLUMN port_dependencies_arch.arch            IS 'the arch, as in ARCH: aarch64, i386, ...; never amd64';
COMMENT ON COLUMN port_dependencies_arch.present         IS 'true: this arch has the dependency and amd64 does not; false: amd64 has it and this arch does not';

GRANT SELECT                         ON port_dependencies_arch         TO GROUP www;
GRANT SELECT, INSERT, UPDATE, DELETE ON port_dependencies_arch         TO GROUP commits;
GRANT SELECT                         ON port_dependencies_arch         TO reading;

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
                     WHERE port_id = NEW.id
                     UNION
                    SELECT port_id_dependent_upon
                      FROM port_dependencies_arch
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
                     WHERE port_id = OLD.id
                     UNION
                    SELECT port_id_dependent_upon
                      FROM port_dependencies_arch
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

-- port_dependencies_arch has the same two id columns, so the same functions serve it
  DROP TRIGGER IF EXISTS port_dependencies_arch_insert_clear_cache ON port_dependencies_arch;
CREATE TRIGGER port_dependencies_arch_insert_clear_cache
    AFTER INSERT ON port_dependencies_arch
    FOR EACH ROW
    EXECUTE PROCEDURE port_dependencies_insert_clear_cache();

  DROP TRIGGER IF EXISTS port_dependencies_arch_delete_clear_cache ON port_dependencies_arch;
CREATE TRIGGER port_dependencies_arch_delete_clear_cache
    AFTER DELETE ON port_dependencies_arch
    FOR EACH ROW
    EXECUTE PROCEDURE port_dependencies_delete_clear_cache();

COMMIT;
