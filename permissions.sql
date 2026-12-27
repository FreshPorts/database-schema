--
-- $Id: POSTGRESQL.sql,v 1.7 2011-02-06 14:53:45 dan Exp $
--
-- Copyright (c) 1998-2006 DVL Software Limited
--

--
-- users, groups, permissions for postgresql
--

--
-- for the http server
--


-- DO THIS BEFORE YOU LOAD THE DATA






-- DO THIS AFTER YOU LOAD THE DATA
--
-- select access only
--
grant select on commit_log                     to group www;
grant select on commit_log_branches            to group www;
grant select on commit_log_elements            to group www;
grant select on commit_log_port_elements       to group www;
grant select on commit_log_ports_elements      to group www;
grant select on commit_log_ports               to group www;
grant select on commit_log_ports_ignore        to group www;
grant select on latest_commits                 to group www;
grant select on latest_commits_ports           to group www;
grant select on element                        to group www;
grant select on element_pathname               to group www;
grant select on element_revision               to group www;
grant select on ports                          to group www;
grant select on port_dependencies              to group www;
grant select on port_dependencies_arch         to group www;
grant select on port_dependencies_options      to group www;
grant select on ports_categories               to group www;
grant select on ports_active                   to group www;
grant select on ports_all                      to group www;
grant select on ports_moved                    to group www;
grant select on ports_updating                 to group www;
grant select on ports_updating_ports_xref      to group www;
grant select on ports_vulnerable               to group www;
grant select on sanity_test_failures           to group www;
grant select on system                         to group www;
grant select on system_branch                  to group www;
grant select on system_branch_element_revision to group www;
grant select on tasks                          to group www;
grant select on user_tasks                     to group www;

grant select on commit_log_ports_vuxml         to group www;
grant select on vuxml                          to group www;
grant select on vuxml_affected                 to group www;
grant select on vuxml_import                   to group www;
grant select on vuxml_names                    to group www;
grant select on vuxml_ranges                   to group www;
grant select on vuxml_references               to group www;


--
-- select, update
--
grant select, insert on cache_clearing_ports        to group www;
grant select, update on cache_clearing_ports_id_seq to group www;

grant select, insert on cache_clearing_dates        to group www;
grant select, update on cache_clearing_dates_id_seq to group www;


grant select, update on categories                  to group www;
grant select, insert, delete on category_stats      to group www;

grant select, insert, delete on user_password_reset to group www;

--
-- select, insert, update
--

grant select, insert, update on users          to group www;
grant select,         update on users_id_seq   to group www;

grant select, insert, update, delete on announcements              to group www;
grant update on announcements_id_seq                               to group www;
grant select, insert, delete, update on committer_notify           to group www;
grant select, insert, update         on security_notice            to group www;
grant select, insert, delete, update on watch_list                 to group www;
grant select, insert, delete, update on watch_list_staging         to group www;
grant select,                 update on watch_list_staging_id_seq  to group www;

grant select, insert, delete, update on commits_flagged            to group www;

--
-- select, insert, update, delete
--

grant select, insert, update, delete on watch_list_element             to group www;
grant select,         update         on watch_list_id_seq              to group www;

--
-- select, delete
--

grant select, insert,         delete on user_confirmations             to group www;

grant insert                         on watch_list_staging_log         to group www;
grant update                         on watch_list_staging_log_id_seq  to group www;


grant select                         on watch_notice                   to group www;

grant select                         on graphs                         to group www;
grant select                         on daily_stats                    to group www;
grant select                         on daily_stats_data               to group www;
grant select                         on watchers_also_watched          to group www;
grant select                         on category_history               to group www;
grant select                         on port_impact                    to group www;
grant select                         on port_upstream                  to group www;
grant select                         on supported_releases             to group www;

grant select                         on report_frequency               to group www;
grant select                         on reports                        to group www;
grant select, update, delete, insert on report_subscriptions           to group www;
grant select                         on report_log                     to group www;

--
-- no access
--

-- watch_notice_id_seq            to group www;
-- watch_notice_log               to group www;
-- watch_notice_log_id_seq        to group www;


--
-- for scripts etc
--


