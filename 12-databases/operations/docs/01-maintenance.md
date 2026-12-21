# Capacity, maintenance and safe schema changes

An API starts timing out after a large import. More rows, stale statistics, a blocked transaction and a full filesystem can all produce similar reports. Record when symptoms began, which operations changed and whether failures affect reads, writes or connection setup.

## Compare two observations

In the PostgreSQL 16 practice database run the [status file](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/postgresql/config/02-status.sql) first. Then collect the following readings twice, in separate completed transactions, over a known interval.

```postgresql
SELECT clock_timestamp(), pg_database_size(current_database()) AS database_bytes;
SELECT relname, n_live_tup, n_dead_tup, last_autovacuum, last_autoanalyze,
       pg_table_size(relid) AS table_bytes, pg_indexes_size(relid) AS index_bytes
FROM pg_stat_user_tables WHERE schemaname='telemetry' ORDER BY relname;
SELECT datname, numbackends, xact_commit, xact_rollback,
       deadlocks, temp_bytes, stats_reset
FROM pg_stat_database WHERE datname=current_database();
```

Database size includes other schemas. Compare free space on volumes for data, WAL, temporary files and logs as well. For cumulative counters subtract earlier from later only if the reset point is unchanged. Divide the difference by elapsed seconds for a rate. numbackends is a current count. n_live_tup and n_dead_tup are estimates.

PostgreSQL keeps older row versions for readers. VACUUM makes eligible space reusable and helps prevent transaction ID exhaustion. ANALYZE updates estimates used by the planner. Inspect long transactions and vacuum progress before adjusting autovacuum. After a large load, an authorized owner can run `ANALYZE telemetry.auth_events;` and compare the plan. Ordinary VACUUM normally reuses space within the database. VACUUM FULL rewrites the table, needs additional space and takes a strong lock. Avoid routine use.

## Rehearse a compatible change

As a lab administrator connected to practice, run these statements in one session. A short lock timeout prevents this exercise from waiting indefinitely for another client.

```postgresql
BEGIN;
SET LOCAL ROLE lab_owner;
SET LOCAL lock_timeout='2s';
ALTER TABLE telemetry.auth_events ADD COLUMN ingest_batch text;
UPDATE telemetry.auth_events SET ingest_batch='demo-01' WHERE event_id BETWEEN 101 AND 103;
SELECT count(*), count(ingest_batch) FROM telemetry.auth_events;
ROLLBACK;
SELECT count(*) FROM information_schema.columns
WHERE table_schema='telemetry' AND table_name='auth_events' AND column_name='ingest_batch';
```

Expect 9 and 3, then 0 after rollback. On timeout issue ROLLBACK before investigation. MySQL can commit DDL implicitly. Check the engine before using rollback as a safety mechanism.

For deployment, first add a compatible optional column, update readers and writers to handle both versions, fill historical rows in bounded batches, validate totals and constraints, then retire old fields in a later release. Check positional inserts and SELECT * consumers. Record the change ID, operator and return plan. PostgreSQL CREATE INDEX CONCURRENTLY requires a separate transaction boundary and a failed build can leave an invalid index. Rehearse version upgrades on a restored copy, including extensions, clients, collation, statistics and rollback to the old service.

## References

[Routine vacuuming](https://www.postgresql.org/docs/16/routine-vacuuming.html) · [Statistics](https://www.postgresql.org/docs/16/monitoring-stats.html) · [ALTER TABLE](https://www.postgresql.org/docs/16/sql-altertable.html) · [Concurrent indexes](https://www.postgresql.org/docs/16/sql-createindex.html) · [Major upgrades](https://www.postgresql.org/docs/16/pgupgrade.html)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Secure database clients, roles and connection pools](../../security/docs/01-clients.md) · [Next · Replication, failover and disaster recovery](02-availability.md)
