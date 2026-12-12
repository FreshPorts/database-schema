-- user_totp, user_totp_recovery, user_login_pending: optional TOTP
-- (authenticator app) two-factor login (FreshPorts/freshports#749)
--
-- These are new tables, not new columns on users: users_record mirrors
-- users, and user_fetch_by_cookie() returns users_record, so a new users
-- column breaks every logged-in page (see
-- updates-2026-10-23-invalidate-md5-hashes.sql).
--
-- user_totp: one row per user who has started setting up TOTP.  The row is
-- written when the setup page shows the secret; enabled stays false until
-- the user types a valid code, and only then does login ask for one.
-- Turning TOTP off deletes the row.
--   secret          base32 (RFC 4648, no padding), 160 random bits
--   last_step       the 30-second step of the last code accepted; a code for
--                   that step or an earlier one is refused, so a code which
--                   has been seen cannot be used again
--   failed_attempts wrong codes since the last right one; after 5, codes are
--   last_failure    refused until 15 minutes after the last failure
--
-- user_totp_recovery: one-use codes for a user who has lost their
-- authenticator.  Only a SHA-256 hash of each code is stored: the codes
-- are 80 random bits, so a slow hash such as bcrypt adds nothing, and
-- bcrypt at PW_HASH_COST 14 would take seconds per code.  used is set when
-- a code is used; a used code is never accepted again.
--
-- user_login_pending: a login which passed the password check and is
-- waiting for its TOTP code.  token is sent to the browser in a short-lived
-- cookie; the row expires after 5 minutes and is deleted when used.
--
-- All three delete with the user (ON DELETE CASCADE), so DeleteUser()
-- needs no change.
--
-- Run as postgres, before the website which uses it.  Until the website
-- has it, nothing reads these tables and no page changes.
-- Grants are also in permissions.sql.
--
-- To undo:
-- DROP TABLE user_login_pending, user_totp_recovery, user_totp;
--

BEGIN;

-- Everything created here must be owned by postgres, whoever runs this file.
-- LOCAL: the role goes back to what it was at the end of the transaction.
SET LOCAL ROLE postgres;

CREATE TABLE user_totp (
    user_id         integer     NOT NULL PRIMARY KEY
                    REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE,
    secret          text        NOT NULL CHECK (secret ~ '^[A-Z2-7]{32}$'),
    enabled         boolean     NOT NULL DEFAULT false,
    created         timestamptz NOT NULL DEFAULT now(),
    enabled_date    timestamptz,
    last_step       bigint,
    failed_attempts integer     NOT NULL DEFAULT 0,
    last_failure    timestamptz
);

COMMENT ON TABLE  user_totp                 IS 'TOTP two-factor login, one row per user who has started setting it up (#749)';
COMMENT ON COLUMN user_totp.secret          IS 'base32 secret shared with the authenticator app';
COMMENT ON COLUMN user_totp.enabled         IS 'false until the user confirms setup with a valid code; login asks for a code only when true';
COMMENT ON COLUMN user_totp.last_step       IS 'time step (unix time / 30) of the last code accepted; that step and earlier ones are refused';
COMMENT ON COLUMN user_totp.failed_attempts IS 'wrong codes since the last right one';
COMMENT ON COLUMN user_totp.last_failure    IS 'time of the last wrong code';

CREATE TABLE user_totp_recovery (
    user_id   integer     NOT NULL
              REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE,
    code_hash text        NOT NULL CHECK (code_hash ~ '^[0-9a-f]{64}$'),
    created   timestamptz NOT NULL DEFAULT now(),
    used      timestamptz,
    PRIMARY KEY (user_id, code_hash)
);

COMMENT ON TABLE  user_totp_recovery           IS 'one-use TOTP recovery codes (#749)';
COMMENT ON COLUMN user_totp_recovery.code_hash IS 'hex SHA-256 of the code, upper case, without hyphens';
COMMENT ON COLUMN user_totp_recovery.used      IS 'when the code was used; NULL means it can still be used';

CREATE TABLE user_login_pending (
    token   text        NOT NULL PRIMARY KEY CHECK (token ~ '^[0-9a-f]{64}$'),
    user_id integer     NOT NULL
            REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE,
    expires timestamptz NOT NULL
);

CREATE INDEX user_login_pending_expires ON user_login_pending (expires);

COMMENT ON TABLE user_login_pending IS 'logins which passed the password check and wait for a TOTP code (#749)';

GRANT SELECT, INSERT, UPDATE, DELETE ON user_totp          TO GROUP www;
GRANT SELECT, INSERT, UPDATE, DELETE ON user_totp_recovery TO GROUP www;
GRANT SELECT, INSERT, UPDATE, DELETE ON user_login_pending TO GROUP www;

GRANT SELECT ON ALL TABLES    IN SCHEMA public TO rsyncer;
GRANT SELECT ON ALL SEQUENCES IN SCHEMA public TO rsyncer;

COMMIT;