--
-- select access only
--
grant select                         on announcements                  to group commits;
grant select, insert, update         on cache_clearing_ports           to group commits;
grant select, update                 on cache_clearing_ports_id_seq    to group commits;
grant select, insert, update         on cache_clearing_dates           to group commits;
grant select, update                 on cache_clearing_dates_id_seq    to group commits;
grant select, insert, update         on categories                     to group commits;
grant select, update                 on categories_id_seq              to group commits;
grant select, insert, update, delete on commit_log                     to group commits;
grant select, update                 on commit_log_id_seq              to group commits;

grant select, insert, update, delete on commit_log_branches            to group commits;


grant select, insert, update, delete on commit_log_elements            to group commits;
grant select, update                 on commit_log_elements_id_seq     to group commits;
grant select, update                 on commit_log_id_seq              to group commits;
grant select, insert, update, delete on commit_log_port_elements       to group commits;
grant select, insert, update, delete on commit_log_ports_elements      to group commits;
grant select, insert, update, delete on commit_log_ports               to group commits;
grant select, insert                 on commit_log_ports_ignore        to group commits;

grant select, insert,         delete on latest_commits                 to group commits;
grant select, insert,         delete on latest_commits_ports           to group commits;
grant select                         on commits_recent                 to group commits;
grant select                         on commits_recent_ports           to group commits;

grant select                         on committer_notify               to group commits;

grant select, insert, update, delete on element                        to group commits;
grant select, insert, update, delete on element_pathname               to group commits;

grant select, update                 on element_id_seq                 to group commits;
grant select, insert, update, delete on element_revision               to group commits;

grant select, insert, update, delete on ports                          to group commits;
grant select, insert, update, delete on port_dependencies              to group commits;
grant select, insert, update, delete on port_dependencies_arch         to group commits;
grant select, insert, update, delete on port_dependencies_options      to group commits;
grant select, update                 on ports_id_seq                   to group commits;
grant select, insert, update, delete on ports_all                      to group commits;
grant select, insert, update, delete on ports_categories               to group commits;
grant select                         on security_notice                to group commits;

--
-- mostly for use only by ~/scripts/ports_categories-populate.pl
--
grant select                         on ports_active                   to group commits;

grant select, insert, update, delete on ports_vulnerable               to group commits;

grant select, insert, update, delete on system                         to group commits;
grant select, insert, update, delete on system_branch                  to group commits;
grant select, update                 on system_branch_id_seq           to group commits;
grant select, insert, update, delete on system_branch_element_revision to group commits;

grant select on users              to group commits;
grant select on watch_list         to group commits;
grant select on watch_list_element to group commits;
grant select, insert, update, delete on watchers_also_watched                to group commits;
grant select, insert, update, delete on watchers_also_watched_excluded_lists to group commits;
grant select, insert, update, delete on watchers_also_watched_queue          to group commits;
grant select, insert, update, delete on category_history                     to group commits;
grant select, insert, update, delete on port_impact                          to group commits;
grant select, insert, update, delete on port_upstream                        to group commits;
grant select, insert, update, delete on supported_releases                   to group commits;

grant select, insert, update on watch_notice_log to group commits;
grant select, insert, update on watch_notice     to group commits;

grant insert                         on watch_notice_log               to group commits;
grant update                         on watch_notice_log_id_seq        to group commits;

grant ALL on ports_check           to group commits;
grant update on ports_check_id_seq to group commits;

grant select                         on daily_stats                    to group commits;
grant insert                         on daily_stats_data               to group commits;
grant update                         on daily_stats_data_seq           to group commits;

grant select                         on report_frequency               to group commits;
grant select                         on reports                        to group commits;
grant select                         on report_subscriptions           to group commits;
grant select, insert                 on report_log                     to group commits;
grant update                         on report_log_id_seq              to group commits;
grant select                         on report_log_latest              to group commits;

grant select, insert, delete, update on ports_moved                    to group commits;
grant update                         on ports_moved_id_seq             to group commits;

grant insert        on sanity_test_failures           to group commits;
grant update         on sanity_test_failures_id_seq           to group commits;


grant insert, delete, update         on ports_updating                 to group commits;
grant update                         on ports_updating_id_seq          to group commits;
grant select, insert, delete, update on ports_updating_ports_xref      to group commits;

