# Replication, failover and disaster recovery

Replication sends changes to another database. High availability aims to restore service quickly after a failure. A backup preserves a recoverable earlier state. If a user deletes a table, a healthy replica may follow immediately. Keep tested [independent backups](../../postgresql/docs/04-recovery.md).

## Pick the failure you intend to survive

| Need | Design choice | Test |
|---|---|---|
| Survive one host loss | Primary and standby in separate failure domains | Remove the practice primary from service and time reconnection through the writer address |
| Read recent writes | Read from the writer or wait for a required replay position | Write a marker then check that an immediate application read sees it |
| Reduce acknowledged-write loss | Synchronous acknowledgement with explicit durability policy | Measure write latency and behavior when required peers are absent |
| Recover from a bad release | Independent backup and continuous log archive | Restore to a point before the change and validate records |
| Scale beyond one machine | Shard [split rows across independent servers] by a stable key | Check uneven load, routing and queries spanning multiple shards |

A PostgreSQL physical standby replays WAL for the cluster. Logical replication publishes selected changes to subscribers and needs separate planning for schema, sequences and conflicts. In MySQL examine binary log and replica positions. Asynchronous acknowledgement can precede replica durability. A synchronous setting can wait for different stages, including remote write, flush or application. Specify the stage you require.

## Inspect an existing PostgreSQL pair

Run the first query on the primary as a monitoring user with permission to see the rows. It reports directly connected senders. On a standalone server zero rows is expected.

```postgresql
SELECT application_name, state, sync_state, sent_lsn, write_lsn, flush_lsn, replay_lsn,
       pg_wal_lsn_diff(pg_current_wal_lsn(), replay_lsn) AS replay_gap_bytes
FROM pg_stat_replication;
SELECT slot_name, active, restart_lsn FROM pg_replication_slots;
```

An LSN is a position in the write-ahead log. A growing gap in bytes requires checking write rate, transport, replica storage and replay speed. A disconnected replication slot can retain WAL until the primary fills. Confirm ownership and rebuild implications before changing a slot.

On the standby check recovery state and positions.

```postgresql
SELECT pg_is_in_recovery(), pg_last_wal_receive_lsn(),
       pg_last_wal_replay_lsn(), pg_last_xact_replay_timestamp();
```

An old replay timestamp while the primary is idle is weak evidence of a fault. Compare with a fresh committed marker from the test application. A zero byte gap also says little about application routing or whether backups work.

## Tabletop exercise

At 10:00:00 the old writer fails. The last confirmed record on the candidate was committed at 09:59:52. Verified writes through the application resume at 10:03:20. With a 5-second maximum loss and 4-minute maximum outage, service recovery took 200 seconds and passed. The eight-second interval of uncertain writes exceeds the loss budget. Reconcile actual request IDs before claiming that eight seconds of records were lost.

Use the approved failover manager and a lab-only pair. Stop client writes, isolate the old writer to prevent two primaries accepting writes, compare candidate positions and obtain the required recovery decision. Switch the writer endpoint once, reconnect pools, verify a unique write and check the old node cannot accept traffic. Rebuild or rejoin it from the chosen primary using the platform procedure. Document actual data loss, downtime and renewed backup coverage.

## References

[High availability](https://www.postgresql.org/docs/16/high-availability.html) · [Standby operation](https://www.postgresql.org/docs/16/warm-standby.html) · [Replication settings](https://www.postgresql.org/docs/16/runtime-config-replication.html) · [MySQL replication](https://dev.mysql.com/doc/refman/8.4/en/replication.html)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Capacity, maintenance and safe schema changes](01-maintenance.md) · [Next · Model documents and inspect a MongoDB query](../../nosql/docs/01-mongodb.md)
