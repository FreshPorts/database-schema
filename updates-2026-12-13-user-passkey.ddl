-- user_passkey, user_webauthn_challenge: optional passkey (WebAuthn) second
-- factor for logins (FreshPorts/freshports#758)
--
-- A passkey is a security key (such as a YubiKey), a platform
-- authenticator (Touch ID, Windows Hello), or a synced passkey from Apple,
-- Google or a password manager.  Here it is a second factor only: the user
-- still types their password, then uses a passkey instead of a TOTP code.
-- It works alongside TOTP (#749): a user may have either or both.
--
-- These are new tables, not new columns on users, for the same reason as
-- updates-2026-12-12-user-totp.ddl: users_record mirrors users.
--
-- user_passkey: one row per registered passkey.
--   credential_id   the credential ID the authenticator chose, base64url
--                   (RFC 4648 section 5, no padding); the spec allows up to
--                   1023 bytes, which is 1364 characters
--   public_key      the credential's public key, PEM, as the website's
--                   WebAuthn library (lbuchs/WebAuthn) returns it
--   sign_count      the authenticator's signature counter at the last use.
--                   Many authenticators, synced passkeys especially, always
--                   send 0; the website accepts that.  A counter which goes
--                   backwards is refused.
--   name            the user's own label, such as "YubiKey" or "work laptop"
--
-- user_webauthn_challenge: the random challenge for each WebAuthn ceremony.
-- The browser signs it; the website accepts each one once (it deletes the
-- row as it checks it) and only before expires (a few minutes).
--   user_id         the user the challenge is for.  Nullable for a future
--                   passwordless login, which is not built (see #758); today
--                   it is always set.
--   purpose         register: adding a passkey (passkey-setup.php)
--                   login:    the second step of logging in (login-totp.php)
--                   confirm:  proving it is you before a sensitive change,
--                             such as removing a passkey or changing the
--                             password
--                   add-factor: not a challenge.  A user who already has a
--                             second factor proved it, so for a few minutes
--                             they may add another (a passkey, or TOTP).
--                             Never sent to a browser, never accepted as a
--                             challenge.
--                   A challenge made for one purpose is refused for another.
--
-- Recovery codes stay in user_totp_recovery, one set per user, shared by
-- TOTP and passkeys; no new table for them.
--
-- Both tables delete with the user (ON DELETE CASCADE), so DeleteUser()
-- needs no change.
--
-- Run as postgres, before the website which uses it.  Until the website
-- has it, nothing reads these tables and no page changes.  The website
-- which has it reads user_passkey at every login, so every login fails on
-- a database without this table.
-- Grants are also in permissions.sql.
--
-- To undo:
-- DROP TABLE user_webauthn_challenge, user_passkey;
--

BEGIN;

-- Everything created here must be owned by postgres, whoever runs this file.
-- LOCAL: the role goes back to what it was at the end of the transaction.
SET LOCAL ROLE postgres;

CREATE TABLE user_passkey (
    id            integer     NOT NULL GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id       integer     NOT NULL
                  REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE,
    -- the length is checked apart from the regex: PostgreSQL regexes allow
    -- repetition counts up to 255 only, so {16,1364} fails on every INSERT
    credential_id text        NOT NULL UNIQUE CHECK (credential_id ~ '^[A-Za-z0-9_-]+$' AND length(credential_id) BETWEEN 16 AND 1364),
    public_key    text        NOT NULL CHECK (public_key LIKE '-----BEGIN PUBLIC KEY-----%'),
    sign_count    bigint      NOT NULL DEFAULT 0 CHECK (sign_count >= 0),
    name          text        NOT NULL CHECK (length(name) BETWEEN 1 AND 100),
    created       timestamptz NOT NULL DEFAULT now(),
    last_used     timestamptz
);

CREATE INDEX user_passkey_user_id ON user_passkey (user_id);

COMMENT ON TABLE  user_passkey               IS 'passkeys (WebAuthn credentials) registered as a second factor for login (#758)';
COMMENT ON COLUMN user_passkey.credential_id IS 'credential ID chosen by the authenticator, base64url without padding';
COMMENT ON COLUMN user_passkey.public_key    IS 'the credential public key, PEM';
COMMENT ON COLUMN user_passkey.sign_count    IS 'signature counter at the last use; 0 is normal for synced passkeys';
COMMENT ON COLUMN user_passkey.name          IS 'label chosen by the user';
COMMENT ON COLUMN user_passkey.last_used     IS 'last successful use; NULL if never used since it was added';

CREATE TABLE user_webauthn_challenge (
    challenge text        NOT NULL PRIMARY KEY CHECK (challenge ~ '^[0-9a-f]{64}$'),
    user_id   integer
              REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE,
    purpose   text        NOT NULL CHECK (purpose IN ('register', 'login', 'confirm', 'add-factor')),
    expires   timestamptz NOT NULL
);

CREATE INDEX user_webauthn_challenge_expires ON user_webauthn_challenge (expires);

COMMENT ON TABLE  user_webauthn_challenge           IS 'single-use WebAuthn challenges, deleted when checked (#758)';
COMMENT ON COLUMN user_webauthn_challenge.challenge IS 'hex of the 32 random bytes sent to the browser';
COMMENT ON COLUMN user_webauthn_challenge.purpose   IS 'register, login or confirm; a challenge is accepted only for its own purpose.  add-factor: a user proved a second factor and may add another until expires';

GRANT SELECT, INSERT, UPDATE, DELETE ON user_passkey            TO GROUP www;
GRANT SELECT, INSERT, UPDATE, DELETE ON user_webauthn_challenge TO GROUP www;

GRANT SELECT ON ALL TABLES    IN SCHEMA public TO rsyncer;
GRANT SELECT ON ALL SEQUENCES IN SCHEMA public TO rsyncer;

COMMIT;
