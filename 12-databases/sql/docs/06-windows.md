# Window functions and ingestion delay

> Open a fresh [event lab](../../labs/docs/01-event-lab.md) with `python3 12-databases/labs/scripts/event-lab.py shell`. Enter one SQL statement at a time. Use `.quit` to discard the copy.

An aggregate query can reduce a group to one row. A window function calculates across related rows while keeping each input row. That is useful when an analyst needs both an event ID and the time since the previous arrival.

## Keep the clocks separate

```sql
WITH timeline AS (
  SELECT host_id, event_id, occurred_s, received_s,
         LAG(occurred_s) OVER (
           PARTITION BY host_id ORDER BY occurred_s,event_id
         ) AS prev_source,
         LAG(received_s) OVER (
           PARTITION BY host_id ORDER BY received_s,event_id
         ) AS prev_received
  FROM auth_events
)
SELECT host_id, event_id, received_s-occurred_s AS delay_s,
       occurred_s-prev_source AS source_gap_s,
       received_s-prev_received AS arrival_gap_s
FROM timeline ORDER BY host_id,occurred_s,event_id;
```

Delay compares two clocks for one record. A source gap compares neighboring source timestamps. An arrival gap compares neighboring receipt timestamps. Each partition starts with a missing predecessor. Do not silently replace that NULL with zero. The outer sort changes display order only.

For db01, source events 107 and 109 share a timestamp. Event 107 arrives 90 seconds late, 70 seconds after the prior arrival. Events 108 and 109 both arrived at second 60. Their deterministic order uses event_id. A tie breaker creates a repeatable display but does not establish which action actually happened first. Investigate event 106's negative delay before calculating operational targets.

## Latest arrival and running counts

```sql
WITH ranked AS (
  SELECT host_id, event_id, outcome,
         ROW_NUMBER() OVER (
           PARTITION BY host_id ORDER BY received_s DESC, event_id DESC
         ) AS newest,
         SUM(CASE WHEN outcome='FAIL' THEN 1 ELSE 0 END) OVER (
           PARTITION BY host_id ORDER BY received_s,event_id
           ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
         ) AS failures_so_far
  FROM auth_events
)
SELECT host_id, event_id, failures_so_far FROM ranked
WHERE newest=1 ORDER BY host_id;
```

Expect 104, 106 and 107 as the newest arrivals. Their cumulative failures are 3, 1 and 1. RANK assigns equal positions to tied values and leaves gaps. DENSE_RANK removes those gaps. ROW_NUMBER assigns one position per row. Explicit ROWS counts physical rows rather than grouping tied sort values into a shared frame.

For real ingestion metrics group by tenant, host, log source and event type as appropriate. Record the population size and number of non-null gaps. A query filtered to the last hour may need the preceding record outside that hour to calculate the first gap correctly.

## References

[Window functions](https://www.sqlite.org/windowfunctions.html) · [PostgreSQL windows](https://www.postgresql.org/docs/16/tutorial-window.html)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Build reports with subqueries, CTEs and set operations](05-ctes.md) · [Next · Make safe changes and handle retries](07-changes.md)
