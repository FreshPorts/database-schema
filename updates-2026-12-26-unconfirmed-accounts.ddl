-- Accounts: delete those never confirmed, and let people with flagged
-- commits delete theirs
-- (https://github.com/FreshPorts/freshports/issues/380)
--
-- 1. user_unconfirmed_purge()
--
-- A new account cannot be used until its owner follows the link in the
-- confirmation email.  If that never happens, the account stays for ever,
-- with the email address of someone who may not have asked for it.
-- user_unconfirmed_purge() deletes such accounts after 90 days.  On prod on
-- 2026-12-26 there were 63, of which 58 were over 90 days old.  None of the
-- 58 had a watched port, a report, or anything else set up.
--
-- The daily periodic 210.fp_purge_old_password_tokens runs it, through
-- scripts/purge_old_password_tokens.pl (ingress-scripts), which logs
-- "number of accounts unconfirmed for 90 days purged: N".
--
-- It is SECURITY DEFINER, as DeleteUser() is, so that group commits can
-- delete these accounts without having DELETE on users.
--
-- 2. commits_flagged
--
-- Everything which belongs to an account is deleted with it, except for its
-- flagged commits: that foreign key refused the delete.  Anyone with a
-- flagged commit who tried to delete their account got "I could not delete
-- that account. Sorry."  On prod on 2026-12-26, that was 24 people.  Now the
-- flags are deleted too.
--
-- Run this before the ingress-scripts release which calls
-- user_unconfirmed_purge().  Without the function, the daily purge script
-- fails before it commits, and purges nothing.
--
-- Running this deletes nothing by itself.
--
-- Also in sp.txt and createdb.sql.
--
-- To undo:
--   DROP FUNCTION user_unconfirmed_purge();
--   ALTER TABLE commits_flagged
--     DROP CONSTRAINT commits_flagged_user_id_fkey,
--     ADD  CONSTRAINT commits_flagged_user_id_fkey FOREIGN KEY (user_id) REFERENCES users(id);

\set ON_ERROR_STOP on

BEGIN;

-- Everything created here must be owned by postgres, whoever runs this file.
-- LOCAL: the role goes back to what it was at the end of the transaction.
SET LOCAL ROLE postgres;

CREATE OR REPLACE FUNCTION user_unconfirmed_purge() RETURNS int AS $$
DECLARE
 RowCount int8;

BEGIN
 -- status 'U': the link in the confirmation email was never followed, so
 -- nobody has been able to log in.  firstlogin is when the account was
 -- created.  lastlogin starts out the same, and changes on each visit: an
 -- account which has been used is kept, whatever its status.
 DELETE FROM users
  WHERE status      = 'U'
    AND firstlogin  < now() - interval '90 days'
    AND lastlogin  <= firstlogin;
 GET DIAGNOSTICS RowCount = ROW_COUNT;
 RETURN RowCount;
END
$$ LANGUAGE 'plpgsql' VOLATILE

    SECURITY DEFINER
    -- Set a secure search_path: trusted schema(s), then 'pg_temp'.
    SET search_path = public, pg_temp;

COMMENT ON FUNCTION user_unconfirmed_purge() IS 'Delete accounts created over 90 days ago, never confirmed and never used; returns the number deleted.  Run daily by scripts/purge_old_password_tokens.pl';

REVOKE ALL ON FUNCTION user_unconfirmed_purge() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION user_unconfirmed_purge() TO GROUP commits;

ALTER TABLE commits_flagged
  DROP CONSTRAINT commits_flagged_user_id_fkey,
  ADD  CONSTRAINT commits_flagged_user_id_fkey FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE;

COMMIT;
