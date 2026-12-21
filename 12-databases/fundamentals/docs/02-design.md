# Design tables, keys and constraints

> Open a fresh [event lab](../../labs/docs/01-event-lab.md) with `python3 12-databases/labs/scripts/event-lab.py shell`. Enter one SQL statement at a time. Use `.quit` to discard the copy.

Start with three questions. What does a single row mean? Which values identify that row when a message is delivered twice? Which facts must stay true when more than one user writes?

## Design the relationships

| Table | One row | Identity rule | Relationship |
|---|---|---|---|
| hosts | One enrolled source | host_id and a separate unique hostname | One host may send zero or many events |
| auth_events | One source event | event_id plus a unique host_id and source_record pair | Every event belongs to a host |
| case_notes | One analyst note | note_id | A single event can receive multiple notes |

A natural key comes from the domain, such as a source identifier. A surrogate key [generated local ID] gives other tables a short stable reference. Generating a different local ID on every retry would still allow duplicate source events unless you also enforce their business identity. In production, account for host replacement, log resets, tenant and channel when choosing that identity.

```sql
PRAGMA table_info(auth_events);
PRAGMA foreign_key_list(auth_events);
PRAGMA index_list(auth_events);
SELECT source_record, COUNT(*) AS copies
FROM auth_events GROUP BY source_record HAVING COUNT(*) > 1;
```

Source record 1 occurs three times on three different hosts. Adding a unique constraint on source_record alone would reject valid data. A foreign key rejects a child pointing to a missing parent. Our schema does not cascade host deletion, which protects existing event history. Test `DELETE FROM hosts WHERE host_id=1;` in this temporary copy. Expect a constraint error and four hosts afterward.

## Choose types deliberately

Use a date or timestamp with an explicit time convention for real event times. This lab uses integer seconds for portable subtraction. Use fixed precision for amounts, a consistent scale for currency, and integer counters for counts. Floating point can introduce rounding differences. SQLite uses dynamic typing and type affinity [preferred storage type], so declaring VARCHAR(20) alone does not enforce a 20-character limit there. Add explicit validation where limits matter.

A default is used when a column is omitted. NULL represents missing or unknown data. A CHECK can accept an unknown result, so a required value also needs NOT NULL. Test both invalid and absent input on the target engine.

## Reduce inconsistent copies

Normalization [organizing data so one fact has one authoritative location] addresses three practical issues.

1. Keep each note in its own row. A comma-separated list of notes makes individual updates and searches difficult.
2. When a row is identified by a pair, keep facts that depend on only one part in a separate table. The hostname belongs with the host.
3. If a zone has a single owner and contact details, give the zone its own record. Repeating those details in every event would require a mass update when the owner changes.

For many-to-many relationships such as incidents involving multiple events, add a link table with a unique pair of incident_id and event_id. If reports must show the hostname as it was at event time, model that historical fact deliberately. A join to the current hosts table cannot reconstruct an old name.

## References

[PostgreSQL constraints](https://www.postgresql.org/docs/16/ddl-constraints.html) · [SQLite foreign keys](https://www.sqlite.org/foreignkeys.html) · [SQLite data types](https://www.sqlite.org/datatype3.html)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Start the offline SQLite database lab](../../labs/docs/01-event-lab.md) · [Next · Filter, sort and summarize rows](../../sql/docs/03-read.md)
