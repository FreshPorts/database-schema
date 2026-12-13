-- Fix the user_passkey.credential_id CHECK (FreshPorts/freshports#758)
--
-- updates-2026-12-13-user-passkey.ddl, as first committed, had
--   CHECK (credential_id ~ '^[A-Za-z0-9_-]{16,1364}$')
-- PostgreSQL regexes allow repetition counts up to 255 only.  CREATE TABLE
-- accepts it, because the regex is compiled only when a row is checked, so
-- every INSERT into user_passkey failed with "invalid regular expression:
-- invalid repetition count(s)": no passkey could be saved.
--
-- The new CHECK keeps the same rule: base64url characters only, 16 to 1364
-- characters long, with the length checked apart from the regex.
--
-- Only for databases which ran the first version of
-- updates-2026-12-13-user-passkey.ddl: freshports.dvl and freshports.dev.
-- That file now has the fixed CHECK, so later hosts do not need this one;
-- running it there anyway does no harm.
--
-- The table is empty wherever this is needed (no INSERT could succeed), so
-- adding the constraint checks no rows.
--

BEGIN;

-- Everything created here must be owned by postgres, whoever runs this file.
-- LOCAL: the role goes back to what it was at the end of the transaction.
SET LOCAL ROLE postgres;

ALTER TABLE user_passkey
    DROP CONSTRAINT user_passkey_credential_id_check,
    ADD  CONSTRAINT user_passkey_credential_id_check
         CHECK (credential_id ~ '^[A-Za-z0-9_-]+$' AND length(credential_id) BETWEEN 16 AND 1364);

COMMIT;
