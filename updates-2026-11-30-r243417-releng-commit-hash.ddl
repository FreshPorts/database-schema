-- Give the releng row of src r243417 its own git hash (FreshPorts/freshports#662, #660).
--
-- What it does: changes commit_hash and commit_hash_short on one
-- commit_log row.  Subversion r243417 (2012-11-22, a security fix) went
-- to stable/8, stable/9 and releng/7.4, 8.3, 9.0 and 9.1 in one commit.
-- The commit emails split it into three FreshPorts commits: one for
-- stable/8, one for stable/9, and one covering all four releng
-- branches.  The git conversion made six commits, one per branch.
--
-- The #660 backfill gave the releng row b916bf2cc2f4, the stable/9
-- commit, which is on none of its branches.  The #660 per-branch fix
-- skipped it because the row covers several branches.  One row can hold
-- only one hash, so it gets the commit for the newest releng branch,
-- releng/9.1 (9ea3d85408ec), following the #660 rule for rows spanning
-- branches: head, else the newest stable, else the newest releng.
--
-- The stable/8 (d4c0ff57e0ac) and stable/9 (b916bf2cc2f4) rows are
-- right and are not touched.  Hashes checked against the svn notes in
-- git (import_svn_notes in freshports.hash) on 2026-11-30.
--
-- The row is found by its contents, not its id, in case ids differ
-- between databases: src (repo_id 3), svn_revision 243417, hash still
-- b916bf2cc2f4, and its files under /base/releng/.  Anything other than
-- exactly one such row raises an error and changes nothing.  A row that
-- already has 9ea3d85408ec is reported with a NOTICE and left alone, so
-- it is safe to run more than once.
--
-- The commit_log update trigger queues the commit date for cache
-- clearing.  Clear the commit page cache afterwards so commit.php shows
-- the new links.
--
-- Run once on each database, as postgres, in the order
-- freshports.hash -> dvl -> dev -> test -> stage -> r720-02 -> x8dtu -> prod:
--
--   psql -U postgres -f updates-2026-11-30-r243417-releng-commit-hash.ddl -d <db>
--
-- Undo: set the two columns back to the old values printed in the
-- NOTICE (b916bf2cc2f47248de2ef7c26350e6fec4831502, b916bf2cc2f4).

\set ON_ERROR_STOP on

BEGIN;

-- don't queue behind a long-running query; fail and try again later
SET LOCAL lock_timeout = '10s';

DO $r243417$
DECLARE
	c_old_hash  CONSTANT text := 'b916bf2cc2f47248de2ef7c26350e6fec4831502';
	c_new_hash  CONSTANT text := '9ea3d85408ec76bac872c871a2703bdec06491f7';
	l_ids       integer[];
BEGIN
	SELECT array_agg(c.id ORDER BY c.id) INTO l_ids
	  FROM commit_log c
	 WHERE c.repo_id = 3
	   AND c.svn_revision = '243417'
	   AND c.commit_hash = c_new_hash;

	IF l_ids IS NOT NULL THEN
		RAISE NOTICE 'r243417 releng row already has %: commit_log id(s) %; nothing to do',
			left(c_new_hash, 12), l_ids;
		RETURN;
	END IF;

	SELECT array_agg(c.id ORDER BY c.id) INTO l_ids
	  FROM commit_log c
	 WHERE c.repo_id = 3
	   AND c.svn_revision = '243417'
	   AND c.commit_hash = c_old_hash
	   AND EXISTS (SELECT 1
	                 FROM commit_log_elements e
	                WHERE e.commit_log_id = c.id
	                  AND element_pathname(e.element_id) LIKE '/base/releng/%')
	   AND NOT EXISTS (SELECT 1
	                     FROM commit_log_elements e
	                    WHERE e.commit_log_id = c.id
	                      AND element_pathname(e.element_id) NOT LIKE '/base/releng/%');

	IF coalesce(cardinality(l_ids), 0) <> 1 THEN
		RAISE EXCEPTION 'expected exactly one r243417 releng row with hash %, found: %',
			left(c_old_hash, 12), coalesce(l_ids::text, 'none');
	END IF;

	UPDATE commit_log
	   SET commit_hash       = c_new_hash,
	       commit_hash_short = left(c_new_hash, 12)
	 WHERE id = l_ids[1];

	RAISE NOTICE 'commit_log id %: commit_hash % -> %, commit_hash_short % -> %',
		l_ids[1], c_old_hash, c_new_hash, left(c_old_hash, 12), left(c_new_hash, 12);
END
$r243417$;

-- show all three r243417 rows after the change
SELECT c.id, c.commit_hash_short,
       (SELECT string_agg(DISTINCT substring(element_pathname(e.element_id)
                                             FROM '^/base/((stable|releng)/[^/]+)'), ',')
          FROM commit_log_elements e
         WHERE e.commit_log_id = c.id) AS branches
  FROM commit_log c
 WHERE c.repo_id = 3
   AND c.svn_revision = '243417'
 ORDER BY c.id;

COMMIT;
