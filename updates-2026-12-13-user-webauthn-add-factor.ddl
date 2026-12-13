-- user_webauthn_challenge.purpose: allow 'add-factor' (FreshPorts/freshports#758)
--
-- Adding a second factor needed only the login cookie: someone with a
-- stolen cookie could add their own passkey (or turn TOTP on, for a user
-- with passkeys), then use it to pass the second-factor check for changing
-- the email address or password, and take the account.
--
-- Now a user who already has a second factor must prove it (a TOTP code, a
-- recovery code, or a passkey) before adding another.  The website records
-- that proof as a user_webauthn_challenge row with purpose 'add-factor',
-- good for 10 minutes and deleted when the next second factor is added.
-- The challenge column holds random bytes which are never sent anywhere;
-- the row is never accepted as a challenge, because every check names its
-- own purpose.
--
-- Only for databases which ran updates-2026-12-13-user-passkey.ddl before
-- this change: freshports.dvl and freshports.dev.  That file now allows
-- 'add-factor' itself, so later hosts do not need this one; running it
-- there anyway does no harm.
--
-- Run as postgres, before the website which uses it.
--
-- To undo (only once no add-factor rows are left):
-- ALTER TABLE user_webauthn_challenge
--     DROP CONSTRAINT user_webauthn_challenge_purpose_check,
--     ADD  CONSTRAINT user_webauthn_challenge_purpose_check CHECK (purpose IN ('register', 'login', 'confirm'));
--

BEGIN;

-- Everything created here must be owned by postgres, whoever runs this file.
-- LOCAL: the role goes back to what it was at the end of the transaction.
SET LOCAL ROLE postgres;

ALTER TABLE user_webauthn_challenge
    DROP CONSTRAINT user_webauthn_challenge_purpose_check,
    ADD  CONSTRAINT user_webauthn_challenge_purpose_check
         CHECK (purpose IN ('register', 'login', 'confirm', 'add-factor'));

COMMENT ON COLUMN user_webauthn_challenge.purpose IS 'register, login or confirm; a challenge is accepted only for its own purpose.  add-factor: a user proved a second factor and may add another until expires';

COMMIT;