grant insert, delete, select,update  on vuxml                          to group commits;
grant update                         on vuxml_id_seq                   to group commits;

grant insert, select                 on vuxml_affected                 to group commits;
grant update                         on vuxml_affected_id_seq          to group commits;

grant insert, select                 on vuxml_names                    to group commits;
grant update                         on vuxml_names_id_seq             to group commits;

grant insert                         on vuxml_ranges                   to group commits;
grant update                         on vuxml_ranges_id_seq            to group commits;

grant insert                         on vuxml_references               to group commits;
grant update                         on vuxml_references_id_seq        to group commits;

grant insert, select                 on vuxml_ranges                   to group commits;
grant update                         on vuxml_ranges_id_seq            to group commits;

grant insert, delete, select         on commit_log_ports_vuxml         to group commits;
grant update                         on commit_log_ports_vuxml_id_seq  to group commits;

grant select, delete                 on user_password_reset            to group commits;


--
-- the READING group only needs to read some things.
--

GRANT SELECT                         ON commit_log                     TO GROUP reading;
GRANT SELECT                         ON commit_log_branches            TO GROUP reading;
GRANT SELECT                         ON commit_log_ports               TO GROUP reading;
GRANT SELECT                         ON element                        TO GROUP reading;
GRANT SELECT                         ON ports                          TO GROUP reading;
GRANT SELECT                         ON ports_active                   TO GROUP reading;
GRANT SELECT                         ON ports_categories               TO GROUP reading;
GRANT SELECT                         ON ports_vulnerable               TO GROUP reading;
GRANT SELECT                         ON report_subscriptions           TO GROUP reading;
GRANT SELECT                         ON system_branch                  TO GROUP reading;
GRANT SELECT                         ON users                          TO GROUP reading;

--
-- For statistics gathering
--
grant insert                         on page_load_detail               to group www;
grant update                         on page_load_detail_id_seq        to group www;

grant select, delete                 on page_load_detail               to group commits;

-- select + update: PageLoadSummaryUpdate() does INSERT ... ON CONFLICT DO UPDATE
grant select, insert, update         on page_load_summary              to group commits;
grant update                         on page_load_summary_id_seq       to group commits;


-- 
-- for the fp-listen daemon
--



GRANT select ON listen_for           TO GROUP listening;
GRANT select, delete ON cache_clearing_ports TO GROUP listening;
GRANT select, delete ON cache_clearing_dates TO GROUP listening;
GRANT select, delete ON cache_clearing_files TO GROUP listening;
GRANT select, delete ON cache_clearing_commits TO GROUP listening;

-- fp-listen 2.1.0 takes a row off the queue before removing the cached files,
-- and puts it back when they could not all be removed
GRANT insert ON cache_clearing_ports, cache_clearing_files,
                cache_clearing_dates, cache_clearing_commits TO GROUP listening;
GRANT usage ON SEQUENCE cache_clearing_ports_id_seq,
                        cache_clearing_dates_id_seq TO GROUP listening;

-- for the session schema

--grant select, insert,         delete on session_variables              to group commits;


-- For FreshSource database access


grant select on system              to freshsource_ro;
grant select on latest_commits      to freshsource_ro;
grant select on security_notice     to freshsource_ro;
grant select on element             to freshsource_ro;
grant select on commit_log_elements to freshsource_ro;
grant select on commit_log          to freshsource_ro;
grant select on repo                to freshsource_ro;
grant select on users               to freshsource_ro;
grant select on watch_notice        to freshsource_ro;
grant select on watch_list_element  to freshsource_ro;
grant select on watch_list          to freshsource_ro;
grant select on watch_list          to freshsource_ro;

-- grant update (cookie)    on users   to freshsource_ro;
-- grant update (lastlogin) on users   to freshsource_ro;

-- For monitoring, e.g. nagios

grant select on cache_clearing_dates to group reporting;
grant select on cache_clearing_ports to group reporting;

grant reporting to nagios;


-- for the packages table

