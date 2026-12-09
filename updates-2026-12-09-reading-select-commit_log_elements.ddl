-- let the ingress scripts' reading user read commit_log_elements
--
-- find-mk-uses-ports.sh (ingress-scripts, FreshPorts/freshports#131) lists
-- the ports a recent commit to Mk/Uses/ may have changed, so they can be
-- refreshed.  To find those commits it reads commit_log_elements, which only
-- commits, www and freshsource_ro could read.  It connects as the DBUSER in
-- config.sh, a member of reading, as compare-index.sh does.
--
-- Run as postgres, on every database, before the ingress-scripts release
-- with find-mk-uses-ports.sh reaches that host.

grant select on commit_log_elements to reading;
