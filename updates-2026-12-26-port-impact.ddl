-- port_impact: how many ports need each port, at every level
-- (https://github.com/FreshPorts/freshports/issues/581)
--
-- The page for a port lists the ports which need it directly.  A change can
-- reach much further: on 2026-12-26, 882 ports needed textproc/libxml2
-- directly, and 9,036 needed it installed once their own dependencies were
-- followed.  Working that out takes up to 5 seconds for one port, so the
-- numbers are stored.
--
-- One row for each active port on head which something needs, or which is on
-- a watch list.  scripts/port_impact_update.pl (ingress-scripts) fills it,
-- run daily by daily/239.fp_port_impact (periodics,
-- fp_port_impact_enable="YES").  /port-impact.php and the port pages show it.
--
-- Run this before the ingress-scripts and www releases which use it.  The
-- table starts out empty.
--
-- Also in createdb.sql and permissions.sql.
--
-- To undo:
--   DROP TABLE port_impact;

\set ON_ERROR_STOP on

BEGIN;

-- Everything created here must be owned by postgres, whoever runs this file.
-- LOCAL: the role goes back to what it was at the end of the transaction.
SET LOCAL ROLE postgres;

CREATE TABLE port_impact (
    port_id      integer NOT NULL,
    direct       integer NOT NULL,
    to_run       integer NOT NULL,
    to_build     integer NOT NULL,
    watch_lists  integer NOT NULL,
    CONSTRAINT port_impact_pkey PRIMARY KEY (port_id),
    CONSTRAINT port_impact_port_id_fkey FOREIGN KEY (port_id) REFERENCES ports(id) ON DELETE CASCADE
);

COMMENT ON TABLE  port_impact             IS 'How many active ports on head need each port.  Filled daily by scripts/port_impact_update.pl.  Default options only, no test dependencies.';
COMMENT ON COLUMN port_impact.direct      IS 'Ports which have this port as a dependency of their own';
COMMENT ON COLUMN port_impact.to_run      IS 'Ports whose package needs this port installed, at every level: library and runtime dependencies';
COMMENT ON COLUMN port_impact.to_build    IS 'Ports which need this port to be built from source, at every level: all dependencies except test.  Includes those in to_run.';
COMMENT ON COLUMN port_impact.watch_lists IS 'Watch lists which contain this port';

GRANT SELECT                         ON port_impact TO GROUP www;
GRANT SELECT, INSERT, UPDATE, DELETE ON port_impact TO GROUP commits;
GRANT SELECT                         ON port_impact TO reading;
GRANT SELECT                         ON port_impact TO rsyncer;

COMMIT;
