-- Let the reading group read port_dependencies (FreshPorts/freshports#47).
--
-- What it does: grants SELECT on port_dependencies to the reading group.
-- Nothing else changes.
--
-- Why: compare-index.sh (ingress-scripts) connects as the host's reading
-- user, reading_<site>.  To find ports whose dependencies have gone stale,
-- it now compares port_dependencies with the dependencies in the ports
-- INDEX.  Without this grant, the whole nightly comparison fails with
-- "permission denied for table port_dependencies", and the version
-- comparison it also does is lost along with it.  That happened on dvl on
-- 2026-12-01.
--
-- Run this on every database before the compare-index.sh which reads
-- port_dependencies reaches that host.  Running it twice is harmless.
--

GRANT SELECT ON port_dependencies TO reading;
