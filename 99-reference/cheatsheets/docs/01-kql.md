# KQL Cheatsheet

> **Status:** imported · **Source:** Google Docs — "KQL Sheetsheet" (by Poorna Teja) · **Applies to:** Microsoft Sentinel, Defender XDR, Azure Monitor, Log Analytics, Azure Data Explorer

Kusto Query Language (KQL) is a read-only language for searching, filtering, transforming and analyzing large volumes of log data. Every query starts with a table and chains operators with the pipe (`|`).

```kusto
SecurityEvent
| where EventID == 4625
| project TimeGenerated, Account
| order by TimeGenerated desc
```

Pipeline mental model: **Table → Filter → Transform → Aggregate → Sort → Display**

## Basic commands

| Command | Purpose |
|---|---|
| `where` | Filter rows |
| `project` | Select columns |
| `extend` | Create new calculated columns |
| `distinct` | Return unique values |
| `order by` | Sort results (alias: `sort by`) |
| `take` | Return sample rows |
| `summarize` | Group and aggregate data |

## Comparison operators

| Operator | Description | Case sensitive | Example |
|---|---|---|---|
| `==` | Exact match | ✅ | `EventID == 4625` |
| `=~` | Exact match, case-insensitive | ❌ | `Account =~ "admin"` |
| `!=` | Not equal | ✅ | `EventID != 4624` |
| `!~` | Not equal, case-insensitive | ❌ | `Account !~ "guest"` |
| `>` | Greater than | N/A | `Duration > 60` |
| `<` | Less than | N/A | `Duration < 60` |
| `>=` | Greater than or equal | N/A | `Count >= 5` |
| `<=` | Less than or equal | N/A | `Count <= 10` |
| `between` | Value within a range | N/A | `Duration between (10 .. 20)` |

## List operators

| Operator | Purpose | Example |
|---|---|---|
| `in` | Match one of many values | `EventID in (4624, 4625)` |
| `!in` | Exclude multiple values | `EventID !in (4624, 4625)` |

`in` replaces long chains of `or` conditions.

## String operators

| Operator | Purpose | Case sensitive |
|---|---|---|
| `has` | Whole-word search | ❌ |
| `has_cs` | Whole-word search | ✅ |
| `contains` | Partial string search | ❌ |
| `contains_cs` | Partial string search | ✅ |
| `startswith` | Starts with | ❌ |
| `startswith_cs` | Starts with | ✅ |
| `endswith` | Ends with | ❌ |
| `endswith_cs` | Ends with | ✅ |
| `matches regex` | Regular expression match | Depends on regex |

- `has` is generally faster than `contains` because it matches indexed whole terms; prefer `has` when you need word-level matching.
- Use `_cs` variants only when case matters.

## Aggregation functions

| Function | Purpose |
|---|---|
| `count()` | Count rows |
| `sum()` | Sum values |
| `avg()` | Average value |
| `min()` | Smallest value |
| `max()` | Largest value only |
| `arg_max()` | Return the complete row with the largest value |
| `arg_min()` | Return the complete row with the smallest value |

In Sentinel, `arg_max(TimeGenerated, *)` is usually what you want for "latest record per user/device" — `max()` returns only the value, not the row.

## Quick comparisons

| Operator A | Operator B | Key difference |
|---|---|---|
| `==` | `=~` | Case-sensitive vs case-insensitive |
| `!=` | `!~` | Case-sensitive vs case-insensitive |
| `has` | `contains` | Whole word vs partial string |
| `project` | `extend` | Select columns vs create new columns |
| `distinct` | `summarize` | Remove duplicates vs aggregate data |
| `max()` | `arg_max()` | Largest value vs entire row containing the largest value |
| `order by asc` | `order by desc` | Oldest first vs newest first |
| `in` | Multiple `or` | Cleaner syntax for multiple values |

- `order by` and `sort by` are identical; `sort by` is an alias.
- `asc` sorts smallest/oldest → largest/newest; `desc` reverses it.

## Modules covered in the source

1. Query structure — tables, pipes, pipeline model
2. Comparison operators
3. List operators (`in`, `!in`) — replacing multiple `or`, performance, Sentinel examples
4. String operators — whole-word vs partial, case sensitivity, performance
5. Column operations — `project`, `extend`, `distinct`
6. Sorting & sampling — `order by`, `take`
7. Aggregation — `summarize`, `count()`, `sum()`, `avg()`, `min()`, `max()`, `arg_max()`, `arg_min()`
8. Practical SOC examples — failed/successful logons, latest login per user, top failed accounts, latest device activity, unique users, latest alerts
9. Differences and "why" questions — covered in the tables above

## References

- Microsoft: [KQL overview](https://learn.microsoft.com/en-us/kusto/query/)
- Microsoft Sentinel: [KQL quick reference](https://learn.microsoft.com/en-us/azure/sentinel/kusto-resources)
- Related: [Security section](../../../08-security/overview/docs/00-index.md), [Cheatsheets index](00-index.md)
