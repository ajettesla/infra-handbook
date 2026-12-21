# Make safe changes and handle retries

> Open a fresh [event lab](../../labs/docs/01-event-lab.md) with `python3 12-databases/labs/scripts/event-lab.py shell`. Enter one SQL statement at a time. Use `.quit` to discard the copy.

Treat each write as a decision about one or more rows. Confirm the server, identity and database first. Preview affected IDs with the same predicate. Use a transaction [set of changes committed or cancelled together] when the storage engine supports it.

## Practice a partial rollback

```sql
BEGIN;
SELECT host_id, hostname, zone FROM hosts WHERE host_id=4;
UPDATE hosts SET zone='maintenance' WHERE host_id=4 AND zone='data';
SELECT changes() AS updated_rows;
SAVEPOINT after_update;
DELETE FROM hosts WHERE host_id=4;
SELECT COUNT(*) FROM hosts;
ROLLBACK TO after_update;
SELECT zone FROM hosts WHERE host_id=4;
ROLLBACK;
SELECT zone FROM hosts WHERE host_id=4;
```

Expect one update, three remaining rows after deletion, then maintenance and finally data. The original state has returned. Restricting the update by its expected prior value helps detect an unexpected concurrent change. For a real one-row operation, a count of zero or more than one needs investigation before commit.

## Accept a repeated delivery

```sql
BEGIN;
INSERT INTO auth_events
  (event_id,host_id,source_record,actor,source_ip,outcome,occurred_s,received_s)
SELECT 110,host_id,source_record,actor,source_ip,outcome,occurred_s,received_s
FROM auth_events WHERE event_id=101
ON CONFLICT(host_id,source_record) DO NOTHING;
SELECT changes() AS inserted_rows;
SELECT COUNT(*) FROM auth_events;
ROLLBACK;
```

The source key already exists, so zero rows were inserted and nine remain. This is idempotent [repeating the same request leaves the same intended state] for identical deliveries. A repeated key with different content needs a separate comparison or quarantine. Avoid silently replacing the earlier evidence. PostgreSQL also supports ON CONFLICT. MySQL's ON DUPLICATE KEY UPDATE has different conflict selection rules.

## Bind values in application code

The SQLite runner uses this pattern inside Python. The driver sends values separately from SQL syntax. The question marks stand for values. They cannot select arbitrary table names or sort directions. Map those choices from a short fixed list in application code.

```python
# db is the sqlite3 connection in the event lab.
rows = db.execute(
    "SELECT event_id FROM auth_events WHERE actor=? AND outcome=? ORDER BY event_id",
    ("alex", "FAIL"),
).fetchall()
```

The resulting IDs are 101, 102, 103 and 107. In a service, commit only after all related operations succeed, roll back on error, then release the connection. Record operation name, duration and affected count without logging sensitive parameter values.

## References

[SQLite UPSERT](https://www.sqlite.org/lang_upsert.html) · [Python parameter binding](https://docs.python.org/3/library/sqlite3.html#how-to-use-placeholders-to-bind-values-in-sql-queries) · [Savepoints](https://www.sqlite.org/lang_savepoint.html)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Window functions and ingestion delay](06-windows.md) · [Next · Views, functions, procedures and triggers](08-reusable-logic.md)
