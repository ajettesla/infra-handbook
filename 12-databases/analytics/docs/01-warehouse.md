# From operational tables to log analytics

Online transaction processing (OLTP) favors short, concurrent reads and writes such as accepting one event. Analytical processing (OLAP) often scans selected fields across many records. A separate reporting system lets expensive investigations run without holding operational resources. It introduces transfer delay, access decisions and the risk of counting the same delivery twice.

## Design the reporting layer

Keep an access-controlled original record and a parsed table with stable event identity, event time, receipt time, source, actor and outcome. Document timestamp units and time zones. Record parser version, source file position and any rejected rows. A Parquet file organizes values by column for analytical scans. A database table adds engine-managed metadata, permissions and query behavior. Exported files need their own access and retention controls.

For an hourly source report, filtering by event time makes sense. For a collector health report, group by receipt time. If a table is partitioned [divided into separately selectable storage ranges] by receipt date, midnight can split one source hour across two partitions. Restrict both the storage partitions and the intended event window. Allow for replay based on measured delivery delays. Deduplicate using the source identity before counting.

## Reproduce two clocks with GoogleSQL

Use an authorized BigQuery project with a query budget. This query uses only inline sample rows. Check the editor's estimate before running. A project can still impose quotas and job permissions.

```sql
WITH events AS (
  SELECT * FROM UNNEST([
    STRUCT(107 AS id, 1735689640 AS occurred_s, 1735689730 AS received_s),
    STRUCT(108 AS id, 1735689660 AS occurred_s, 1735689660 AS received_s),
    STRUCT(109 AS id, 1735689640 AS occurred_s, 1735689660 AS received_s)
  ])
)
SELECT id, TIMESTAMP_SECONDS(occurred_s) AS event_time,
       TIMESTAMP_SECONDS(received_s) AS arrival_time,
       received_s - occurred_s AS delay_s,
       received_s - LAG(received_s) OVER (ORDER BY received_s,id) AS arrival_gap_s
FROM events ORDER BY received_s,id;
```

The display order is 108, 109 and 107. The gaps are NULL, 0 and 70 seconds. Event 107 has a delay of 90 seconds. Compare with [the SQLite report](../../sql/docs/06-windows.md) which displays source order. Ordering by a tie breaker produces a stable presentation without proving exact occurrence order.

## Operate a real report

Use a partition filter and only needed columns. Consider clustering by frequent selective fields such as host or source type. Estimate bytes with a dry run, set maximum bytes billed where applicable and inspect job statistics afterward. LIMIT alone can leave the input scan expensive. Reconcile daily distinct source IDs, arrival counts and parse failures against the source. Preserve the original time precision when the source supplies fractions of a second.

BigQuery job and data access audit records answer who used the warehouse. Your stored sign-in events describe the monitored systems. Managed security products can expose a different schema and SQL subset. Inspect exported fields, units and available permissions before moving a query into a SIEM.

## References

[BigQuery overview](https://docs.cloud.google.com/bigquery/docs/introduction) · [Partitions](https://docs.cloud.google.com/bigquery/docs/partitioned-tables) · [Cost controls](https://docs.cloud.google.com/bigquery/docs/best-practices-costs) · [BigQuery audit logs](https://docs.cloud.google.com/bigquery/docs/reference/auditlogs) · [Parquet queries](https://duckdb.org/docs/stable/data/parquet/overview)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Use Redis keys, expiry and persistence](../../nosql/docs/02-redis.md) · [Next · Enable database auditing and verify collection](../../logging/docs/01-audit-pipeline.md)
