# Build reports with subqueries, CTEs and set operations

> Open a fresh [event lab](../../labs/docs/01-event-lab.md) with `python3 12-databases/labs/scripts/event-lab.py shell`. Enter one SQL statement at a time. Use `.quit` to discard the copy.

A common table expression (CTE) is a named query scoped to one statement. Use it to separate measurement from filtering. A subquery [query inside a query] can produce a single comparison value or a set of rows. Readability alone does not determine execution speed. Inspect the plan.

## Compare each host with the group

```sql
WITH counts AS (
  SELECT h.host_id, h.hostname, COUNT(e.event_id) AS n
  FROM hosts AS h LEFT JOIN auth_events AS e ON h.host_id=e.host_id
  GROUP BY h.host_id, h.hostname
)
SELECT hostname, n FROM counts
WHERE n > (SELECT AVG(n) FROM counts)
ORDER BY n DESC, hostname;
```

Four enrolled hosts share nine events. The average is 2.25. dc01 and db01 are above it. Omitting idle01 would change the denominator and the answer. Check what the baseline population represents before interpreting an outlier.

## Generate missing time buckets

```sql
WITH RECURSIVE buckets(start_s) AS (
  SELECT 1735689600
  UNION ALL
  SELECT start_s + 60 FROM buckets WHERE start_s < 1735689720
)
SELECT b.start_s, COUNT(e.event_id) AS events
FROM buckets AS b
LEFT JOIN auth_events AS e
  ON e.occurred_s >= b.start_s AND e.occurred_s < b.start_s + 60
GROUP BY b.start_s ORDER BY b.start_s;
```

Expect 7, 2 and 0 events. The starting expression creates the first row. Each later step adds 60 seconds until the stopping condition fails. Always test the upper limit on a small range. A reporting calendar can be simpler for large repeated ranges. SQL Server uses a different recursive CTE syntax.

## Combine or compare result sets

```sql
SELECT actor FROM auth_events WHERE outcome='FAIL' AND actor IS NOT NULL
INTERSECT
SELECT actor FROM auth_events WHERE outcome='OK';
SELECT host_id FROM hosts
EXCEPT
SELECT host_id FROM auth_events;
```

The first result is alex. The second is host 4. UNION removes duplicate result rows while UNION ALL preserves them. When combining two collectors' raw records, keep provenance [where each record originated] and deduplicate explicitly by the correct source identity. A blanket UNION can collapse separate but similar events. Verify dialect support and matching column order and types.

## References

[WITH and recursive queries](https://www.sqlite.org/lang_with.html) · [Combining queries](https://www.postgresql.org/docs/16/queries-union.html)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Join tables without losing or double-counting records](04-joins.md) · [Next · Window functions and ingestion delay](06-windows.md)
