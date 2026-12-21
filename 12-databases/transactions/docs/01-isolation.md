# Transactions, isolation and lock waits

A transaction gives a set of changes one outcome. Atomicity means the changes commit together or roll back. Consistency means declared rules must still hold. Isolation controls what concurrent clients observe. Durability describes how committed changes survive a failure under the configured storage and logging guarantees. Together these properties are known as ACID.

## Reproduce the two-client test

Run `python3 12-databases/labs/scripts/event-lab.py check` in another terminal. The script opens two connections to the same temporary SQLite file. It selects WAL [write-ahead logging, recording changes before folding them into the main database] and a zero wait timeout so the conflict is visible immediately.

| Order | Connection A | Connection B | Expected result |
|---|---|---|---|
| 1 | BEGIN IMMEDIATE and change host 4 to test | Idle | A owns the write transaction |
| 2 | Leave change open | Read host 4 | B sees the committed zone data |
| 3 | Keep transaction open | BEGIN IMMEDIATE | B receives SQLITE_BUSY |
| 4 | ROLLBACK | Retry BEGIN IMMEDIATE and roll back | B can write again |

Two independent shell launches create two different files and cannot reproduce the contention. The runner uses the same file for both clients. WAL permits concurrent reading and writing under normal conditions. SQLite still has one simultaneous writer. Long-lived readers can delay checkpoints [transferring WAL pages back into the database].

## Compare server behavior

PostgreSQL uses MVCC [keeping multiple row versions so readers see a consistent snapshot]. At Read Committed each statement gets a fresh view of committed data. Repeatable Read generally retains the transaction's snapshot after the first data statement. Serializable can abort a transaction if concurrent execution cannot be made equivalent to some serial order. InnoDB also uses row versions, and locking reads can involve index ranges. Check the session level and engine documentation.

In two PostgreSQL practice sessions connected to the same database, use the owner role and the telemetry fixture. Start session A with `BEGIN;` then `UPDATE telemetry.hosts SET zone='pending' WHERE host_id=4;`. In session B run these statements individually.

```postgresql
BEGIN;
SET LOCAL lock_timeout = '2s';
SELECT zone FROM telemetry.hosts WHERE host_id=4;
UPDATE telemetry.hosts SET zone='other' WHERE host_id=4;
ROLLBACK;
```

A normal read can still see data. The update waits and times out while A holds the row. Roll back B after the error, then A. The order matters. Observe blockers from a third authorized session with [the status query](../../postgresql/docs/03-observability.md).

## Diagnose before retrying

A lock wait can be one session waiting on another. A deadlock is a cycle of waits. The server can cancel one participant to break it. Save the error code, transaction age and blocker IDs. Keep transactions short, touch shared rows in a stable order and avoid waiting for a network request while holding a write lock. Retry a bounded number of complete transactions only for identified transient errors. A lost connection after commit needs an outcome check using a durable request ID before a retry.

## References

[SQLite transactions](https://www.sqlite.org/lang_transaction.html) · [SQLite WAL](https://www.sqlite.org/wal.html) · [PostgreSQL isolation](https://www.postgresql.org/docs/16/transaction-iso.html) · [InnoDB locking](https://dev.mysql.com/doc/refman/8.4/en/innodb-locking.html)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Views, functions, procedures and triggers](../../sql/docs/08-reusable-logic.md) · [Next · Read query plans and design indexes](../../performance/docs/01-indexes.md)
