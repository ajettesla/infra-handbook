# Investigate database activity and missing logs

> Open a fresh [event lab](../../labs/docs/01-event-lab.md) with `python3 12-databases/labs/scripts/event-lab.py shell`. Enter one SQL statement at a time. Use `.quit` to discard the copy.

The event lab contains simulated sign-ins, not vendor audit exports. Use it to practice time and identity logic. Then verify the equivalent fields in your own [collection pipeline](01-audit-pipeline.md). A real server can serve several databases and a proxy can hide the original client.

## Start with a health check

Pretend it is 00:02:20 UTC on 1 January 2025. Examine the preceding 60 seconds of arrivals, including the start and excluding the end. Keep the enrollment list outside the time filter.

```sql
WITH latest AS (
  SELECT h.host_id, h.hostname, MAX(e.received_s) AS last_s,
         SUM(CASE WHEN e.received_s >= 1735689680 THEN 1 ELSE 0 END) AS recent
  FROM hosts AS h LEFT JOIN auth_events AS e
    ON e.host_id=h.host_id AND e.received_s < 1735689740
  GROUP BY h.host_id,h.hostname
)
SELECT hostname, recent, 1735689740-last_s AS age_s,
       CASE WHEN last_s IS NULL THEN 'never seen'
            WHEN recent=0 THEN 'quiet' ELSE 'arriving' END AS state
FROM latest ORDER BY host_id;
```

Expect dc01 quiet at 94 seconds and fs01 quiet at 61. db01 is arriving with an age of 10 seconds, because record 107 arrived late. idle01 has never been seen in the supplied history. A fresh arrival does not guarantee fresh source activity. A quiet application can be healthy. Compare a control event, expected activity hours, enrollment date, source file growth and collector state before opening an incident.

## Develop a signal with evidence

| Hypothesis | Fields and comparison | Benign explanation and confirmation |
|---|---|---|
| Unexpected permission expansion | Actor, target grantee, privilege, object, scope, prior and new membership, success | Compare with release job, approved ticket and effective permissions in a new session |
| Repeated denial followed by success | Instance, user, client, authentication result, event order and distinct attempt IDs | Password rotation, application retry or shared gateway. Confirm real login and subsequent activity |
| Unusual sensitive table read | Effective identity, table, session, time and normal application profile | Scheduled reporting or backup. Check returned rows and approved export destination separately |
| Audit coverage changed | Policy change or service state, responsible actor, control-plane logs and expected control event | Planned maintenance, permissions or full disk. Verify active settings directly |
| Sudden increase in read volume | Baseline by role, query shape, rows or bytes where available | New report or batch window. A statement count is a poor proxy for data size |

For an access grant at 09:00 and a read at 09:03, first establish that the **recipient** of the grant matches the reading identity through direct or group rights. The administrator who made the grant could be a different person. Confirm database and object scope, when the grant took effect and whether the reader already had access. Treat a shared service account as an unresolved human identity until you correlate an application request.

## Make it reviewable

Save the original record references, UTC bounds, affected assets, field mappings, included and excluded events, expected duplicate behavior and plausible alternative explanations. Test one known match and separate near misses. Use a measured delay allowance for late arrivals and deduplicate alerts by a stable key. Time-limit exclusions and retain the ability to see excluded volume. Move to the [sign-in sequence lab](../../labs/docs/02-investigation.md).

## References

[PostgreSQL audit classes](https://github.com/pgaudit/pgaudit) · [SQL Server audit groups](https://learn.microsoft.com/en-us/sql/relational-databases/security/auditing/sql-server-audit-action-groups-and-actions) · [Oracle unified trail](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/UNIFIED_AUDIT_TRAIL.html) · [SQL window functions](https://www.sqlite.org/windowfunctions.html)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Enable database auditing and verify collection](01-audit-pipeline.md) · [Next · Final lab — prove a sign-in sequence](../../labs/docs/02-investigation.md)
