# Filter, sort and summarize rows

> Open a fresh [event lab](../../labs/docs/01-event-lab.md) with `python3 12-databases/labs/scripts/event-lab.py shell`. Enter one SQL statement at a time. Use `.quit` to discard the copy.

An operations team asks how many events came from known identities and how many failed. First inspect individual rows. Then decide what one output row should represent before grouping.

## Filter before counting

```sql
SELECT event_id, actor, outcome,
       CASE WHEN actor IS NULL THEN 'unknown' ELSE 'named' END AS identity_state
FROM auth_events
WHERE outcome = 'FAIL' AND (actor = 'alex' OR actor IS NULL)
ORDER BY occurred_s, event_id;
```

Expect 101, 102, 103, 107 and 106 in chronological order. Parentheses keep the unknown-actor test inside the failure condition. `actor = NULL` yields unknown and does not select the missing value. Use IS NULL. COALESCE can supply a display label, but keep the raw missing value for investigation.

```sql
SELECT COUNT(*) AS total, COUNT(actor) AS named,
       COUNT(DISTINCT actor) AS distinct_names,
       SUM(CASE WHEN outcome = 'FAIL' THEN 1 ELSE 0 END) AS failed
FROM auth_events;
SELECT host_id, COUNT(*) AS failures
FROM auth_events
WHERE outcome='FAIL'
GROUP BY host_id
HAVING COUNT(*) >= 2
ORDER BY failures DESC, host_id;
```

The summary is 9 total, 8 with an actor, 3 distinct known names and 5 failures. Only host 1 has at least two failures. WHERE filters individual records. HAVING filters groups after aggregation. COUNT(column) skips NULLs. AVG also omits NULLs, which can change the denominator of a health metric.

## Page through tied timestamps

```sql
SELECT occurred_s, event_id FROM auth_events
ORDER BY occurred_s, event_id LIMIT 5;
SELECT occurred_s, event_id FROM auth_events
WHERE occurred_s > 1735689640
   OR (occurred_s = 1735689640 AND event_id > 107)
ORDER BY occurred_s, event_id LIMIT 5;
```

The first page ends with 107. The next starts with 109 at the same second. Using only `occurred_s > 1735689640` silently skips 109. Keyset pagination [continuing from the last sort key] requires a unique, stable ordering. Concurrent updates and backfilled older events can still change the result. For an export, define a consistent read or a bounded replay window and deduplicate.

For a minute starting at midnight, use `occurred_s >= 1735689600 AND occurred_s < 1735689660`. That half-open interval excludes the first second of the next minute. SQL Server uses TOP or OFFSET/FETCH rather than LIMIT.

## References

[SELECT processing](https://www.sqlite.org/lang_select.html) · [Aggregate functions](https://www.sqlite.org/lang_aggfunc.html) · [PostgreSQL comparison operators](https://www.postgresql.org/docs/16/functions-comparison.html)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Design tables, keys and constraints](../../fundamentals/docs/02-design.md) · [Next · Join tables without losing or double-counting records](04-joins.md)
