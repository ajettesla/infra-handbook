# Join tables without losing or double-counting records

> Open a fresh [event lab](../../labs/docs/01-event-lab.md) with `python3 12-databases/labs/scripts/event-lab.py shell`. Enter one SQL statement at a time. Use `.quit` to discard the copy.

A dashboard built from auth_events can never display a host that sent nothing. Start with the enrollment list instead. Choose an inner join for pairs that must match, a left join when every source row must survive, or EXISTS when you only need to know if a match is present.

## Keep silent hosts

```sql
SELECT h.hostname, COUNT(e.event_id) AS failures
FROM hosts AS h
LEFT JOIN auth_events AS e
  ON e.host_id=h.host_id AND e.outcome='FAIL'
GROUP BY h.host_id, h.hostname
ORDER BY h.host_id;
```

Expect 3, 1, 1 and 0. Move the outcome condition to WHERE and try again. The unmatched idle01 row disappears because its event columns are NULL. COUNT(*) would count the unmatched host row as one, while COUNT(e.event_id) correctly returns zero.

```sql
SELECT h.hostname FROM hosts AS h
WHERE NOT EXISTS (
  SELECT 1 FROM auth_events AS e WHERE e.host_id=h.host_id
);
```

The only result is idle01. Before alerting, check the source's enrollment date and expected activity. A planned shutdown can be silent too. NOT EXISTS also avoids the surprise that a NULL in a NOT IN subquery can make the comparison unknown.

## Prove the duplicate count

```sql
SELECT COUNT(*) AS joined_rows,
       COUNT(DISTINCT e.event_id) AS distinct_events,
       COUNT(n.note_id) AS actual_notes
FROM auth_events AS e
LEFT JOIN case_notes AS n ON n.event_id=e.event_id;
```

The join returns 10 rows for 9 events and 3 notes. Event 101 occurs twice. DISTINCT may repair an event count but it cannot generally repair a sum of repeated measurements. Reduce the detail table to the target grain first.

```sql
WITH note_counts AS (
  SELECT event_id, COUNT(*) AS n FROM case_notes GROUP BY event_id
)
SELECT e.host_id, COUNT(*) AS events, SUM(COALESCE(n.n,0)) AS notes
FROM auth_events AS e
LEFT JOIN note_counts AS n ON n.event_id=e.event_id
GROUP BY e.host_id ORDER BY e.host_id;
```

Host 1 has four events and three notes. Hosts 2 and 3 have no notes. Add the event counts together to prove the original total survived. A CROSS JOIN produces every possible pair. Four hosts times nine events gives 36 combinations, useful for an intentional grid and usually a sign of a missing join condition otherwise.

## References

[SQL joins](https://www.postgresql.org/docs/16/queries-table-expressions.html) · [SQLite SELECT](https://www.sqlite.org/lang_select.html)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Filter, sort and summarize rows](03-read.md) · [Next · Build reports with subqueries, CTEs and set operations](05-ctes.md)
