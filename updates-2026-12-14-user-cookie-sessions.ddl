-- Login cookies: a password reset logs out every session, and a session
-- unused for 120 days no longer works.
--
-- Each login adds its own row to user_cookie (user_set_cookie()), and
-- logging out deletes only that row (user_logout()).  Two gaps:
--
-- 1. reset_password_token() set the new password but left every user_cookie
--    row alone.  Someone who had the account's login cookie (another laptop,
--    or a copied cookie) stayed logged in after the owner reset the password
--    to lock them out.  It now deletes all of that user's rows.  The page
--    which calls it (www/password-reset-via-token.php) already sends the
--    user to log in again.
--
-- 2. user_fetch_by_cookie() never refused a row for being old.  Despite its
--    name, expiry_timestamp is overwritten with localtimestamp each time the
--    cookie is used, so it holds the time of last use (except on a row not
--    yet used: then it holds the expiry set at login, in the future).  The
--    browser drops the cookie after USER_COOKIE_EXPIRES, 120 days
--    (include/constants.php), but anyone holding a copy of the value could
--    use it for ever.  It now refuses a row unused for 120 days.  Keep the
--    interval in step with USER_COOKIE_EXPIRES.
--
-- The website side (www/customize.php, www/totp-setup.php,
-- www/passkey-setup.php) deletes the user's other rows when the password is
-- changed and when the first second factor is added; it needs nothing here.
--
-- Rows refused by (2) stay in user_cookie; nothing deletes them yet.
--
-- Also in sp.txt.
--
-- To undo: re-create both functions from sp.txt as it was before this file.

\set ON_ERROR_STOP on

BEGIN;

SET LOCAL ROLE postgres;

CREATE OR REPLACE FUNCTION reset_password_token(text, text) RETURNS int AS $$
DECLARE
 in_password ALIAS for $1;
 in_token    ALIAS for $2;
 l_user_id   integer;
 RowCount    bigint;

BEGIN
  UPDATE users SET password_hash = crypt( in_password, gen_salt('bf', 14))
    WHERE id = (SELECT user_id from user_password_reset
                 WHERE token = in_token)
    RETURNING id INTO l_user_id;
  GET DIAGNOSTICS RowCount = ROW_COUNT;
  IF RowCount = 1 THEN
    DELETE FROM user_password_reset WHERE token = in_token;
    -- every login made with the old password, the page's own included
    DELETE FROM user_cookie WHERE user_id = l_user_id;
  END IF;
  RETURN RowCount;
END
$$ LANGUAGE 'plpgsql';


CREATE OR REPLACE FUNCTION user_fetch_by_cookie(a_cookie text) RETURNS SETOF users_record
    LANGUAGE sql
    AS $$


-- if the cookie is valid, return the user details while saying: we just used this cookie.
-- Originally, we tried a SELECT followed by an UPDATE, but that didn't return data
-- by design. Next idea, never implemented, was UPDATE first, then SELECT. That should work.
--
-- expiry_timestamp holds the time of last use: each use overwrites it.  So a
-- cookie unused for 120 days, USER_COOKIE_EXPIRES in include/constants.php,
-- is refused.

     UPDATE user_cookie
        SET expiry_timestamp = localtimestamp
       FROM users
      WHERE users.id           =  user_cookie.user_id
        AND user_cookie.cookie = a_cookie
        AND user_cookie.expiry_timestamp > localtimestamp - interval '120 days'
  RETURNING users.*;

$$;

COMMIT;