-- CREATE ROLE packaging;
GRANT SELECT, INSERT         ON abi                   TO packaging;
GRANT SELECT                 ON element               TO packaging;
GRANT SELECT                 ON element_pathname      TO packaging;
GRANT INSERT                 ON package_imports       TO packaging;
GRANT SELECT, UPDATE, INSERT, DELETE ON packages      TO packaging;
GRANT SELECT, INSERT, DELETE ON ports                 TO packaging;
GRANT SELECT                 ON ports_origin          TO packaging;
GRANT SELECT                 ON system_branch         TO packaging;
GRANT SELECT, UPDATE, INSERT, DELETE, TRUNCATE ON packages_raw  TO packaging;

GRANT SELECT, UPDATE         ON packages_last_checked TO packaging;

GRANT SELECT                 ON packages              TO www;
GRANT SELECT                 ON package_imports       TO www;
GRANT SELECT                 ON abi                   TO www;
GRANT SELECT                 ON abi                   TO www;
GRANT SELECT                 ON packages_last_checked TO reporting;
GRANT SELECT, INSERT, UPDATE ON ports_origin          TO commits;

GRANT SELECT                 ON categories            TO reading;

-- for report subscriptions

GRANT SELECT, INSERT, DELETE ON report_subscriptions_abi to www;
GRANT SELECT                 ON announcements            to reading;
GRANT SELECT                 ON package_notifications    to reading;
GRANT SELECT                 ON report_subscriptions_abi to reading;
GRANT SELECT                 ON abi                      to reading;
GRANT SELECT                 ON watch_list_element       to reading;
GRANT SELECT                 ON watchers_also_watched    to reading;
GRANT SELECT                 ON category_history         to reading;
GRANT SELECT                 ON port_impact              to reading;
GRANT SELECT                 ON port_upstream            to reading;
GRANT SELECT                 ON supported_releases       to reading;
GRANT SELECT                 ON watch_list               to reading;
GRANT SELECT                 ON port_dependencies        to reading;
GRANT SELECT                 ON port_dependencies_arch   to reading;
GRANT SELECT                 ON port_dependencies_options to reading;
GRANT SELECT                 ON commit_log_elements      to reading;
GRANT SELECT                 ON sanity_test_failures     to reading;
-- the triggers on packages write here with the rights of whoever changes packages
GRANT SELECT, INSERT, UPDATE, DELETE, TRUNCATE ON package_notifications TO packaging;
GRANT INSERT                 ON report_log_package_notifications        TO reading;
GRANT SELECT, UPDATE         ON report_log_package_notifications_id_seq TO reading;
GRANT INSERT                 ON packages_last_checked TO abi_maintenance;

-- for ABI maintenance
-- create role abi_maintenance;
-- create role abi_maintainer in role abi_maintenance login password 'foo';
grant insert, delete, select, update on abi to abi_maintenance;


-- for user_cookie

-- re https://github.com/FreshPorts/freshports/issues/574
--
-- select for login
-- insert for new user
-- update for each time we see that cooke, we boost the date - not yet implemented
-- delete for www/delete-account.php
--
GRANT SELECT, INSERT, UPDATE, DELETE                 ON user_cookie       to www;

-- the daily purge of login cookies unused for 120 days, run by the ingress
-- scripts (purge_old_password_tokens.pl calls user_cookie_purge())
-- (updates-2026-12-15-user-cookie-purge.ddl)
GRANT SELECT, DELETE                                 ON user_cookie       to group commits;

-- TOTP two-factor login, re https://github.com/FreshPorts/freshports/issues/749
-- (updates-2026-12-12-user-totp.ddl)
--
GRANT SELECT, INSERT, UPDATE, DELETE ON user_totp          TO GROUP www;
GRANT SELECT, INSERT, UPDATE, DELETE ON user_totp_recovery TO GROUP www;
GRANT SELECT, INSERT, UPDATE, DELETE ON user_login_pending TO GROUP www;

-- passkey (WebAuthn) second factor, re https://github.com/FreshPorts/freshports/issues/758
-- (updates-2026-12-13-user-passkey.ddl)
--
GRANT SELECT, INSERT, UPDATE, DELETE ON user_passkey            TO GROUP www;
GRANT SELECT, INSERT, UPDATE, DELETE ON user_webauthn_challenge TO GROUP www;
