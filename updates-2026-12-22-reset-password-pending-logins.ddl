-- reset_password_token(): also end logins which wait for their code
--
-- Resetting a password deletes the user's login cookies, so whoever logged in
-- with the old password is logged out.  A login which has passed the password
-- check and waits for its TOTP code or passkey (user_login_pending, #749) was
-- left alone: for up to five minutes it could still be finished, although it
-- was started with the old password.  Now those rows are deleted too.
--
-- The function runs with the caller's rights.  The caller is the website, and
-- group www already has DELETE on user_login_pending
-- (updates-2026-12-12-user-totp.ddl, which must be installed first).
--
-- No website change is needed.  CREATE OR REPLACE keeps the owner and grants.
--
-- Also in sp.txt.
--
-- To undo, restore the previous version from sp.txt before this change.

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
    -- and every login which passed the old password and waits for its code
    DELETE FROM user_login_pending WHERE user_id = l_user_id;
  END IF;
  RETURN RowCount;
END
$$ LANGUAGE 'plpgsql';

COMMIT;
