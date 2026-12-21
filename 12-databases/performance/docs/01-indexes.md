# Read query plans and design indexes

> Open a fresh [event lab](../../labs/docs/01-event-lab.md) with `python3 12-databases/labs/scripts/event-lab.py shell`. Enter one SQL statement at a time. Use `.quit` to discard the copy.

A table scan reads candidate rows from a table. A B-tree [ordered search structure] lets the engine locate keys or a range. It consumes disk and memory and adds maintenance to inserts, updates and deletes. Start from an actual slow query and its parameters.

## Build a separate test table

```sql
CREATE TABLE plan_lab AS SELECT event_id,host_id,occurred_s FROM auth_events;
EXPLAIN QUERY PLAN
SELECT event_id FROM plan_lab
WHERE host_id=1 AND occurred_s >= 1735689610
ORDER BY occurred_s,event_id;
CREATE INDEX plan_lookup ON plan_lab(host_id,occurred_s,event_id);
EXPLAIN QUERY PLAN
SELECT event_id FROM plan_lab
WHERE host_id=1 AND occurred_s >= 1735689610
ORDER BY occurred_s,event_id;
SELECT event_id FROM plan_lab
WHERE host_id=1 AND occurred_s >= 1735689610
ORDER BY occurred_s,event_id;
```

Before indexing, look for SCAN and a temporary sort. Afterward look for SEARCH and the chosen index. A covering index [one containing all the requested fields] can avoid a separate lookup. Output wording and plan choices differ by version and statistics. The answer must remain 102, 103 and 104 even if the optimizer prefers a scan.

The equality condition chooses one host. Within that host the time column permits an ordered range and event_id breaks ties. A report filtering only on time across all hosts may need a different index. Wrapping an indexed timestamp in a function can prevent a direct range lookup. Compare raw lower and upper bounds where the semantics permit.

## Measure on realistic data

1. Record the query shape and parameter types, number of rows examined and returned, concurrent users and a representative time window. Capture several timings rather than one warm result.
2. Compare estimated rows with observed rows on an authorized copy. PostgreSQL `EXPLAIN (ANALYZE, BUFFERS)` and MySQL `EXPLAIN ANALYZE` actually execute the query. Use plain EXPLAIN first. Effects of a write or external function may be irreversible.
3. Check stale statistics, join multiplication, unnecessary sorting, temporary disk spills and lock waits. A bad estimate can outweigh the benefit of an additional index.
4. Recheck read latency, write rate, index size and equivalent result sets after one change. Nine lab rows demonstrate the plan mechanics only. They cannot establish a production speedup.

Drop the practice index with `DROP INDEX plan_lookup;` and repeat the plan. Leave the permanent event index intact. Exit the temporary shell for cleanup.

## References

[SQLite plan output](https://www.sqlite.org/eqp.html) · [PostgreSQL EXPLAIN](https://www.postgresql.org/docs/16/using-explain.html) · [MySQL EXPLAIN](https://dev.mysql.com/doc/refman/8.4/en/explain.html)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Transactions, isolation and lock waits](../../transactions/docs/01-isolation.md) · [Next · Install PostgreSQL and trace a connection](../../postgresql/docs/01-install.md)
