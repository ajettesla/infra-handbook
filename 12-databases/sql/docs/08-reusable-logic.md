# Views, functions, procedures and triggers

> Open a fresh [event lab](../../labs/docs/01-event-lab.md) with `python3 12-databases/labs/scripts/event-lab.py shell`. Enter one SQL statement at a time. Use `.quit` to discard the copy.

A view stores a query definition. An ordinary view reads the underlying state when queried. A materialized view stores a result requiring a refresh strategy. A function returns a value or rows. A procedure is invoked as an operation. A trigger runs automatically when its configured change occurs. Each adds a dependency that the next administrator needs to understand.

## Publish a narrow report

```sql
CREATE VIEW event_summary AS
SELECT h.hostname, e.event_id, e.outcome,
       e.received_s-e.occurred_s AS delay_s
FROM auth_events AS e JOIN hosts AS h ON e.host_id=h.host_id;
SELECT hostname, COUNT(*) AS total, MAX(delay_s) AS worst_delay
FROM event_summary GROUP BY hostname ORDER BY hostname;
```

The view omits names and source IP addresses. It does not restrict a user who can also read the base tables. SQLite file access is especially important. On a server engine review ownership, view execution context, base table access and row-level policies before calling a view a security boundary.

## See an automatic change undo itself

```sql
CREATE TABLE zone_changes (host_id INTEGER, old_zone TEXT, new_zone TEXT);
CREATE TRIGGER track_zone AFTER UPDATE OF zone ON hosts
WHEN OLD.zone <> NEW.zone
BEGIN
  INSERT INTO zone_changes VALUES (NEW.host_id, OLD.zone, NEW.zone);
END;
BEGIN;
UPDATE hosts SET zone='maintenance' WHERE host_id=4;
SELECT * FROM zone_changes;
ROLLBACK;
SELECT COUNT(*) FROM zone_changes;
```

The trigger emits one row and the rollback removes it. The example demonstrates why a transaction-local history table cannot record every denied or rolled-back attempt. For independent audit evidence use the engine's supported audit source and a separately protected destination. Avoid unbounded trigger chains and side effects that cannot be safely repeated.

SQLite can register application functions but does not offer the same stored-procedure language as a server. In PostgreSQL a SQL function can encapsulate a parameterized lookup. Use a test owner, schema-qualified references and caller permissions by default. Test both an authorized and unauthorized caller. In SQL Server inspect the procedure's execution context and any ownership chain. Record who can modify that code.

Exit the shell to discard the lab view, trigger and table. Keep production definitions under version control and migrate their dependencies together.

## References

[SQLite views](https://www.sqlite.org/lang_createview.html) · [Triggers](https://www.sqlite.org/lang_createtrigger.html) · [PostgreSQL functions](https://www.postgresql.org/docs/16/sql-createfunction.html) · [Procedures](https://www.postgresql.org/docs/16/sql-createprocedure.html)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Make safe changes and handle retries](07-changes.md) · [Next · Transactions, isolation and lock waits](../../transactions/docs/01-isolation.md)
