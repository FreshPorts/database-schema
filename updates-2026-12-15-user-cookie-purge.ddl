-- Login cookies: delete rows unused for 120 days
--
-- Each login adds a row to user_cookie (user_set_cookie()).  A row goes away
-- only when that browser logs out, the password is changed or reset, the
-- first second factor is added, or the account is deleted.  A browser which
-- simply stops coming back (cookies cleared, a private window, an old
-- laptop) leaves its row behind for ever.  On prod on 2026-12-15, 6853 of
-- 10060 rows had not been used for over 120 days; the oldest last use was
-- 2024-07-02, soon after user_cookie was rebuilt (updates-2024-06-22).
--
-- Since updates-2026-12-14-user-cookie-sessions.ddl, user_fetch_by_cookie()
-- refuses a row unused for 120 days, so those rows already cannot log
-- anyone in.  user_cookie_purge() deletes them.  The daily periodic
-- 210.fp_purge_old_password_tokens runs it, through
-- scripts/purge_old_password_tokens.pl (ingress-scripts), which logs
-- "number of login cookies unused for 120 days purged: N".
--
-- expiry_timestamp holds the time of last use: each use overwrites it (see
-- user_fetch_by_cookie()).  Keep the 120 days in step with
-- user_fetch_by_cookie() and USER_COOKIE_EXPIRES (include/constants.php).
--
-- The ingress scripts connect as a member of group commits, which so far
-- had no rights on user_cookie: grant select and delete.
--
-- Needs updates-2026-12-14-user-cookie-sessions.ddl first.  Run this before
-- the ingress-scripts release which calls user_cookie_purge(): until then,
-- the daily purge script dies on the missing function, after it has already
-- purged the password tokens.
--
-- Also in sp.txt and permissions.sql.
--
-- To undo:
--   DROP FUNCTION user_cookie_purge();
--   REVOKE SELECT, DELETE ON user_cookie FROM GROUP commits;
--

\set ON_ERROR_STOP on

BEGIN;

-- Everything created here must be owned by postgres, whoever runs this file.
-- LOCAL: the role goes back to what it was at the end of the transaction.
SET LOCAL ROLE postgres;

CREATE OR REPLACE FUNCTION user_cookie_purge() RETURNS int AS $$
DECLARE
 RowCount int8;

BEGIN
 -- 120 days: the same as user_fetch_by_cookie(), which already refuses these
 DELETE FROM user_cookie WHERE expiry_timestamp < localtimestamp - interval '120 days';
 GET DIAGNOSTICS RowCount = ROW_COUNT;
 RETURN RowCount;
END
$$ LANGUAGE 'plpgsql';

COMMENT ON FUNCTION user_cookie_purge() IS 'Delete login cookies unused for 120 days (user_fetch_by_cookie() already refuses them); returns the number deleted.  Run daily by scripts/purge_old_password_tokens.pl';

COMMENT ON TABLE user_cookie IS 'One row per login: the login cookie.  Rows unused for 120 days are refused by user_fetch_by_cookie() and deleted daily by user_cookie_purge().';

COMMENT ON COLUMN user_cookie.expiry_timestamp IS 'Despite the name: when this cookie was last used (user_fetch_by_cookie() overwrites it on each use).  Unused for 120 days: refused, then deleted by user_cookie_purge().';

GRANT SELECT, DELETE ON user_cookie TO GROUP commits;

COMMIT;
