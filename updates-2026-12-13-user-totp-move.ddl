-- user_totp.pending_secret, pending_created: move TOTP to a new
-- authenticator app without turning it off (FreshPorts/freshports#749)
--
-- Until now, the only way to put FreshPorts on a new phone was to turn TOTP
-- off and set it up again, which leaves the account without a second
-- factor in between and replaces the recovery codes.
--
-- With these columns, totp-setup.php can do it in place:
--   1. the user types a current code (or a recovery code); the page stores
--      a new secret in pending_secret and shows it as a QR code
--   2. the user adds it to the new app and types the code it shows; one
--      UPDATE copies pending_secret into secret and clears the pending
--      columns
-- Until step 2, secret is unchanged and login uses it as before.  A pending
-- secret is good for 10 minutes from pending_created; the website enforces
-- that.  An abandoned move leaves a stale pending_secret, which is harmless:
-- it is shown only right after a valid code, and replaced by the next move.
--
-- Run as postgres, before the website which uses it.  The current website
-- reads user_totp with SELECT *, so the new columns change nothing for it.
-- No new grants: www already has SELECT, INSERT, UPDATE, DELETE on user_totp.
--
-- To undo:
-- ALTER TABLE user_totp DROP COLUMN pending_created, DROP COLUMN pending_secret;
--

BEGIN;

-- Everything created here must be owned by postgres, whoever runs this file.
-- LOCAL: the role goes back to what it was at the end of the transaction.
SET LOCAL ROLE postgres;

ALTER TABLE user_totp
    ADD COLUMN pending_secret  text CHECK (pending_secret ~ '^[A-Z2-7]{32}$'),
    ADD COLUMN pending_created timestamptz;

COMMENT ON COLUMN user_totp.pending_secret  IS 'new secret for a move to another authenticator app; becomes secret when the user types a valid code for it';
COMMENT ON COLUMN user_totp.pending_created IS 'when pending_secret was made; the website accepts it for 10 minutes';

COMMIT;
