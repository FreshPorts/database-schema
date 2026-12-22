-- committer_notify.status: allow 'S', a stopped opt-in
--
-- committer-opt-in.php mails a confirmation link to <login>@FreeBSD.org, at
-- most once an hour.  When the last mail went out is known only from the
-- opt-in's own row (token_created), and unsubscribing deleted that row.  So
-- anyone could subscribe, unsubscribe and subscribe again, with one mail to
-- the committer each time.
--
-- The website now sets status 'S' instead, and deletes the row once it is an
-- hour old.  Ingress mails only for status 'A', so it needs no change.
--
-- Run this before the website release which writes 'S': without it,
-- unsubscribing fails on the CHECK constraint.  The older website works with
-- it.
--
-- committer_notify is small and rarely used, so the lock is short.
--
-- Also in createdb.sql.
--
-- To undo, with the older website back in place:
--   DELETE FROM committer_notify WHERE status = 'S';
--   ALTER TABLE committer_notify
--     DROP CONSTRAINT committer_notify_status,
--     ADD  CONSTRAINT committer_notify_status CHECK (status = 'P' OR status = 'A');

\set ON_ERROR_STOP on

BEGIN;

SET LOCAL ROLE postgres;

ALTER TABLE committer_notify
  DROP CONSTRAINT committer_notify_status,
  ADD  CONSTRAINT committer_notify_status CHECK (status = 'P' OR status = 'A' OR status = 'S');

COMMENT ON COLUMN committer_notify.status IS 'P: pending, waiting for the committer to confirm by the link mailed to <committer>@FreeBSD.org; A: active, sanity-test mail is sent; S: stopped, no mail is sent; kept for an hour so that subscribing again does not mail at once';

COMMIT;
