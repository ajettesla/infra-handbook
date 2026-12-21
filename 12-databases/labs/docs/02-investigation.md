# Final lab — prove a sign-in sequence

> Open a fresh [event lab](../../labs/docs/01-event-lab.md) with `python3 12-databases/labs/scripts/event-lab.py shell`. Enter one SQL statement at a time. Use `.quit` to discard the copy.

A report claims an account failed authentication three times and then signed in successfully. Establish exactly what your records can prove. Start with [the nine fictional events](01-event-lab.md). Use source time for ordering, receipt time for collection health and event IDs for evidence.

## Define the match before running it

For each success, count distinct stored attempts on the same host, account and source IP during the preceding 60 seconds. Include a failure exactly 60 seconds before success. Exclude the success timestamp itself. Unknown actors cannot match under normal equality. One output row should represent one success. The lab's unique source key prevents repeated deliveries of a single source event.

```sql
CREATE TEMP VIEW sign_in_matches AS
SELECT s.event_id AS success_id, s.host_id, s.actor, s.source_ip,
       COUNT(*) AS preceding_failures
FROM auth_events AS s
JOIN auth_events AS f
  ON f.host_id=s.host_id AND f.actor=s.actor AND f.source_ip=s.source_ip
 AND f.occurred_s >= s.occurred_s-60 AND f.occurred_s < s.occurred_s
WHERE s.outcome='OK' AND f.outcome='FAIL'
GROUP BY s.event_id,s.host_id,s.actor,s.source_ip
HAVING COUNT(*)>=3;
SELECT * FROM sign_in_matches ORDER BY success_id;
SELECT event_id,occurred_s,received_s,outcome FROM auth_events
WHERE host_id=1 AND actor='alex' AND source_ip='192.0.2.10'
ORDER BY occurred_s,event_id;
```

Only 104 matches. Failures 101, 102 and 103 precede it by 45, 35 and 25 seconds. Event 107 belongs to the same actor on a different host and address. Events 107 and 109 share a timestamp. An ID tie breaker cannot prove that one occurred before the other. The [standalone report](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/labs/config/05-sequence.sql) uses this same logic without the view.

## Change one fact at a time

Keep the view in the current session. Test the inclusive lower boundary, one second outside it, and an ambiguous simultaneous event. All times are synthetic.

```sql
BEGIN;
UPDATE auth_events SET occurred_s=1735689585 WHERE event_id=101;
SELECT COUNT(*) FROM sign_in_matches;
UPDATE auth_events SET occurred_s=1735689584 WHERE event_id=101;
SELECT COUNT(*) FROM sign_in_matches;
UPDATE auth_events SET occurred_s=1735689645 WHERE event_id=101;
SELECT COUNT(*) FROM sign_in_matches;
ROLLBACK;
BEGIN;
UPDATE auth_events SET source_ip='192.0.2.99' WHERE event_id=102;
SELECT COUNT(*) FROM sign_in_matches;
ROLLBACK;
SELECT COUNT(*) FROM sign_in_matches;
```

Expected counts are 1, 0, 0, 0 and 1. If an alert survives an IP change, inspect the join keys. If the simultaneous attempt counts, inspect the upper comparison. A success can overlap another success's lookback. Decide whether a case should group related matches. This query counts all preceding failures in the window, including across an intervening success. Requiring consecutive failures is a different rule.

## Deliver the investigation

Record one observation, one uncertainty and one next check. The evidence supports three failed records followed by a successful record with matching fields. It does not prove an account compromise or a human identity. Review credential changes, approved automation, subsequent access, session details and collection delay. Confirm that clock skew, source resets, collation and repeated events cannot explain the match. Compare your independent query with `python3 12-databases/labs/scripts/event-lab.py reports`.

For a recovery check run `python3 12-databases/labs/scripts/event-lab.py check`. It restores a separate copy and repeats the same detection after a change to the original. Write down which recovery evidence still requires a full production-like rehearsal, including credentials, keys, authorization and elapsed time.

## References

[Join semantics](https://www.postgresql.org/docs/16/queries-table-expressions.html) · [SQLite transactions](https://www.sqlite.org/lang_transaction.html) · [Comparison and NULL](https://www.postgresql.org/docs/16/functions-comparison.html)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Investigate database activity and missing logs](../../logging/docs/02-detections.md)
