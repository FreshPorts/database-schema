-- let the ingress scripts' reading user read sanity_test_failures
--
-- find-missing-depends.sh (ingress-scripts) lists the ports whose sanity test
-- failed because a dependency did not exist yet, and now does, so they can be
-- refreshed and the dependency saved.  To find them it reads
-- sanity_test_failures, which reading could not do.  It connects as the
-- DBUSER in config.sh, a member of reading, as compare-index.sh does.
--
-- Run as postgres, on every database, before the ingress-scripts release
-- with find-missing-depends.sh reaches that host.

grant select on sanity_test_failures to reading;
