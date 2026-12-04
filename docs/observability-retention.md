# Observability retention

Retention is best-effort, **not a guaranteed 30-day deletion policy**. Startup
does not create the retention index or delete history. Without the index,
automatic cleanup is disabled and events accumulate indefinitely.

To enable it, back up the database, schedule a maintenance window, and run
`python scripts/observability_retention_index.py PATH_TO_DATABASE`. This is an
explicit migration: building the SQLite expression index scans the entire event
table, consumes disk space and can hold a write lock for a long time. Check free
space and perform the operation with writers stopped where practical. It is
safe to run again; it does not remove events. Restore from backup if needed.

After installation, a successful event write attempts to delete at most 1000
events older than 30 days, no more than once per 60 seconds **per process and
database path**. The triggering write pays the synchronous SQLite deletion and
commit cost and may wait on locks. Multiple processes have independent timers;
SQLite serializes their writes. The timer also throttles failures and absent
indexes; cleanup resumes after a later event and interval. Idle applications do
not clean up. Backlogs grow whenever expired events arrive faster than cleanup,
and startup/restart does not drain them. Invalid timestamps are not deleted.
Monitor database size and age of oldest events; arrange independent maintenance
if timely deletion is a requirement. SQLite deletion alone does not guarantee
physical erasure from database pages, WAL files, backups or storage snapshots.
Write failures remain best-effort (DEBUG log only), with no loss counter.
