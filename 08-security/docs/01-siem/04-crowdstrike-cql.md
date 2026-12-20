> **Status:** imported · **Source:** repo `ajettesla/CQL` (`CQL.md`) · **Last tested:** — · **Applies to:** CrowdStrike Falcon LogScale (Cloud / Self-Hosted), CQL

# CrowdStrike Query Language (CQL) — Complete Reference (v1.0)

> **Research baseline**: 19 November 2026 | **Products**: Falcon LogScale Cloud / Self-Hosted (latest)

---

## 📋 Quick Navigation

<details open>
<summary><strong>📖 Chapters (click to expand/collapse)</strong></summary>

### Part I — Foundations
| Chapter | Title | Type | Key Topics |
|---------|-------|------|------------|
| [Ch 1](#chapter-1--foundations-events-repositories-tagged-fields--data-model) | Foundations | **Concept** | Events, repositories, tagged fields, parsers, data model |

### Part II — Syntax & Language Fundamentals
| Chapter | Title | Type | Key Topics |
|---------|-------|------|------------|
| [Ch 2](#chapter-2--query-syntax-fundamentals--statement-ordering) | Query Syntax | **Procedure** | Pipeline model, CQL vs SPL, filtering, transformations, aggregation, statement ordering |

### Part III — Functions & Data Reference
| Chapter | Title | Type | Key Topics |
|---------|-------|------|------------|
| [Ch 3](#chapter-3--cql-functions-reference-classified-by-role) | Functions Reference | **Reference** | 60+ functions classified by role (🔍🔄📊📝🌐📈) |
| [Ch 8](#chapter-8--arrays--nested-data) | Arrays & Nested Data | **Reference** | array:*, objectArray:*, flat vs nested, reduce family |

### Part IV — Detection & Hunting Patterns
| Chapter | Title | Type | Key Topics |
|---------|-------|------|------------|
| [Ch 4](#chapter-4--threat-hunting-patterns--mitre-attck-mapping) | Threat Hunting | **Procedure** | MITRE ATT&CK mapped patterns: process, network, auth, persistence, evasion, exfil |

### Part V — Correlation & Joins
| Chapter | Title | Type | Key Topics |
|---------|-------|------|------------|
| [Ch 5](#chapter-5--joins-lookups--multi-event-correlation) | Joins & Lookups | **Procedure** | join, selfJoin, defineTable+match, readFile — decision guide with 200k limit |
| [Ch 9](#chapter-9--correlating-events-joins-self-joins-lookups) | Correlating Events | **Worked Example** | join, selfJoin, defineTable+match, readFile, process trees, sessionization |

### Part VI — Dashboards & Visualization
| Chapter | Title | Type | Key Topics |
|---------|-------|------|------------|
| [Ch 6](#chapter-6--dashboards-widgets--visualization) | Dashboards | **Procedure** | 11 widget types, parameters, sharing, best practices |

### Part VII — Performance & Optimization
| Chapter | Title | Type | Key Topics |
|---------|-------|------|------------|
| [Ch 7](#chapter-7--performance-optimization--reference) | Performance | **Reference** | Segment files, cardinality, join limits, optimization checklist, decision tables |

### Part VIII — Falcon Platform Context
| Chapter | Title | Type | Key Topics |
|---------|-------|------|------------|
| [Ch 10](#chapter-10--falcon-platform-context) | Falcon Platform Context | **Concept** | Sensor to LogScale data flow, Falcon Data Replicator, Fusion correlation |
| [Ch 11](#chapter-11--falcon-event-catalog) | Falcon Event Catalog | **Reference** | ProcessRollup2, NetworkConnectIP4, DnsRequest, UserLogon, Registry, File, ASEP events |
| [Ch 12](#chapter-12--getting-data-in-and-parsing) | Getting Data In and Parsing | **Procedure** | Ingestion options, parser structure, timestamp handling, field naming |
| [Ch 13](#chapter-13--alerts-and-scheduled-searches) | Alerts and Scheduled Searches | **Procedure** | Trigger design, throttling, alert actions, scheduled search limits |
| [Ch 14](#chapter-14--detection-quality) | Detection Quality | **Procedure** | False-positive tuning, allowlists, createEvents() testing, ATT&CK mappings |
| [Ch 15](#chapter-15--cross-platform-detection-scenarios) | Cross-Platform Detection Scenarios | **Reference** | 10 patterns in CQL, YARA-L, and SPL |

</details>

<details>
<summary><strong>🔧 Quick Reference Tables</strong></summary>

- [Filter Function Decision Table](#7111-filter-function-decision-table)
- [Aggregation Function Quick Reference](#7112-aggregation-function-quick-reference)
- [Join Method Decision Guide](#7113-join-method-decision-guide)
- [CQL vs SPL Syntax Cheat Sheet](#7114-cql-vs-spl-syntax-cheat-sheet)
- [Statement Ordering Cheat Sheet](#7115-statement-ordering-cheat-sheet)
- [Common Mistakes & Anti-Patterns](#7116-common-mistakes--anti-patterns)
- [Glossary](#7117-glossary)

</details>

<details>
<summary><strong>🎯 By Use Case</strong></summary>

| Goal | Start Here |
|------|------------|
| New to LogScale | [Chapter 1](#chapter-1--foundations-events-repositories-tagged-fields--data-model) → [Chapter 2](#chapter-2--query-syntax-fundamentals--statement-ordering) |
| Writing queries | [Chapter 2](#chapter-2--query-syntax-fundamentals--statement-ordering) → [Chapter 3](#chapter-3--cql-functions-reference-classified-by-role) |
| Threat hunting | [Chapter 4](#chapter-4--threat-hunting-patterns--mitre-attck-mapping) |
| Correlating events | [Chapter 5](#chapter-5--joins-lookups--multi-event-correlation) → [Chapter 9](#chapter-9--correlating-events-joins-self-joins-lookups) |
| Arrays/JSON hunting | [Chapter 8](#chapter-8--arrays--nested-data) |
| Building dashboards | [Chapter 6](#chapter-6--dashboards-widgets--visualization) |
| Optimizing queries | [Chapter 7](#chapter-7--performance-optimization--reference) |
| SPL → CQL migration | [CQL vs SPL Table](#22-cql-vs-spl-critical-syntax-differences) → [Cheat Sheet](#7114-cql-vs-spl-syntax-cheat-sheet) |

</details>

---

## 🎯 Why This Reference Exists

Most LogScale resources teach functions in isolation. This reference teaches **decision-making**: when to use each function, why alternatives exist, and how they behave differently in live queries vs scheduled searches vs dashboards.

**Target audience**: SOC analysts, threat hunters, detection engineers, and LogScale architects working with CrowdStrike Falcon LogScale.

### Structure

| Part | Topic | Purpose |
|------|-------|---------|
| Ch 1 | Foundations | Events, repositories, tagged fields, parsers, data model |
| Ch 2 | Syntax Fundamentals | Pipeline model, CQL vs SPL, optimal statement ordering |
| Ch 3 | Functions Reference | Every function classified by role (filter/transform/aggregate/parse/enrich/visualize) |
| Ch 4 | Threat Hunting | MITRE ATT&CK mapped patterns, real detection logic |
| Ch 5 | Joins & Lookups | join, selfJoin, defineTable+match, readFile — when to use each |
| Ch 6 | Dashboards | Widget types, configuration, parameters, sharing |
| Ch 7 | Performance | Segment files, cardinality, join limits, optimization checklist |

### Key Features

| Feature | Description |
|---------|-------------|
| **Function Classification** | Every function tagged: filtering, transformation, aggregation, parsing, enrichment, visualization |
| **CQL vs SPL Mapping** | Side-by-side syntax with semantic differences explained |
| **Statement Ordering** | Tag filters → field filters → transforms → aggregations → post-processing |
| **Threat Hunting Patterns** | Real detection logic: brute force, beaconing, process chains, lateral movement |
| **Join Decision Guide** | join vs selfJoin vs defineTable+match with 200k row limit awareness |
| **Performance Mindset** | Tagged fields (indexed), cardinality management, filter-before-transform |

---

## Evidence Standard (Required for All Examples)

Every substantial example in this reference follows this standard:

| Requirement | Description |
|-------------|-------------|
| **Product & Version** | Falcon LogScale Cloud / Self-Hosted (version) |
| **Input Example** | Small synthetic event showing relevant fields (via `createEvents()`) |
| **Exact Query** | Copy-pasteable CQL |
| **Expected Output** | Table or description of result |
| **Why This Function** | Explanation of classification & intent |
| **Performance Note** | Tag filter usage, cardinality impact, join limits |
| **Official LogScale Reference** | Link to current docs |

**Official documentation is the authority.** Community examples and GitHub repositories are useful for learning patterns and troubleshooting, but must not override current product documentation.

---

# Chapter 1 — Foundations: Events, Repositories, Tagged Fields & Data Model

**Part:** I — Foundations  
**Type:** Concept

---

<details open>
<summary><strong>## 1.1 Why This Chapter Exists</strong></summary>

Before writing **CQL** queries, you must understand **what you are querying**. Most beginners start with syntax:

```cql
// CQL
#event_simpleName=ProcessRollup2
| ImageFileName="powershell.exe"
| groupBy([ComputerName], function=count())
```

They learn syntax but don't understand where `#event_simpleName`, `ImageFileName`, `ComputerName`, `@timestamp`, `@rawstring` come from. That becomes a problem when working with:
- Parsers (index-time field extraction)
- Tagged fields (the performance key) → [§1.6](#16-tagged-fields-tag-the-performance-key)
- Repositories vs Views → [§1.4](#14-what-is-a-repository), [§1.5](#15-views-curated-subsets-of-repositories)
- Ingestion-time vs search-time processing → [§1.10](#110-ingestion-time-vs-search-time-processing)
- CrowdStrike Parsing Standard (CPS) → [§1.10](#crowdstrike-parsing-standard-cps-12)

**This chapter gives you the vocabulary for everything that follows.**

</details>

---

<details>
<summary><strong>## 1.2 What Is a LogScale Event?</strong></summary>

An **event** is a single record representing something that happened at a point in time.

```
┌─────────────────────────────────────────────────────────────┐
│  One LogScale Event                                         │
├─────────────────────────────────────────────────────────────┤
│  @timestamp = 2026-09-23T10:15:22.123Z                     │
│  @rawstring = Sep 23 10:15:22 DC01 user=admin              │
│              EventCode=4625 LogonType=3                    │
│  @id        = 550e8400-e29b-41d4-a716-446655440000         │
│  #repo      = windows                                       │
│  #type      = ProcessRollup2                                │
│  host       = DC01                                          │
│  source     = WinEventLog:Security                         │
│  ImageFileName = C:\Windows\System32\powershell.exe        │
│  CommandLine  = powershell -enc <base64>                   │
│  ComputerName = WORKSTATION01                              │
└─────────────────────────────────────────────────────────────┘
```

**Key insight**: An event is not a "row" in a database. It's a semi-structured blob (`@rawstring`) with metadata fields attached. LogScale stores events in **segment files** (compressed, columnar) optimized for time-series queries → [§7.1](#71-how-logscale-stores-data-segment-files).

</details>

---

<details>
<summary><strong>## 1.3 Where Do Events Come From?</strong></summary>

```
Data Source              →  Collector/Forwarder  →  LogScale  →  Repository
━━━━━━━━━━━━━━━━━━━━━━━━━   ━━━━━━━━━━━━━━━━━━━━   ━━━━━━━━━━   ━━━━━━━━━━━
Windows Event Logs        Falcon Sensor              │       windows
Linux /var/log            Falcon Sensor              │       linux
Firewall syslog           LogScale Collector         │       firewall
Cloud APIs (AWS/Azure/GCP) LogScale Collector        │       cloud
Custom logs               LogScale Collector / HEC   │       custom
Kubernetes audit          Falcon Sensor              │       kubernetes
```

**Critical path**: Data → **Parser** (index-time) → Segment Files → Search (search-time) → [§1.11](#111-parsers-structure-at-ingest)

</details>

---

<details>
<summary><strong>## 1.4 What Is a Repository?</strong></summary>

A **repository** is a physical storage container for events — like a database partition with its own retention, access control, and storage.

```cql
// Query a specific repository (in UI, select repo from dropdown)
// In API: specify repository name in request
```

Repositories control:
- Data retention (time and/or size)
- Access permissions (RBAC)
- Storage tier (hot/warm/cold)
- Parser assignment

**Best practice**: Separate repositories by data domain (windows, linux, firewall, cloud) and/or team.

</details>

---

<details>
<summary><strong>## 1.5 Views: Curated Subsets of Repositories</strong></summary>

A **view** is a logical subset of one or more repositories with optional field filtering and field renaming.

```
Repository: windows (all Windows events)
    │
    ├── View: windows-process (only #event_simpleName=ProcessRollup2*)
    ├── View: windows-auth (only #event_simpleName=UserLogon*)
    └── View: windows-network (only #event_simpleName=NetworkConnect*)
```

Views provide:
- **Data isolation** without duplicating storage
- **Field renaming** for consistent schemas across repos
- **Default time ranges** and **default queries**
- **Access control** at view level

```cql
// Query a view (same syntax, just select view in UI or API)
// In CQL, you don't specify repo/view in the query — it's a UI/API context
```

</details>

---

---

<details open>
<summary><strong>## 1.6 Tagged Fields (`#tag`): The Performance Key 🔑</strong></summary>

**Tagged fields** are fields indexed at ingestion time. They are prefixed with `#` and are the **fastest way to filter** in LogScale → [§7.2](#72-tagged-fields-the-index-advantage).

| Tagged Field | Purpose | Example Values |
|--------------|---------|----------------|
| `#repo` | Repository name | `windows`, `linux`, `firewall` |
| `#type` | Event type / parser output | `ProcessRollup2`, `UserLogon`, `NetworkConnectIP4` |
| `#event_simpleName` | Simplified event type | `ProcessRollup2`, `DnsRequest`, `FileWrite` |

**Why they matter**: Tagged fields use **bloom filters** and **segment-level indexing**. Filtering on `#type=ProcessRollup2` scans only relevant segments — orders of magnitude faster than filtering on non-tagged fields.

```cql
// FAST: Tag filter (uses index)
#event_simpleName=ProcessRollup2

// SLOW: Non-tagged field filter (full scan)
ImageFileName="powershell.exe"

// CORRECT ORDER: Tag first, then field
#event_simpleName=ProcessRollup2
| ImageFileName="powershell.exe"
```

**Official reference**: [Tagged Fields](https://library.humio.com/data-management/tagged-fields.html)

</details>

---

<details>
<summary><strong>## 1.7 Internal Fields (`@*` prefix)</strong></summary>

Fields prefixed with `@` are LogScale-internal. They exist on every event.

| Field | Meaning | Use Case |
|-------|---------|----------|
| `@timestamp` | Event timestamp (ISO 8601, UTC) | Time-range filtering, `bucket()`, `timeChart()` |
| `@rawstring` | Original unparsed event text | Regex extraction, `kvParse()`, debugging |
| `@id` | Unique event UUID | Deduplication, exact event lookup |
| `@ingesttimestamp` | When LogScale ingested the event | Ingestion latency: `eval lag=@ingesttimestamp-@timestamp` |

> **`@rawstring` is the source of truth.** All search-time extractions derive from it → [§3.5.4](#354-regex-with-named-groups-).

</details>

---

<details>
<summary><strong>## 1.8 Default Fields (Common Across Event Types)</strong></summary>

These fields are commonly present depending on the parser and event source.

| Field | Description | Example |
|-------|-------------|---------|
| `#repo` | Repository name (tagged) | `windows` |
| `#type` | Event type / parser name (tagged) | `ProcessRollup2` |
| `host` | Originating hostname | `DC01`, `web-01` |
| `source` | Input source | `WinEventLog:Security`, `/var/log/secure` |
| `ComputerName` | Source computer (CPS standard) | `WORKSTATION01` |
| `aid` | Agent ID (CrowdStrike sensor) | `550e8400-e29b-41d4-a716-446655440000` |

**Search usage:**
```cql
// Tag filters (fastest) → [§1.6](#16-tagged-fields-tag-the-performance-key)
#repo=windows #event_simpleName=ProcessRollup2

// Field filters (after tag filters)
| host="DC01"
| ComputerName="WORKSTATION01"
```

</details>

---

---

<details>
<summary><strong>## 1.9 Field Categories Summary Table</strong></summary>

| Category | Examples | When Available |
|----------|----------|----------------|
| **Internal** | `@timestamp`, `@rawstring`, `@id` | Always |
| **Tagged (indexed)** | `#repo`, `#type`, `#event_simpleName` | At ingestion (parser) → [§1.6](#16-tagged-fields-tag-the-performance-key) |
| **CPS Standard** | `host`, `source`, `ComputerName`, `aid` | At ingestion (CPS parser) → [§1.10](#crowdstrike-parsing-standard-cps-12) |
| **Parser-Extracted** | `ImageFileName`, `CommandLine`, `User`, `ProcessId` | At ingestion (parser) → [§1.11](#111-parsers-structure-at-ingest) |
| **Search-Time (calculated)** | `fileName := lower(ImageFileName)` | At query time (CQL) → [§2.5](#25-transformation-field-assignment-format-regex-split-concat) |

</details>

---

---

<details open>
<summary><strong>## 1.10 Ingestion-Time vs Search-Time Processing ⚙️</strong></summary>

**Most important architectural distinction in LogScale.**

### Search-Time Processing (What you do in CQL)
```cql
#event_simpleName=ProcessRollup2
| ImageFileName="powershell.exe"
| groupBy([ComputerName], function=count())
```
- Runs on **already-indexed** data
- Does **not** modify stored events
- Results exist only for this query → [Ch 2-7](#quick-navigation)

### Ingestion-Time Processing (Parsers)
```
Raw Data → [Parser: regex, kvParse, JSON, CPS] → Structured Event → Segment File
```
- Modifies **what gets stored**
- Affects **all future queries**
- Configured in **Parser** (YAML/JSON in UI or API) → [§1.11](#111-parsers-structure-at-ingest)

### CrowdStrike Parsing Standard (CPS 1.2)
The schema standard for normalizing fields across data sources.
- **Mandatory fields**: `@timestamp`, `#type`, `host`, `source`
- **Standardized field names**: `ImageFileName` (not `Image` or `process_name`), `CommandLine`, `User`, `ProcessId`, `ParentProcessId`, etc.
- **Tagged fields**: `#event_simpleName` for high-level categorization → [§1.6](#16-tagged-fields-tag-the-performance-key)

**Official reference**: [CrowdStrike Parsing Standard 1.2](https://library.humio.com/data-management/crowdstrike-parsing-standard.html)

</details>

---

<details>
<summary><strong>## 1.11 Parsers: Structure at Ingest 📝</strong></summary>

A **parser** transforms raw log lines into structured events at ingestion time.

```yaml
# Example parser (YAML)
name: "windows-security"
tagFields:
  - "#event_simpleName"
parse:
  - regex: "<(?<EventCode>\\d+)>.*User=(?<User>\\w+)"
    field: "@rawstring"
  - kvParse:
      field: "@rawstring"
```

Parser capabilities:
- **Regex extraction** with named groups
- **Key-value parsing** (`kvParse`)
- **JSON parsing** (`parseJson`)
- **Field assignment** and **renaming**
- **Tag assignment** (`#event_simpleName`)
- **Field dropping** (reduce storage)

**Best practice**: Use CPS-compliant parsers. Write custom parsers only for non-standard logs.

**Official reference**: [Parsing Data](https://library.humio.com/data-management/parse-data.html)

</details>

---

<details>
<summary><strong>## 1.12 Filtering, Routing, Enrichment: Three Different Problems 🎯</strong></summary>

| Problem | Question | Search-Time (CQL) | Ingestion-Time (Parser) |
|---------|----------|-------------------|-------------------------|
| **Filtering** | Should this event be queried? | `#type=ProcessRollup2 \| ImageFileName="powershell.exe"` | Parser `dropEvent()` — event never stored |
| **Routing** | Which repository/view? | N/A (query context) | Parser `repo := "windows"` or parser per repo |
| **Enrichment** | Add context to event? | `ipLocation()`, `asn()`, `match()` lookup → [§3.6](#36-enrichment-functions-) | Parser enrichment (GeoIP, ASN at ingest) |

**Why this matters**: Beginners confuse these.
- "Drop debug logs" → Ingestion-time parser `dropEvent()` (saves license, storage)
- "Hide passwords in dashboards" → Search-time `drop()` → [§3.7.4](#374-drop-) or field-level masking
- "Windows logs in one repo, Linux in another" → Ingestion-time routing (parser per repo or `repo` assignment)

</details>

---

<details>
<summary><strong>## 1.13 Key Takeaways ✅</strong></summary>

1. **Events = `@rawstring` + metadata fields**. `@rawstring` is immutable at search time → [§1.2](#12-what-is-a-logscale-event)
2. **Tagged fields (`#tag`) are indexed** — use them **first** for performance → [§1.6](#16-tagged-fields-tag-the-performance-key), [§7.2](#72-tagged-fields-the-index-advantage)
3. **Repositories = physical storage**. Views = logical subsets → [§1.4](#14-what-is-a-repository), [§1.5](#15-views-curated-subsets-of-repositories). Parsers = structure at ingest → [§1.11](#111-parsers-structure-at-ingest)
4. **CPS standardizes field names** — learn the canonical names (`ImageFileName`, `CommandLine`, `User`, `ProcessId`) → [§1.10](#crowdstrike-parsing-standard-cps-12)
5. **Ingestion-time = write path (parsers)**. Search-time = read path (CQL). Different tools → [§1.10](#110-ingestion-time-vs-search-time-processing)
6. **Filtering ≠ Routing ≠ Enrichment**. Know which problem you're solving → [§1.12](#112-filtering-routing-enrichment-three-different-problems)

### Chapter 1 Quick Skepticism — Limitations and Trade-offs

| Approach | When NOT to Use | Trade-off |
|----------|----------------|-----------|
| Tagged field filters (`#tag=value`) | You need to filter on a non-tagged field at search time | Tagged fields require parser configuration at ingest; cannot be added at search time |
| Repositories for data isolation | You need cross-repository queries without views | Repositories are physical boundaries; views are needed for logical subsets |
| Ingestion-time parsing (CPS) | You need schema flexibility or ad-hoc field extraction | Ingestion-time fields are fixed at ingest; search-time extraction is slower but flexible |
| Tag filters vs field filters | You are filtering on a field that is not tagged | Tag filters use the index (fastest); field filters scan `@rawstring` (slower) |
| Filtering vs Routing vs Enrichment | You are doing one but need another | Each solves a different problem — mixing them produces incorrect or slow queries |

</details>

---

⬆️ [Back to Top](#-quick-navigation)

---

# Chapter 2 — Query Syntax Fundamentals & Statement Ordering

**Part:** II — Syntax & Language Fundamentals  
**Type:** Procedure

**Why this exists:** Writing CQL queries is not about memorizing functions — it is about ordering them correctly. A query that transforms before it filters processes every event needlessly. A query that aggregates before it filters loses the individual records you need to investigate. The pipe operator (`|`) executes left to right, so statement order determines both performance and correctness.

**What it is:** The pipeline model, statement ordering rules, and the core CQL vs SPL syntax differences that determine how your query executes.

**How to use it:** Think in pipeline order: tag/field filters first, then transformations, then aggregations, then post-processing. Each `|` passes the output of the previous function to the next. Reordering changes both speed and results.

**What can go wrong:** Filtering after aggregation wastes compute on events you discard. Sorting before filtering sorts the full dataset. Tag filters (`#tag=value`) are fastest because they use the index — field filters are slower. The order is fixed by the pipe; you cannot reorder clauses like SQL.

<details open>
<summary><strong>## 2.1 The Pipeline Model 🔄</strong></summary>

Every CQL query is a **pipeline** — functions connected by `|` (pipe) → [§2.8](#28-optimal-statement-ordering).

```
INPUT EVENTS → [FUNCTION 1] → [FUNCTION 2] → [FUNCTION 3] → OUTPUT RESULTS
                    │              │              │
                    ▼              ▼              ▼
               filtering      transformation   aggregation
```

```cql
#event_simpleName=ProcessRollup2
| ImageFileName="powershell.exe"
| fileName := lower(ImageFileName)
| groupBy([ComputerName], function=count())
| sort(_count, order=desc)
| head(10)
```

Flow:
1. `#event_simpleName=ProcessRollup2` → Tag filter (generates event stream from index) → [§1.6](#16-tagged-fields-tag-the-performance-key)
2. `| ImageFileName="powershell.exe"` → Field filter (filters stream)
3. `| fileName := lower(ImageFileName)` → Transformation (creates new field) → [§2.5](#25-transformation-field-assignment-format-regex-split-concat)
4. `| groupBy([ComputerName], function=count())` → Aggregation (transforms to summary) → [§3.4](#34-aggregation-functions-)
5. `| sort(_count, order=desc)` → Post-processing (reorders rows) → [§3.7.5](#375-sort-)
6. `| head(10)` → Post-processing (limits rows) → [§3.7.6](#376-head--tail-)

</details>

---

<details>
<summary><strong>## 2.2 CQL vs SPL: Critical Syntax Differences ⚠️</strong></summary>

**LogScale CQL is NOT Splunk SPL. Never mix syntax between these languages.** → [Cheat Sheet](#7114-cql-vs-spl-syntax-cheat-sheet)

| Operation | LogScale CQL | NOT Splunk SPL |
|-----------|--------------|----------------|
| **Field assignment** | `newField := value` | `eval newField=value` |
| **String concatenation** | `field1 + " " + field2` or `concat(field1, " ", field2)` | `field1." ".field2` |
| **Rename fields** | `rename(old, as=new)` | `rename old AS new` |
| **Aggregation** | `groupBy(field, function=count())` | `stats count by field` |
| **Time bucketing** | `bucket(span=1h, function=count())` | `bin span=1h \| stats count` |
| **Time series chart** | `timeChart(span=1h, function=count())` | `timechart span=1h count` |
| **Tagged field filter** | `#event_simpleName=ProcessRollup2` | No direct equivalent → [§1.6](#16-tagged-fields-tag-the-performance-key) |
| **Field filter** | `ImageFileName="powershell.exe"` | `ImageFileName="powershell.exe"` |
| **Set membership** | `in(field, values=[a,b,c])` | `field IN (a,b,c)` |
| **Regex match (filter)** | `field=/pattern/i` or `match(field, "pattern")` | `regex field="pattern"` |
| **Field extraction (regex)** | `regex("pattern", field=@rawstring)` | `rex field=_raw "pattern"` |
| **Wildcard in filter** | `field="prefix*"` (prefix only) | `field="prefix*"` (glob) |
| **SQL-like pattern** | `field LIKE "prefix%"` (in `test()`) | `field LIKE "prefix%"` |
| **Boolean AND** | Implicit between filters | `AND` explicit in `where` |
| **Boolean OR** | `in(field, values=[a,b])` or `test()` | `OR` explicit in `where` |
| **Negation (field exists)** | `field=*` | `field=*` |
| **Negation (field not value)** | `field!="value"` | `field!="value"` |
| **Negation (field not value OR missing)** | `not(field="value")` | `NOT field="value"` |

### CQL Does Not Have
- `search` command (use tag/field filters directly) → [§2.3](#23-generating-events-createevents-and-repository-selection)
- `where` command (use `test()` or filter syntax) → [§3.2.4](#324-test-expression-evaluation-)

</details>

---
- `eval` command (use `:=` assignment)
- `stats` command (use `groupBy()` or `stats()`)
- `table` command (use `table()` or `select()`)
- `sort` command (use `sort()` function)
- `head`/`tail` commands (use `head()`/`tail()` functions)
- `join` command (use `join()` function — different semantics)
- `lookup` command (use `match()` + `readFile()` or `defineTable()`)

---

## 2.3 Generating Events: `createEvents()` and Repository Selection

### Repository Selection
In the LogScale UI, you select the repository/view from the dropdown. In API, you specify it in the request. **There is no `FROM` or `search` command in CQL.**

```cql
// In UI: Select repository "windows" from dropdown
// Then run:
#event_simpleName=ProcessRollup2
| ImageFileName="powershell.exe"
```

### `createEvents()` — Synthetic Events for Testing
```cql
// Create synthetic events for testing
createEvents([
  "@timestamp=2026-09-23T10:15:22Z, #event_simpleName=ProcessRollup2, ImageFileName=powershell.exe, CommandLine=powershell -enc ABC, ComputerName=WKS01",
  "@timestamp=2026-09-23T10:16:00Z, #event_simpleName=ProcessRollup2, ImageFileName=cmd.exe, CommandLine=cmd /c whoami, ComputerName=WKS01"
])
| kvParse()
| groupBy([ComputerName], function=count())
```

**Use case**: Testing queries, building lookup tables, creating sample data for dashboards.

<details>
<summary><strong>## 2.4 Filtering: Tag Filters, Field Filters, `in()`, `test()`, `cidr()` 🔍</strong></summary>

### Tag Filters (Fastest — Always First) → [§1.6](#16-tagged-fields-tag-the-performance-key)
```cql
// Single tag
#event_simpleName=ProcessRollup2

// Multiple tags (implicit AND)
#repo=windows #event_simpleName=ProcessRollup2

// Tag with wildcard (prefix only)
#event_simpleName=Process*
```

### Field Filters (Exact Match, Prefix Wildcard)
```cql
// Exact match
ImageFileName="powershell.exe"

// Prefix wildcard (suffix only)
ImageFileName="powershell*"

// Multiple field filters (implicit AND)
ImageFileName="powershell.exe"
| ComputerName="WKS01"
```

### Regex Field Filter (Pattern Match)
```cql
// Inline regex on a field — keep events where hostname matches pattern
target.hostname=/^api-[0-9]+\.example\.org$/i

// Using match() function — same test, usable inside test() and complex expressions
match(CommandLine, "(?i)encodedcommand")

// Regex with named capture (also extracts a field)
regex("(?<ip>\\d+\\.\\d+\\.\\d+\\.\\d+)", field=@rawstring)
```

### Negation — Exclude a Value, or Exclude Missing Too
| Pattern | Meaning | When field is missing |
|---------|---------|----------------------|
| `field!="admin"` | Field exists AND is not "admin" | Excluded |
| `not(field="admin")` | NOT (field equals "admin") | Included |
| `field=*` | Field exists (any value) | Excluded |
| `not(field=*)` | Field does not exist | Included |

### Negation with regular expressions — exclude a pattern

| Pattern | Meaning | When field is missing |
|---------|---------|----------------------|
| `field!/pattern/i` | Inline regex negation: field exists AND does NOT match | Excluded |
| `not(match(field, "pattern"))` | Field does NOT match regex via `match()` | Included |
| `not(regex("pattern", field=@rawstring))` | Raw string does NOT match regex | Included |
| `match(field, "pattern")` | Field matches the regex | Excluded |

```cql
# Keep events where hostname does NOT look like an API server
target.hostname!/^api-[0-9]+\.example\.org$/i

# Same test using match() negation
not(match(target.hostname, "^api-[0-9]+\\.example\\.org$"))

# Keep events where CommandLine is NOT base64-encoded PowerShell
not(match(CommandLine, "(?i)-enc\\s+\\w+"))

# Combine: process events that are NOT signed by Microsoft
#event_simpleName=ProcessRollup2
| not(match(Signature, "(?i)microsoft"))

# Keep only events missing the user field
not(user=*)
```

```cql
# Keep events where user exists but is not "admin"
user!="admin"

# Keep events where user is anything except "admin" — including events with no user field
not(user="admin")

# Keep only events that have a user field at all
user=*

# Keep only events missing the user field
not(user=*)
```


### `in()` — Set Membership → [§3.2.3](#323-in-set-membership-)
```cql
// Single field, multiple values (OR logic)
ImageFileName=in(["powershell.exe", "pwsh.exe", "powershell_ise.exe"])

// Multiple fields (each field matches any value)
in(field=[ImageFileName, CommandLine], values=["powershell*", "cmd.exe"])

// Case-insensitive
in(field=ImageFileName, values=["powershell.exe"], ignoreCase=true)
```

### `test()` — Expression Evaluation → [§3.2.4](#324-test-expression-evaluation-)
```cql
// Field-to-field comparison
test(bytes_out > bytes_in)

// Arithmetic
test(bytes_total > 100000)

// Complex boolean
test((action="failure" AND attempts>5) OR (user="admin" AND not(cidr(src_ip, "10.0.0.0/8"))))

// String functions
test(lower(ImageFileName)="powershell.exe")
test(match(CommandLine, "(?i)encodedcommand"))

// LIKE pattern (SQL-style)
test(ImageFileName LIKE "power%")
test(host LIKE "DC0_")  // _ = single char

// Field existence
test(field=User)        // field exists
test(not(field=User))   // field missing
```

### `cidr()` — IP Range Matching → [§3.2.5](#325-cidr-ip-range-matching-)
```cql
// Filter private IPs
cidr(src_ip, subnet=["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"])

// Negate: public IPs only
not(cidr(src_ip, subnet=["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16", "127.0.0.0/8", "169.254.0.0/16"]))
```

</details>

---

<details>
<summary><strong>## 2.5 Transformation: Field Assignment (`:=`), `format()`, `regex()`, `split()`, `concat()` 🔄</strong></summary>

### `:=` — Field Assignment (Core Transformation) → [§3.3.1](#331--field-assignment-)
```cql
// Simple assignment
fileName := lower(ImageFileName)

// Expression
bytes_total := bytes_in + bytes_out

// Conditional (if/then/else)
severity_level := if(severity=3, then="error", else="info")

// Function result
timestamp_formatted := formatTime("%Y-%m-%d %H:%M:%S", field=@timestamp)
```

### `format()` — String Formatting (printf-style)
```cql
// Basic formatting
event_summary := format("%s on %s: %s", field=[ImageFileName, ComputerName, CommandLine])

// With numbers
bytes_display := format("%,.2f MB", field=[bytes_total/1024/1024])

// Padding
padded := format("%05d", field=[count])
```

### `concat()` — String Concatenation
```cql
// Two fields
full_path := concat(Directory, "\\", FileName)

// Multiple fields with separator
cmdline := concat([ImageFileName, " ", CommandLine])

// Equivalent: field1 + " " + field2
```

### `split()` / `splitString()` — String Splitting
```cql
// Split by delimiter into array
tld_parts := splitString(field=DomainName, by=".")

// Get last element (TLD)
tld := getArrayElement(array=tld_parts, index=-1)
```

### `regex()` — Field Extraction with Named Groups
```cql
// Extract from @rawstring
regex("(?<user>\\w+)\\s+logon", field=@rawstring)

// Extract from specific field
regex("(?<domain>[^.]+)\\.(?<tld>[^.]+)$", field=DomainName)

// Multiple named groups
regex("(?<ip>\\d+\\.\\d+\\.\\d+\\.\\d+):(?<port>\\d+)", field=NetworkAddress)
```

### `replace()` — String Replacement
```cql
// Simple replace
clean_cmd := replace(field=CommandLine, with="", regex="(?i)-enc\\s+\\w+")

// Mask sensitive data
masked := replace(field=CommandLine, with="***REDACTED***", regex="(?i)password=\\S+")
```

### `lower()` / `upper()` — Case Conversion → [§3.3.5](#335-lower--upper-case-conversion-)
```cql
file_lower := lower(ImageFileName)
domain_upper := upper(DomainName)
```

</details>

---

---

<details>
<summary><strong>## 2.6 Aggregation: `groupBy()`, `count()`, `sum()`, `avg()`, `stats()`, `collect()`, `top()`, `bucket()`, `timeChart()` 📊</strong></summary>

### `groupBy()` — Core Aggregation → [§3.4.1](#341-groupby-core-aggregation-)
```cql
// Single field, count
#event_simpleName=ProcessRollup2
| groupBy([ComputerName], function=count())

// Multiple fields
| groupBy([ComputerName, ImageFileName], function=count())

// With limit (CRITICAL for performance) → [§7.4.1](#741-always-use-limit-in-groupby)
| groupBy([ComputerName], function=count(), limit=10000)

// Multiple aggregations
| groupBy(
    [ComputerName],
    function=[
      count(as=event_count),
      sum(field=bytes_total, as=total_bytes),
      avg(field=bytes_total, as=avg_bytes),
      collect(field=ImageFileName, as=processes)
    ]
)
```

### `count()` / `sum()` / `avg()` / `min()` / `max()` — Aggregation Functions
```cql
// Used inside groupBy() function parameter
groupBy([host], function=[count(), sum(bytes), avg(bytes), min(@timestamp), max(@timestamp)])
```

### `stats()` — Multiple Aggregations (Alternative to groupBy)
```cql
// stats() is similar to groupBy but with different syntax
stats(
  count(as=total),
  sum(bytes, as=total_bytes),
  avg(bytes, as=avg_bytes),
  by=[host, sourcetype]
)
```

### `collect()` — Collect Field Values
```cql
// Collect all values (use limit!)
groupBy([ComputerName], function=collect(ImageFileName, limit=1000))

// Collect multiple fields
groupBy([ComputerName], function=collect([ImageFileName, CommandLine, ProcessId], limit=1000))
```

### `top()` / `rare()` — Top/Bottom Values
```cql
// Top 10 processes by count
groupBy([ImageFileName], function=count())
| top(10, field=_count)

// Rare values
groupBy([User], function=count())
| rare(5, field=_count)
```

### `bucket()` — Time Bucketing

**Why:** Group events into fixed time windows so you can count or aggregate per bucket instead of per event — essential for time-series detection and dashboards.

**What:** `bucket(span=<time>, function=<agg>)` divides the timeline into fixed, non-overlapping windows and applies an aggregation to each window.

**How:** Specify the span (1h, 5m, 1d) and one or more aggregation functions. Each bucket becomes one output row.

**Skepticism:** Buckets are fixed — events exactly on a boundary go to one bucket only. Missed buckets (no events) produce no row, which can look like "zero count" but isn't explicitly zero. For detection rules, `bucket()` returns summary rows, not individual events — use `groupBy()` for rule logic.

```cql
// Time buckets with aggregation
#event_simpleName=ProcessRollup2
| bucket(span=1h, function=count())

// Multiple aggregations per bucket
| bucket(
  span=1h,
  function=[
    count(),
    collect(ImageFileName, limit=100)
  ]
)
```

### `timeChart()` — Time Series Visualization → [§3.4.7](#347-timechart-time-series-visualization-)

**Why:** Create time-series output optimized for dashboards — one row per time bucket with optional series breakdown (e.g., count by hour per process).

**What:** `timeChart(span=<time>, function=<agg>, series=<field>)` produces time-bucketed results with an optional series dimension for multi-line charts.

**How:** Specify span, aggregation function(s), and optionally a series field. Each bucket + series combination becomes one output row.

**Skepticism:** `timeChart()` is designed for dashboards, not detection rules — it returns summary rows. For rules, use `groupBy()` + count. High-cardinality series fields produce many rows. Like `bucket()`, missed time buckets produce no row.

```cql
// Time chart (optimized for dashboards)
#event_simpleName=ProcessRollup2
| timeChart(span=1h, function=count())

// By field
| timeChart(span=1h, function=count(), series=ImageFileName)

// Multiple series
| timeChart(span=1h, function=[count(), sum(bytes)], series=action)
```

</details>

---

<details>
<summary><strong>## 2.7 Post-Processing: `sort()`, `head()`, `tail()`, `table()`, `select()`, `rename()`, `drop()` 📈</strong></summary>

### `sort()` — Sort Results → [§3.7.5](#375-sort-)
```cql
// Descending (default for numbers)
sort(_count, order=desc)

// Ascending
sort(@timestamp, order=asc)

// Multiple fields
sort([ComputerName, _count], order=[asc, desc])
```

### `head()` / `tail()` — Limit Results → [§3.7.6](#376-head--tail-)
```cql
// First N rows
head(10)

// Last N rows
tail(10)
```

### `table()` — Tabular Output (Aggregation) → [§3.7.1](#371-table-)
```cql
// Table with specific fields (limits to 200 rows by default)
table([ComputerName, ImageFileName, _count], limit=1000)

// table() is an AGGREGATION — reduces rows
```

### `select()` — Pluck Fields (No Aggregation) → [§3.7.2](#372-select-)
```cql
// Select fields without reducing rows (keeps all events)
select([@timestamp, ComputerName, ImageFileName, CommandLine])

// Use select() when you want to keep event granularity
// Use table() when you want aggregated summary
```

### `rename()` — Rename Fields → [§3.7.3](#373-rename-)
```cql
// Single rename
rename(field=ImageFileName, as=ProcessName)

// Multiple renames
rename(field=[ImageFileName, ComputerName], as=[ProcessName, Host])
```

### `drop()` — Remove Fields → [§3.7.4](#374-drop-)
```cql
// Drop single field
drop(@rawstring)

// Drop multiple fields
drop([@id, @ingesttimestamp, _count])
```

</details>

---

### `sort()` — Sort Results
```cql
// Descending (default for numbers)
sort(_count, order=desc)

// Ascending
sort(@timestamp, order=asc)

// Multiple fields
sort([ComputerName, _count], order=[asc, desc])
```

### `head()` / `tail()` — Limit Results
```cql
// First N rows
head(10)

// Last N rows
tail(10)
```

### `table()` — Tabular Output (Aggregation)
```cql
// Table with specific fields (limits to 200 rows by default)
table([ComputerName, ImageFileName, _count], limit=1000)

// table() is an AGGREGATION — reduces rows
```

### `select()` — Pluck Fields (No Aggregation)
```cql
// Select fields without reducing rows (keeps all events)
select([@timestamp, ComputerName, ImageFileName, CommandLine])

// Use select() when you want to keep event granularity
// Use table() when you want aggregated summary
```

### `rename()` — Rename Fields
```cql
// Single rename
rename(field=ImageFileName, as=ProcessName)

// Multiple renames
rename(field=[ImageFileName, ComputerName], as=[ProcessName, Host])
```

### `drop()` — Remove Fields
```cql
// Drop single field
drop(@rawstring)

// Drop multiple fields
drop([@id, @ingesttimestamp, _count])
```

---

## 2.8 Optimal Statement Ordering

**Golden Rule**: Filter early (reduce cardinality), transform middle, aggregate late, post-process last.

```
┌─────────────────────────────────────────────────────────────────────┐
│                    OPTIMAL QUERY STRUCTURE                          │
├─────────────────────────────────────────────────────────────────────┤
│  1. TAG FILTERS (most selective, indexed)                          │
│     #event_simpleName=ProcessRollup2                               │
│     #repo=windows                                                  │
│                                                                     │
│  2. FIELD FILTERS (exact matches before wildcards)                 │
│     | ImageFileName="powershell.exe"                               │
│     | ComputerName="WKS01"                                         │
│                                                                     │
│  3. COMPLEX FILTERS (in, test, cidr, regex)                        │
│     | in(field=User, values=["admin", "administrator"])            │
│     | test(match(CommandLine, "(?i)encodedcommand"))               │
│     | not(cidr(src_ip, subnet=["10.0.0.0/8"]))                     │
│                                                                     │
│  4. TRANSFORMATIONS (field assignment, formatting)                 │
│     | fileName := lower(ImageFileName)                             │
│     | timestamp := formatTime("%Y-%m-%d", field=@timestamp)       │
│                                                                     │
│  5. AGGREGATIONS (groupBy, timeChart, bucket, stats)               │
│     | groupBy([ComputerName], function=count(), limit=10000)       │
│                                                                     │
│  6. POST-PROCESSING (sort, head, table, select, rename, drop)      │
│     | sort(_count, order=desc)                                     │
│     | head(10)                                                     │
│     | table([ComputerName, _count])                                │
└─────────────────────────────────────────────────────────────────────┘
```

### Why Order Matters → [§7.5](#75-statement-ordering-performance)

| Wrong Order | Problem | Correct Order |
|-------------|---------|---------------|
| `groupBy` → `filter` | Aggregates all data, then filters | Filter → `groupBy` |
| `sort` → `filter` | Sorts full dataset, then filters | Filter → `sort` |
| `field=*` → `#tag` | Full scan, then tag filter | `#tag` → `field=*` |
| `timeChart` → `filter` | Charts all time, then filters | Filter → `timeChart` |

</details>

---

<details>
<summary><strong>## 2.9 Common Syntax Patterns 📋</strong></summary>

### Pattern: Process Execution with Enrichment
```cql
#event_simpleName=ProcessRollup2
| ImageFileName=in(["powershell.exe", "pwsh.exe", "cmd.exe"])
| test(match(CommandLine, "(?i)(encodedcommand|bypass|hidden)"))
| fileName := lower(ImageFileName)
| ipLocation(OriginSourceIpAddress, as=geo)
| asn(OriginSourceIpAddress, as=asn_info)
| groupBy([ComputerName, fileName], function=[count(), collect([CommandLine, geo.country, asn_info.org])])
| sort(_count, order=desc)
```

### Pattern: Network Connection Analysis
```cql
#event_simpleName=NetworkConnectIP4
| not(cidr(RemoteAddressIP4, subnet=["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16", "127.0.0.0/8"]))
| RemotePort=in([443, 80, 8080, 8443, 22, 3389, 445, 135, 139])
| ipLocation(RemoteAddressIP4, as=geo)
| asn(RemoteAddressIP4, as=asn)
| groupBy([ComputerName, RemoteAddressIP4, RemotePort], function=[count(), collect([geo.country, asn.org, ProcessName])])
| sort(_count, order=desc)
```

### Pattern: Authentication Failure Analysis
```cql
#event_simpleName=UserLogonFailed
| groupBy([ComputerName, User, SourceIp], function=count())
| test(_count > 10)
| ipLocation(SourceIp, as=geo)
| groupBy([User], function=[sum(_count, as=total_failures), collect([ComputerName, SourceIp, geo.country])])
| sort(total_failures, order=desc)
```

</details>

---

### Chapter 2 Quick Skepticism — When NOT to Use Each Statement Type

| Statement Type | When to Avoid It | Better Alternative |
|---|---|---|
| `groupBy()` without `limit=` | High-cardinality grouping can explode memory | Always add `limit=`; filter first |
| `sort()` on unfiltered stream | Sorts every event before filtering | Filter before sort |
| `timeChart()` for detection rules | Returns summary rows, not individual events | Use `groupBy()` + `count()` in `events` |
| `test()` for simple field equality | Slower than direct field filter | Use `field=value` directly |
| `ipLocation()` on all events | Enrichment is expensive; runs on every event | Filter first, enrich only matches |
| `join()` on high-cardinality fields | Silent 200k row truncation | Use `defineTable()` + `match()` |
| `head(10)` before `sort()` | Returns arbitrary 10 rows, not top 10 | Sort first, then head |

## 2.10 What's Next

- **Chapter 3**: Complete function reference classified by role → [Chapter 3](#chapter-3--cql-functions-reference-classified-by-role)
- **Chapter 4**: Threat hunting patterns mapped to MITRE ATT&CK → [Chapter 4](#chapter-4--threat-hunting-patterns--mitre-attck-mapping)
- **Chapter 5**: Joins, lookups, and multi-event correlation → [Chapter 5](#chapter-5--joins-lookups--multi-event-correlation)
- **Chapter 6**: Dashboards and visualization → [Chapter 6](#chapter-6--dashboards-widgets--visualization)
- **Chapter 7**: Performance optimization and reference tables → [Chapter 7](#chapter-7--performance-optimization--reference)

---

⬆️ [Back to Top](#-quick-navigation)

---

# Chapter 3 — CQL Functions Reference (Classified by Role)

**Part:** III — Functions & Data Reference  
**Type:** Reference

**Why this exists:** CQL has 60+ functions, and using the wrong role wastes time and produces incorrect results. A filtering function used as an aggregation returns no rows. An enrichment function called before filtering enriches every event needlessly. Classification tells you when each function is safe to use and where it belongs in the pipeline.

**What it is:** Every CQL function tagged with its primary role (filtering, transformation, aggregation, parsing, enrichment, visualization), with syntax, examples, and performance notes.

**How to use it:** Match the function badge to your pipeline position. Filtering functions go first (tag/field filters). Transformation functions modify fields after filtering. Aggregation functions summarize after transformations. Enrichment functions add context only on filtered results. Visualization functions shape the final output.

**What can go wrong:** A function's behavior depends on position, arguments and options. `regex()` is parsing when extracting named groups but filtering when used as a boolean test. `groupBy()` without `limit=` on high-cardinality fields can silently truncate. Enrichment functions like `ipLocation()` run on every event unless you filter first.

---

## 3.1 Function Classification Badges

Throughout this reference, functions are tagged with their primary role:

| Badge | Role | Description |
|-------|------|-------------|
| 🔍 | **Filtering** | Reduce event stream early (tag filters, field filters, `in`, `test`, `cidr`) |
| 🔄 | **Transformation** | Create/modify fields (`:=`, `format`, `concat`, `split`, `lower`, `replace`, `eval`) |
| 📊 | **Aggregation** | Summarize events (`groupBy`, `count`, `sum`, `stats`, `collect`, `top`, `bucket`, `timeChart`) |
| 📝 | **Parsing** | Extract structure (`parseJson`, `kvParse`, `splitString`, `regex` with named groups) |
| 🌐 | **Enrichment** | Add external context (`ipLocation`, `asn`, `cidr`, `rdns`, `geoHash`, `match`, `join`, `readFile`) |
| 📈 | **Visualization** | Shape output (`table`, `select`, `rename`, `drop`, `sort`, `head`, `tail`, `formatTime`) |

**Functions can have multiple roles** depending on usage. E.g., `regex()` is 📝 Parsing when extracting fields, 🔍 Filtering when used in `test()`.

---

## 3.2 Filtering Functions 🔍

### 3.2.1 Tag Filters (`#tag=value`) 🔍
```cql
#event_simpleName=ProcessRollup2
#repo=windows
#type=ProcessRollup2
```
- **Indexed**: Uses bloom filters + segment indexes
- **Fastest filter type**: Always use first
- **Prefix wildcard only**: `#event_simpleName=Process*`

**Official ref**: [Tagged Fields](https://library.humio.com/data-management/tagged-fields.html)

### 3.2.2 Field Filters (`field=value`) 🔍
```cql
ImageFileName="powershell.exe"
ComputerName="WKS01"
User="admin"
```
- **Exact match** or **prefix wildcard** (`field="prefix*"`)
- **Implicit AND** between multiple filters
- **After tag filters** in pipeline

### 3.2.3 `in()` — Set Membership 🔍
```cql
// Syntax: in(field=<field>, values=[<array>], ignoreCase=<bool>)

// Single field
ImageFileName=in(["powershell.exe", "pwsh.exe", "cmd.exe"])

// Multiple fields (OR across fields)
in(field=[ImageFileName, CommandLine], values=["powershell*", "cmd.exe"])

// Case insensitive
in(field=User, values=["ADMIN", "Administrator"], ignoreCase=true)
```
- **Use for**: Multiple discrete values (OR logic)
- **Performance**: Better than multiple `field=value` OR'd in `test()`

**Official ref**: [in() Function](https://library.humio.com/data-analysis/functions-in.html)

### 3.2.4 `test()` — Expression Evaluation 🔍
```cql
// Syntax: test(<boolean expression>)

// Field comparison
test(bytes_out > bytes_in)

// Arithmetic
test(bytes_total > 100000)

// Complex boolean
test((action="failure" AND attempts>5) OR (user="admin"))

// String functions
test(lower(ImageFileName)="powershell.exe")
test(match(CommandLine, "(?i)encodedcommand"))

// LIKE patterns
test(ImageFileName LIKE "power%")
test(host LIKE "DC0_")

// Field existence
test(field=User)        // field exists
test(not(field=User))   // field missing
```
- **Full expression language**: arithmetic, comparison, boolean, functions
- **Use when**: `in()`, `cidr()`, simple filters aren't sufficient
- **Performance**: Evaluates per event — filter with tag/field first

**Official ref**: [test() Function](https://library.humio.com/data-analysis/functions-test.html)

### 3.2.5 `cidr()` — IP Range Matching 🔍
```cql
// Syntax: cidr(field=<ip_field>, subnet=<array>)

// Private IPs
cidr(src_ip, subnet=["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"])

// Cloud provider ranges (example)
cidr(dst_ip, subnet=["52.0.0.0/8", "54.0.0.0/8"])

// Negate for public IPs
not(cidr(src_ip, subnet=["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16", "127.0.0.0/8", "169.254.0.0/16"]))
```
- **Optimized**: Uses IP trie for fast matching
- **Use for**: Network segmentation, threat intel matching

**Official ref**: [cidr() Function](https://library.humio.com/data-analysis/functions-cidr.html)

### 3.2.6 `match()` / `regex()` — Pattern Matching 🔍
```cql
// match() in test() — boolean filter
test(match(CommandLine, "(?i)encodedcommand"))
test(match(DomainName, ".*\\.tk$"))

// regex() as extraction (parsing role)
regex("(?<domain>[^.]+)\\.(?<tld>[^.]+)$", field=DomainName)

// Field filter with regex (prefix only)
CommandLine=/encodedcommand/i
```
- **`match()`**: Returns boolean — use in `test()` for filtering
- **`regex()`**: Extracts named groups — creates fields
- **Field filter regex**: `field=/pattern/` — prefix optimization possible

**Official ref**: [match() Function](https://library.humio.com/data-analysis/functions-match.html), [regex() Function](https://library.humio.com/data-analysis/functions-regex.html)

---

## 3.3 Transformation Functions 🔄

### 3.3.1 `:=` — Field Assignment 🔄
```cql
// Simple
newField := "static value"

// From existing field
fileName := lower(ImageFileName)

// Expression
bytes_total := bytes_in + bytes_out
ratio := bytes_out / bytes_in

// Conditional
is_suspicious := if(match(CommandLine, "(?i)encoded"), then=true, else=false)

// Function call
geo := ipLocation(src_ip)
```
- **Core transformation**: Creates or overwrites fields
- **Right side**: Any expression (literals, fields, math, function calls)
- **Chaining**: `a := b + 1 | c := a * 2`

### 3.3.2 `format()` — String Formatting 🔄
```cql
// printf-style formatting
summary := format("%s on %s: %s", field=[ImageFileName, ComputerName, CommandLine])

// Numbers with formatting
size_mb := format("%,.2f MB", field=[bytes_total/1024/1024])

// Zero padding
padded_id := format("%06d", field=[event_id])

// Date formatting (use formatTime for @timestamp)
date_str := format("%s", field=[formatTime("%Y-%m-%d", field=@timestamp)])
```
- **Format specifiers**: `%s` (string), `%d` (int), `%f` (float), `%,` (comma grouping)
- **Field array**: `field=[field1, field2, ...]` maps to `%s`, `%d` in order

**Official ref**: [format() Function](https://library.humio.com/data-analysis/functions-format.html)

### 3.3.3 `concat()` — String Concatenation 🔄
```cql
// Two fields
full_cmd := concat(ImageFileName, " ", CommandLine)

// Multiple fields with separator
cmdline := concat([ImageFileName, " ", CommandLine])

// Equivalent operator
full_cmd := ImageFileName + " " + CommandLine
```
- **Use `concat()` for arrays**, `+` operator for simple cases

**Official ref**: [concat() Function](https://library.humio.com/data-analysis/functions-concat.html)

### 3.3.4 `split()` / `splitString()` — String Splitting 🔄
```cql
// Split into array
parts := splitString(field=DomainName, by=".")

// Access array elements
tld := getArrayElement(array=parts, index=-1)  // last element
subdomain := getArrayElement(array=parts, index=0)  // first element

// Array length
num_parts := array:length(parts)
```
- **Returns array**: Use `getArrayElement()`, `array:length()`, `array:filter()`

**Official ref**: [splitString() Function](https://library.humio.com/data-analysis/functions-split.html)

### 3.3.5 `lower()` / `upper()` — Case Conversion 🔄
```cql
file_lower := lower(ImageFileName)
domain_upper := upper(DomainName)
user_normalized := lower(User)
```
- **Use for**: Case-insensitive comparisons, normalization

**Official ref**: [lower() Function](https://library.humio.com/data-analysis/functions-lower.html)

### 3.3.6 `replace()` — String Replacement 🔄
```cql
// Regex replace (mask sensitive data)
clean_cmd := replace(field=CommandLine, with="***", regex="(?i)password=\\S+")

// Remove prefix
clean_path := replace(field=FilePath, with="", regex="^C:\\\\Users\\\\[^\\\\]+\\\\")

// Simple string replace (no regex)
normalized := replace(field=host, with="-", string=".")
```
- **`regex` parameter**: PCRE2 regex
- **`string` parameter**: Literal string replacement

**Official ref**: [replace() Function](https://library.humio.com/data-analysis/functions-replace.html)

### 3.3.7 `eval()` — Expression Evaluation 🔄
```cql
// Complex expressions in one call
eval(
  total_bytes := bytes_in + bytes_out,
  ratio := bytes_out / bytes_in,
  is_anomaly := if(ratio > 10, then=true, else=false)
)
```
- **Multiple assignments** in one function
- **Use for**: Complex multi-step transformations

**Official ref**: [eval() Function](https://library.humio.com/data-analysis/functions-eval.html)

---

## 3.4 Aggregation Functions 📊

### 3.4.1 `groupBy()` — Core Aggregation 📊
```cql
// Syntax: groupBy(field=[<fields>], function=<aggregation>, limit=<int>)

// Single field, count
groupBy([ComputerName], function=count())

// Multiple fields
groupBy([ComputerName, ImageFileName], function=count())

// Multiple aggregations
groupBy(
  [ComputerName],
  function=[
    count(as=event_count),
    sum(field=bytes_total, as=total_bytes),
    avg(field=bytes_total, as=avg_bytes),
    min(field=@timestamp, as=first_seen),
    max(field=@timestamp, as=last_seen),
    collect(field=ImageFileName, as=processes, limit=100)
  ],
  limit=10000
)
```
- **`limit` is REQUIRED for production**: Prevents memory exhaustion
- **Default limit**: 200,000 (configurable)
- **`limit=max`**: Only for small, known cardinality

**Official ref**: [groupBy() Function](https://library.humio.com/data-analysis/functions-groupby.html)

### 3.4.2 `count()` / `sum()` / `avg()` / `min()` / `max()` 📊
```cql
// Used inside groupBy(), bucket(), timeChart(), stats()
function=[
  count(as=total_events),
  sum(field=bytes, as=total_bytes),
  avg(field=bytes, as=avg_bytes),
  min(field=@timestamp, as=earliest),
  max(field=@timestamp, as=latest)
]
```
- **`count()`**: Counts events (no field needed)
- **`sum/avg/min/max`**: Require `field=` parameter

**Official ref**: [count()](https://library.humio.com/data-analysis/functions-count.html), [sum()](https://library.humio.com/data-analysis/functions-sum.html), [avg()](https://library.humio.com/data-analysis/functions-avg.html)

### 3.4.3 `stats()` — Multiple Aggregations 📊
```cql
// Alternative to groupBy with by= clause
stats(
  count(as=total),
  sum(bytes, as=total_bytes),
  avg(bytes, as=avg_bytes),
  by=[host, sourcetype]
)
```
- **Similar to `groupBy`** but different syntax
- **Use when**: You prefer SQL-style `by=` syntax

**Official ref**: [stats() Function](https://library.humio.com/data-analysis/functions-stats.html)

### 3.4.4 `collect()` — Collect Field Values 📊
```cql
// Collect single field
groupBy([ComputerName], function=collect(ImageFileName, limit=1000))

// Collect multiple fields
groupBy([ComputerName], function=collect([ImageFileName, CommandLine, ProcessId], limit=1000))

// With alias
groupBy([ComputerName], function=collect(ImageFileName, as=processes, limit=1000))
```
- **Returns array**: Use `array:length()`, `getArrayElement()` to inspect
- **`limit` is critical**: Prevents massive arrays

**Official ref**: [collect() Function](https://library.humio.com/data-analysis/functions-collect.html)

### 3.4.5 `top()` / `rare()` — Top/Bottom Values 📊
```cql
// Top N by count (post-aggregation)
groupBy([ImageFileName], function=count())
| top(10, field=_count)

// Rare values
groupBy([User], function=count())
| rare(5, field=_count)
```
- **Post-aggregation functions**: Run after `groupBy()`
- **`field=`**: The field to sort by

**Official ref**: [top() Function](https://library.humio.com/data-analysis/functions-top.html)

### 3.4.6 `bucket()` — Time Bucketing 📊
```cql
// Time buckets with aggregation
#event_simpleName=ProcessRollup2
| bucket(span=1h, function=count())

// Multiple aggregations per bucket
bucket(
  span=1h,
  function=[
    count(),
    sum(bytes),
    collect(ImageFileName, limit=100)
  ]
)

// Bucket by field + time
bucket(span=1h, function=count(), by=[host])
```
- **`span`**: Duration (1m, 5m, 1h, 1d, etc.)
- **Optimized for time-series**: Better than `groupBy(@timestamp/3600000)`

**Official ref**: [bucket() Function](https://library.humio.com/data-analysis/functions-bucket.html)

### 3.4.7 `timeChart()` — Time Series Visualization 📊
```cql
// Basic time chart
#event_simpleName=ProcessRollup2
| timeChart(span=1h, function=count())

// By series (creates multiple lines)
| timeChart(span=1h, function=count(), series=ImageFileName)

// Multiple functions
| timeChart(span=1h, function=[count(), sum(bytes)], series=action)

// With limit on series
| timeChart(span=1h, function=count(), series=ImageFileName, limit=20)
```
- **Dashboard-optimized**: Returns data formatted for time chart widgets
- **`series`**: Field to split lines by
- **`limit`**: Max series to return

**Official ref**: [timeChart() Function](https://library.humio.com/data-analysis/functions-timechart.html)

---

## 3.5 Parsing Functions 📝

### 3.5.1 `parseJson()` 📝
```cql
// Parse JSON from @rawstring or field
parseJson(field=@rawstring)

// Parse specific field
parseJson(field=Message)

// Keep original field
parseJson(field=Message, prefix="json_")
```
- **Creates fields** from JSON keys
- **Nested objects**: Flattened with `.` notation

**Official ref**: [parseJson() Function](https://library.humio.com/data-analysis/functions-parsejson.html)

### 3.5.2 `kvParse()` 📝
```cql
// Parse key=value pairs
kvParse(field=@rawstring)

// Custom delimiters
kvParse(field=@rawstring, pairDelimiter="&", keyValueDelimiter="=")

// Prefix fields
kvParse(field=@rawstring, prefix="kv_")
```
- **Handles**: `key=value`, `key="value"`, `key='value'`
- **Common for**: Syslog, application logs, query strings

**Official ref**: [kvParse() Function](https://library.humio.com/data-analysis/functions-kvparse.html)

### 3.5.3 `splitString()` 📝
```cql
// Split into array (see Transformation section)
parts := splitString(field=DomainName, by=".")
```
- **Returns array**: Use array functions to process

**Official ref**: [splitString() Function](https://library.humio.com/data-analysis/functions-split.html)

### 3.5.4 `regex()` with Named Groups 📝
```cql
// Extract multiple fields at once
regex("(?<user>\\w+)\\s+logon\\s+(?<type>\\w+)", field=@rawstring)

// Complex extraction
regex("(?<ip>\\d+\\.\\d+\\.\\d+\\.\\d+):(?<port>\\d+)", field=NetworkAddress)

// From specific field
regex("(?<domain>[^.]+)\\.(?<tld>[^.]+)$", field=DomainName)
```
- **PCRE2 regex**: Full Perl-compatible regex
- **Named groups**: `(?<name>pattern)` create fields
- **Use in parser** for index-time extraction, **or in query** for search-time

**Official ref**: [regex() Function](https://library.humio.com/data-analysis/functions-regex.html)

---

## 3.6 Enrichment Functions 🌐

### 3.6.1 `ipLocation()` 🌐
```cql
// Enrich with geolocation
ipLocation(src_ip, as=geo)

// Fields created: geo.country, geo.city, geo.lat, geo.lon, geo.region
```
- **Built-in MaxMind GeoIP2 database**
- **Fields**: `country`, `city`, `lat`, `lon`, `region`, `postalCode`

**Official ref**: [ipLocation() Function](https://library.humio.com/data-analysis/functions-iplocation.html)

### 3.6.2 `asn()` 🌐
```cql
// Enrich with ASN info
asn(src_ip, as=asn_info)

// Fields: asn_info.asn (number), asn_info.org (organization name)
```
- **Built-in ASN database**
- **Use for**: Identifying hosting providers, VPNs, corporate networks

**Official ref**: [asn() Function](https://library.humio.com/data-analysis/functions-asn.html)

### 3.6.3 `cidr()` (Enrichment) 🌐
```cql
// Add network context
cidr(src_ip, subnet=["10.0.0.0/8"], as=network)
// Creates: network=true/false
```
- **Can be used for enrichment** with `as=` parameter

**Official ref**: [cidr() Function](https://library.humio.com/data-analysis/functions-cidr.html)

### 3.6.4 `rdns()` 🌐
```cql
// Reverse DNS lookup
rdns(src_ip, as=rdns_result)
// Creates: rdns_result (hostname)
```
- **Network call**: May add latency
- **Use sparingly** in high-volume queries

**Official ref**: [rdns() Function](https://library.humio.com/data-analysis/functions-rdns.html)

### 3.6.5 `geoHash()` 🌐
```cql
// Geohash for spatial clustering
geoHash(lat=geo.lat, lon=geo.lon, precision=5, as=geohash)
// Creates: geohash (string like "dr5reg")
```
- **Precision 1-12**: Higher = more precise
- **Use for**: Geographic clustering, mapping

**Official ref**: [geoHash() Function](https://library.humio.com/data-analysis/functions-geohash.html)

### 3.6.6 `match()` — Lookup Table Enrichment 🌐
```cql
// Enrich from CSV lookup file
match(file="indicators.csv", column="ioc", field=FileHash, include=["threat_name", "severity"])

// Strict=false: keep events without match
match(file="indicators.csv", column="ioc", field=FileHash, include=["threat_name"], strict=false)

// Multiple columns
match(file="assets.csv", column="ip", field=src_ip, include=["owner", "department", "criticality"])
```
- **CSV file must be uploaded** to LogScale (Files UI or API)
- **`column`**: Lookup column in CSV
- **`field`**: Event field to match
- **`include`**: CSV columns to add
- **`strict=false`**: Left join (keep unmatched)

**Official ref**: [match() Function](https://library.humio.com/data-analysis/functions-match.html)

### 3.6.7 `join()` — Subquery Correlation 🌐
```cql
// Inner join (default)
join(
  subquery={
    #event_simpleName=ProcessRollup2
    | groupBy([ProcessId], function=tail(1))
  },
  field=ProcessId,
  include=[ImageFileName, CommandLine, User]
)

// Left join
join(
  subquery={...},
  field=ProcessId,
  include=[...],
  mode=left
)
```
- **⚠️ 200,000 ROW HARD LIMIT** on subquery results — silently truncates!
- **Runs sequentially**: Main query waits for subquery
- **Not for high-cardinality joins** — use `defineTable()` + `match()` instead

**Official ref**: [join() Function](https://library.humio.com/data-analysis/functions-join.html)

### 3.6.8 `selfJoin()` — High-Cardinality Self-Join 🌐
```cql
// Find parent-child process relationships
selfJoin(
  field=ProcessId,
  where=[
    { #event_simpleName=ProcessRollup2 | ParentProcessId=* },
    { #event_simpleName=ProcessRollup2 | ImageFileName="powershell.exe" }
  ],
  include=[ImageFileName, CommandLine, User, ParentProcessId]
)

// With selfJoinFilter for pre-filtering
selfJoinFilter(
  field=ProcessId,
  where=[
    { #event_simpleName=ProcessRollup2 },
    { #event_simpleName=ProcessRollup2 | ImageFileName="powershell.exe" }
  ],
  include=[ImageFileName, CommandLine, User]
)
```
- **Optimized for high cardinality**: Uses filter-first approach
- **No 200k limit** (within memory limits)
- **`where` array**: Each element is a filter pipeline

**Official ref**: [selfJoin() Function](https://library.humio.com/data-analysis/functions-selfjoin.html), [selfJoinFilter()](https://library.humio.com/data-analysis/functions-selfjoinfilter.html)

### 3.6.9 `readFile()` — Lookup File Access 🌐
```cql
// Read CSV file directly
readFile("assets.csv")

// With field selection
readFile("assets.csv", include=["ip", "owner", "department"])

// Combine with match()
readFile("assets.csv")
| match(field=src_ip, column="ip", include=["owner", "department"])
```
- **Reads uploaded CSV/JSON files**
- **Use with `match()`** for enrichment
- **Alternative to `defineTable()`** for static data

**Official ref**: [readFile() Function](https://library.humio.com/data-analysis/functions-readfile.html)

---

## 3.7 Visualization & Output Functions 📈

### 3.7.1 `table()` 📈
```cql
// Tabular output (aggregation — reduces rows)
table([ComputerName, ImageFileName, _count], limit=1000)

// With formatting
groupBy([ComputerName], function=count())
| table([ComputerName, _count], limit=100)
```
- **Aggregation function**: Reduces to one row per group
- **`limit`**: Max rows (default 200)
- **Dashboard widget**: Table widget

**Official ref**: [table() Function](https://library.humio.com/data-analysis/functions-table.html)

### 3.7.2 `select()` 📈
```cql
// Pluck fields (no aggregation — keeps all events)
select([@timestamp, ComputerName, ImageFileName, CommandLine])

// Rename while selecting
select([@timestamp, ComputerName as Host, ImageFileName as Process])
```
- **Non-aggregating**: Keeps event granularity
- **Use for**: Event lists, passing to other functions

**Official ref**: [select() Function](https://library.humio.com/data-analysis/functions-select.html)

### 3.7.3 `rename()` 📈
```cql
// Single
rename(field=ImageFileName, as=ProcessName)

// Multiple
rename(field=[ImageFileName, ComputerName], as=[ProcessName, Host])
```
- **In-place rename**: Modifies field names

**Official ref**: [rename() Function](https://library.humio.com/data-analysis/functions-rename.html)

### 3.7.4 `drop()` 📈
```cql
// Single
drop(@rawstring)

// Multiple
drop([@id, @ingesttimestamp, _count])
```
- **Remove fields** from output

**Official ref**: [drop() Function](https://library.humio.com/data-analysis/functions-drop.html)

### 3.7.5 `sort()` 📈
```cql
// Descending
sort(_count, order=desc)

// Ascending
sort(@timestamp, order=asc)

// Multiple fields
sort([ComputerName, _count], order=[asc, desc])
```

**Official ref**: [sort() Function](https://library.humio.com/data-analysis/functions-sort.html)

### 3.7.6 `head()` / `tail()` 📈
```cql
// First N
head(10)

// Last N
tail(10)
```

**Official ref**: [head() Function](https://library.humio.com/data-analysis/functions-head.html)

### 3.7.7 `formatTime()` 📈
```cql
// Format @timestamp for display
formatted := formatTime("%Y-%m-%d %H:%M:%S", field=@timestamp, timezone="UTC", locale="en_US")

// Just date
date_only := formatTime("%Y-%m-%d", field=@timestamp)

// Timezone conversion
local_time := formatTime("%H:%M:%S", field=@timestamp, timezone="America/New_York")
```
- **Timezone**: IANA timezone names (UTC, America/New_York, Europe/London)
- **Locale**: Affects month/day names

**Official ref**: [formatTime() Function](https://library.humio.com/data-analysis/functions-formattime.html)

### 3.7.8 `case { … }` 📈 — Conditional branching
```cql
// Multi-way branch: first matching condition wins
case({
  bytes > 1000000, "HIGH",
  bytes > 100000, "MEDIUM",
  1=1, "LOW"
}, as=severity)
```
**Why**: Cleaner than nested `if()` when you have 3+ conditions. The final `1=1` acts as a default.
**Skepticism**: If no condition matches and there's no default, the result is `null`. Always include a catch-all.

---

### 3.7.9 `coalesce` 🔄 — First non-null value
```cql
// Pick the first available username field
coalesce(User, user_id, src_user, "unknown")
```
**Why**: Chains multiple fields together, returning the first one that isn't null.
**Skepticism**: `coalesce()` skips `null` but NOT empty strings. If `User=""` and `user_id="admin"`, `coalesce(User, user_id)` returns `""`, not `"admin"`. Use `if(field="" OR isnull(field), alt, field)` for empty-or-null handling.

---

### 3.7.10 `transpose` 📊 — Swap rows and columns
```cql
// Convert rows to columns for dashboard display
groupBy([User], function=count(), limit=10000)
| transpose()
```
**Why**: Useful when you want rows as columns for certain dashboard widgets.
**Skepticism**: Creates one column per unique row value. High-cardinality groupBy results produce many columns.

---

### 3.7.11 `selectFromMax` / `selectLast` 📊 — Pick value from max/min row
```cql
// Get the ComputerName from the event with the highest byte count
selectFromMax(bytes, ComputerName)
// Get the last event's CommandLine
selectLast(@timestamp, CommandLine)
```
**Why**: Combines aggregation with field selection in one step — avoids separate groupBy + join.
**Skepticism**: `selectFromMax`/`selectLast` are aggregation functions — use inside `groupBy()` or `stats()`, not as standalone filters.

---

### 3.7.12 `window()` 📊 — Time-windowed aggregation
```cql
// Count events per 5-minute window
window(span=5m, function=count())
```
**Why**: Alternative to `bucket()` and `timeChart()` for time-binned aggregation.
**Skepticism**: `window()` is an aggregation function — use inside `groupBy()` or `stats()`. Not a standalone filter.

---

### 3.7.13 `percentile` 📊 — Statistical percentile
```cql
// 95th percentile of byte counts per host
groupBy([host], function=percentile(bytes, 95), limit=10000)
```
**Why**: Robust against outliers compared to `avg()`. Good for baseline/anomaly detection.
**Skepticism**: Requires sufficient data points (10+) for meaningful results. Computationally more expensive than `avg()`.

---

### 3.7.14 `stdDev` 📊 — Standard deviation
```cql
// StdDev of bytes per host
groupBy([host], function=stdDev(bytes), limit=10000)
```
**Why**: Measures variability — high stdDev with high avg suggests bursty traffic.
**Skepticism**: Like `percentile`, needs sufficient samples. Excludes nulls/zeros depending on context.

---

### 3.7.15 `range()` 📊 — Min-to-max spread
```cql
// Range of bytes per host
groupBy([host], function=range(bytes), limit=10000)
```
**Why**: Quick measure of spread — `max(bytes) - min(bytes)` in one function.
**Skepticism**: Single extreme outlier dominates the range. Use with `stdDev` for fuller picture.

---

### 3.7.16 `wildcard()` 🔍 — Glob pattern matching
```cql
// Match hostnames starting with "web-"
wildcard(host, "web-*")
```
**Why**: Simpler than `test(match(field, "regex"))` for simple glob patterns.
**Skepticism**: Only supports `*` and `?` glob syntax — not full regex. Use `test(match())` for complex patterns.

---

### 3.7.17 `worldMap` 🌐 — Geospatial visualization
```cql
ipLocation(src_ip, as=geo)
| worldMap(field=geo.country_code, value=count())
```
**Why**: Aggregate events by country for world map dashboards.
**Skepticism**: Requires `ipLocation()` enrichment first. Country-level granularity only — no city-level precision.

---

### 3.7.18 `sankey` 📈 — Flow visualization
```cql
// Process parent → child flow
#event_simpleName=ProcessRollup2
| groupBy([ParentImageFileName, ImageFileName], function=count())
| sankey(from=ParentImageFileName, to=ImageFileName, value=count())
```
**Why**: Visualizes flow between two entities — process trees, user→host transitions, IP→domain chains.
**Skepticism**: Sankey diagrams become unreadable with >20-30 unique nodes. Filter to top-N before visualizing.

---

## 3.8 Quick Function Lookup Table

| Need | Function | Role |
|------|----------|------|
| Tag filter | `#tag=value` | 🔍 |
| Field filter | `field=value` | 🔍 |
| Multiple values (OR) | `in(field, values=[...])` | 🔍 |
| Complex boolean | `test(expression)` | 🔍 |
| IP range | `cidr(ip, subnet=[...])` | 🔍 |
| Regex filter | `test(match(field, "regex"))` | 🔍 |
| Field assignment | `new := expression` | 🔄 |
| Format string | `format("%s", field=[...])` | 🔄 |
| Concat strings | `concat(a, " ", b)` | 🔄 |
| Split string | `splitString(field, by=".")` | 🔄 |
| Lowercase | `lower(field)` | 🔄 |
| Replace (regex) | `replace(field, with="", regex="")` | 🔄 |
| Group & count | `groupBy([field], function=count())` | 📊 |
| Multiple aggs | `groupBy([f], function=[count(), sum(x)])` | 📊 |
| Collect values | `collect(field, limit=1000)` | 📊 |
| Time buckets | `bucket(span=1h, function=count())` | 📊 |
| Time chart | `timeChart(span=1h, function=count())` | 📊 |
| Parse JSON | `parseJson(field=@rawstring)` | 📝 |
| Parse KV | `kvParse(field=@rawstring)` | 📝 |
| Regex extract | `regex("(?<f>...)", field=@rawstring)` | 📝 |
| GeoIP | `ipLocation(ip, as=geo)` | 🌐 |
| ASN | `asn(ip, as=asn)` | 🌐 |
| RDNS | `rdns(ip, as=rdns)` | 🌐 |
| Lookup CSV | `match(file="x.csv", column="c", field=f)` | 🌐 |
| Join subquery | `join(subquery={...}, field=f)` | 🌐 |
| Self-join | `selfJoin(field=f, where=[...])` | 🌐 |
| Read file | `readFile("x.csv")` | 🌐 |
| Table output | `table([fields], limit=200)` | 📈 |
| Select fields | `select([fields])` | 📈 |
| Rename | `rename(field=old, as=new)` | 📈 |
| Drop fields | `drop([fields])` | 📈 |
| Sort | `sort(field, order=desc)` | 📈 |
| Limit | `head(N)` / `tail(N)` | 📈 |
| Format time | `formatTime("%Y-%m-%d", field=@timestamp)` | 📈 |
| Conditional branch | `case({cond1, val1, cond2, val2, 1=1, default}, as=out)` | 📈 |
| First non-null | `coalesce(f1, f2, f3, default)` | 🔄 |
| Swap rows/cols | `transpose()` | 📊 |
| Value from max row | `selectFromMax(bytes, field)` | 📊 |
| Value from last row | `selectLast(@timestamp, field)` | 📊 |
| Time window agg | `window(span=5m, function=count())` | 📊 |
| Percentile | `percentile(bytes, 95)` | 📊 |
| StdDev | `stdDev(bytes)` | 📊 |
| Range | `range(bytes)` | 📊 |
| Glob match | `wildcard(field, "web-*")` | 🔍 |
| Geo map | `worldMap(field=country, value=count())` | 🌐 |
| Flow diagram | `sankey(from=a, to=b, value=count())` | 📈 |

---

### Chapter 3 Quick Skepticism — When NOT to Use Each Function Role

| Role | When to Avoid | Better Alternative |
|------|-------------|-------------------|
| Filtering (`test()`) | Simple field equality `field=value` | Direct field filter is faster |
| Transformation (`eval()`) | Complex logic that could be done in `groupBy()` | Use `groupBy()` for aggregation |
| Aggregation (`groupBy()`) | Without `limit=` on high-cardinality fields | Always add `limit=`; filter first |
| Parsing (`parseJson()`, `kvParse()`) | On every event before filtering | Filter first, parse only matches |
| Enrichment (`ipLocation()`, `rdns()`) | On unfiltered stream | Enrichment runs on every event — filter first |
| Visualization (`timeChart()`) | In detection rules (returns summary rows) | Use `groupBy()` + `count()` for rules |

## 3.9 What's Next

- **Chapter 4**: Threat hunting patterns mapped to MITRE ATT&CK
- **Chapter 5**: Joins, lookups, and multi-event correlation deep dive
- **Chapter 6**: Dashboards and visualization
- **Chapter 7**: Performance optimization and reference tables

---

⬆️ [Back to Top](#quick-navigation)

---

# Chapter 4 — Threat Hunting Patterns & MITRE ATT&CK Mapping

**Part:** IV — Detection & Hunting Patterns  
**Type:** Procedure

---

## 4.1 Why Threat Hunting in LogScale?

LogScale's **tagged field indexing**, **streaming architecture**, and **built-in enrichment** (GeoIP, ASN, RDNS) make it uniquely suited for threat hunting at scale. Unlike SIEMs that require pre-aggregation, LogScale lets you hunt over raw events with sub-second tag filtering.

**Hunting philosophy**: Start with tagged fields → narrow with field filters → enrich → correlate → visualize.

---

## 4.2 The Golden Rule: Tag Filters First

```cql
// ALWAYS start with tag filters
#event_simpleName=ProcessRollup2
#repo=windows

// THEN field filters
| ImageFileName=in(["powershell.exe", "pwsh.exe", "cmd.exe"])

// THEN complex filters
| test(match(CommandLine, "(?i)(encodedcommand|bypass|hidden)"))

// THEN enrich
| ipLocation(OriginSourceIpAddress, as=geo)
| asn(OriginSourceIpAddress, as=asn)

// THEN aggregate
| groupBy([ComputerName, ImageFileName], function=count(), limit=10000)
```

---

## 4.3 Process Execution Hunting

### 4.3.1 Suspicious Process Chains (T1059, T1059.001, T1059.003)
```cql
// Parent-child chain: Office → PowerShell → Suspicious
#event_simpleName=ProcessRollup2
| ImageFileName=in(["WINWORD.EXE", "EXCEL.EXE", "OUTLOOK.EXE", "MSACCESS.EXE"])
| ParentProcessId=*
| selfJoinFilter(
  field=ProcessId,
  where=[
    { #event_simpleName=ProcessRollup2 | ParentProcessId=* },
    { #event_simpleName=ProcessRollup2 | ImageFileName=in(["powershell.exe", "cmd.exe", "wscript.exe", "cscript.exe"]) }
  ],
  include=[ImageFileName, CommandLine, User, ParentProcessId, ComputerName]
)
| groupBy([ComputerName, User], function=collect([ImageFileName, CommandLine]))
```

**MITRE**: T1059 (Command and Scripting Interpreter), T1059.001 (PowerShell), T1059.003 (Windows Command Shell)

### 4.3.2 Living Off The Land Binaries (LOLBins) (T1218)
```cql
// Microsoft signed binaries abused for execution
#event_simpleName=ProcessRollup2
| ImageFileName=in([
  "mshta.exe", "regsvr32.exe", "rundll32.exe", "regasm.exe",
  "installutil.exe", "msbuild.exe", "csc.exe", "vbc.exe",
  "wmic.exe", "certutil.exe", "bitsadmin.exe", "schtasks.exe"
])
| test(match(CommandLine, "(?i)(http|ftp|\\.dll|\\.sct|\\.xml|/download|/url)"))
| ipLocation(OriginSourceIpAddress, as=geo)
| asn(OriginSourceIpAddress, as=asn)
| groupBy([ComputerName, ImageFileName], function=[count(), collect([CommandLine, geo.country, asn.org])])
| sort(_count, order=desc)
```

**MITRE**: T1218 (System Binary Proxy Execution)

### 4.3.3 PowerShell Encoded Commands (T1059.001, T1027)
```cql
#event_simpleName=ProcessRollup2
| ImageFileName=in(["powershell.exe", "pwsh.exe"])
| test(match(CommandLine, "(?i)(-enc\\s+|-encodedcommand\\s+|-e\\s+)[A-Za-z0-9+/]+={0,2}"))
| fileName := lower(ImageFileName)
| decoded := replace(field=CommandLine, with="", regex="(?i)(-enc(odedcommand)?|-e)\\s+")
| groupBy([ComputerName, User], function=[count(), collect([CommandLine, decoded])])
```

**MITRE**: T1059.001 (PowerShell), T1027 (Obfuscated/Stored Files)

### 4.3.4 WMI & WMIC Abuse (T1047, T1546.003)
```cql
// WMI process creation
#event_simpleName=ProcessRollup2
| ImageFileName=in(["wmiprvse.exe", "wmic.exe"])
| test(match(CommandLine, "(?i)(process\\s+call\\s+create|/create)"))
| groupBy([ComputerName, User, ImageFileName], function=[count(), collect(CommandLine)])

// WMIC remote execution
#event_simpleName=ProcessRollup2
| ImageFileName="wmic.exe"
| test(match(CommandLine, "(?i)(/node:|/user:|/password:)"))
| groupBy([ComputerName], function=[count(), collect(CommandLine)])
```

**MITRE**: T1047 (WMI), T1546.003 (WMI Event Subscription)

---

## 4.4 Network Hunting

### 4.4.1 Beaconing Detection (T1071, T1071.001)
```cql
// Regular interval connections (potential beaconing)
#event_simpleName=NetworkConnectIP4
| not(cidr(RemoteAddressIP4, subnet=["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16", "127.0.0.0/8"]))
| RemotePort=in([80, 443, 8080, 8443])
| bucket(span=5m, function=count(), by=[ComputerName, RemoteAddressIP4, RemotePort])
| test(_count > 10)  // More than 10 connections per 5min
| sort(_count, order=desc)
| ipLocation(RemoteAddressIP4, as=geo)
| asn(RemoteAddressIP4, as=asn)
| groupBy([ComputerName, RemoteAddressIP4], function=[sum(_count, as=total_conns), collect([geo.country, asn.org, RemotePort])])
```

**MITRE**: T1071 (Application Layer Protocol), T1071.001 (Web Protocols)

### 4.4.2 Suspicious DNS (T1071.004, T1568)
```cql
// Long subdomains, high entropy, DGA-like
#event_simpleName=DnsRequest
| RequestType=in([1, 28])  // A, AAAA
| test(length(DomainName) > 50)
| entropy := eval(entropy=entropy(DomainName))  // Requires custom function or approximation
| test(entropy > 3.5)
| groupBy([ComputerName, DomainName], function=[count(), collect(RequestType)])
| sort(_count, order=desc)

// Fast-flux / many IPs for one domain
#event_simpleName=DnsRequest
| groupBy([DomainName], function=[count(), collect(ResolvedAddress), dc(ResolvedAddress, as=unique_ips)])
| test(unique_ips > 20)
```

**MITRE**: T1071.004 (DNS), T1568 (Dynamic Resolution)

### 4.4.3 Non-Standard Ports (T1065, T1571)
```cql
#event_simpleName=NetworkConnectIP4
| not(cidr(RemoteAddressIP4, subnet=["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]))
| not(RemotePort=in([80, 443, 53, 22, 25, 110, 143, 993, 995, 3389, 445, 135, 139, 5985, 5986]))
| ipLocation(RemoteAddressIP4, as=geo)
| asn(RemoteAddressIP4, as=asn)
| groupBy([ComputerName, RemoteAddressIP4, RemotePort], function=[count(), collect([ProcessName, geo.country, asn.org])])
| sort(_count, order=desc)
```

**MITRE**: T1065 (Uncommonly Used Port), T1571 (Non-Standard Port)

---

## 4.5 Authentication & Access Hunting

### 4.5.1 Brute Force / Password Spray (T1110, T1110.001, T1110.003)
```cql
// Failed logons from single source to multiple users (password spray)
#event_simpleName=UserLogonFailed
| groupBy([SourceIp, ComputerName], function=[count(), collect(User, limit=100), dc(User, as=unique_users)])
| test(unique_users > 5 AND _count > 10)
| ipLocation(SourceIp, as=geo)
| asn(SourceIp, as=asn)
| sort(_count, order=desc)

// Failed logons for single user from multiple sources (brute force)
#event_simpleName=UserLogonFailed
| groupBy([User, ComputerName], function=[count(), collect(SourceIp, limit=100), dc(SourceIp, as=unique_ips)])
| test(unique_ips > 3 AND _count > 20)
| sort(_count, order=desc)
```

**MITRE**: T1110 (Brute Force), T1110.001 (Password Guessing), T1110.003 (Password Spraying)

### 4.5.2 Impossible Travel (T1550, T1078)
```cql
// Successful logons from geographically distant locations within short time
#event_simpleName=UserLogon
| ipLocation(SourceIp, as=geo)
| sort(User, @timestamp)
| // Calculate distance/time between consecutive logons per user
// Requires sessionization - see Chapter 5 for selfJoin pattern
```

**MITRE**: T1550 (Use Alternate Authentication Material), T1078 (Valid Accounts)

### 4.5.3 Privilege Escalation (T1068, T1548)
```cql
// Process token manipulation, UAC bypass
#event_simpleName=ProcessRollup2
| ImageFileName=in(["consent.exe", "useraccountcontrolsettings.exe"])
| test(match(CommandLine, "(?i)(/auto|/force|bypass)"))
| groupBy([ComputerName, User], function=[count(), collect(CommandLine)])

// Token manipulation via known tools
#event_simpleName=ProcessRollup2
| ImageFileName=in(["sekurlsa.exe", "mimikatz.exe", "rubeus.exe", "tokens.exe"])
| groupBy([ComputerName, User], function=[count(), collect(CommandLine)])
```

**MITRE**: T1068 (Exploitation for Privilege Escalation), T1548 (Abuse Elevation Control Mechanism)

---

## 4.6 Persistence Hunting

### 4.6.1 Scheduled Tasks (T1053.005)
```cql
// Task creation via schtasks or COM
#event_simpleName=ProcessRollup2
| ImageFileName=in(["schtasks.exe", "taskeng.exe"])
| test(match(CommandLine, "(?i)(/create|/sc\\s+|/tr\\s+)"))
| groupBy([ComputerName, User], function=[count(), collect(CommandLine)])

// Task registration events
#event_simpleName=ScheduledTaskRegistered
| groupBy([ComputerName, TaskName], function=[count(), collect([User, Action, Trigger])])
```

**MITRE**: T1053.005 (Scheduled Task)

### 4.6.2 Registry Run Keys (T1547.001)
```cql
// Registry modification for persistence
#event_simpleName=RegistryValueSet
| TargetObject=/Run$/i
| groupBy([ComputerName, TargetObject], function=[count(), collect([User, ImageFileName, ValueData])])

// Via reg.exe
#event_simpleName=ProcessRollup2
| ImageFileName="reg.exe"
| test(match(CommandLine, "(?i)(add.*run|add.*runonce)"))
| groupBy([ComputerName, User], function=[count(), collect(CommandLine)])
```

**MITRE**: T1547.001 (Registry Run Keys / Startup Folder)

### 4.6.3 Service Installation (T1543.003)
```cql
// Service creation
#event_simpleName=ServiceInstalled
| groupBy([ComputerName, ServiceName], function=[count(), collect([User, ImagePath, StartType])])

// Via sc.exe
#event_simpleName=ProcessRollup2
| ImageFileName="sc.exe"
| test(match(CommandLine, "(?i)create"))
| groupBy([ComputerName, User], function=[count(), collect(CommandLine)])
```

**MITRE**: T1543.003 (Windows Service)

---

## 4.7 Defense Evasion Hunting

### 4.7.1 Log Clearing (T1070.001)
```cql
// Security log cleared
#event_simpleName=SecurityLogCleared
| groupBy([ComputerName], function=[count(), collect([User, @timestamp])])

// Wevtutil clear
#event_simpleName=ProcessRollup2
| ImageFileName="wevtutil.exe"
| test(match(CommandLine, "(?i)cl(ean|ear)"))
| groupBy([ComputerName, User], function=[count(), collect(CommandLine)])
```

**MITRE**: T1070.001 (Clear Windows Event Logs)

### 4.7.2 Process Injection (T1055)
```cql
// Cross-process memory access (OpenProcess + WriteProcessMemory)
#event_simpleName=ProcessRollup2
| ImageFileName=in(["rundll32.exe", "regsvr32.exe", "powershell.exe"])
| test(match(CommandLine, "(?i)(inject|createremotethread|writeprocessmemory|virtualallocex)"))
| groupBy([ComputerName, ImageFileName], function=[count(), collect(CommandLine)])
```

**MITRE**: T1055 (Process Injection)

### 4.7.3 Signed Binary Proxy Execution (T1218)
```cql
// Already covered in 4.3.2 LOLBins
// Additional: msxsl.exe, cscript.exe, wscript.exe with remote scripts
#event_simpleName=ProcessRollup2
| ImageFileName=in(["msxsl.exe", "cscript.exe", "wscript.exe"])
| test(match(CommandLine, "(?i)(http|ftp|\\.wsf|\\.js|\\.vbs)"))
| groupBy([ComputerName, ImageFileName], function=[count(), collect(CommandLine)])
```

**MITRE**: T1218 (System Binary Proxy Execution)

---

## 4.8 Discovery & Collection Hunting

### 4.8.1 System Discovery (T1082, T1083, T1057)
```cql
// System info enumeration
#event_simpleName=ProcessRollup2
| ImageFileName=in(["systeminfo.exe", "whoami.exe", "net.exe", "net1.exe", "wmic.exe"])
| test(match(CommandLine, "(?i)(group|user|computer|os|process|service)"))
| groupBy([ComputerName, ImageFileName], function=[count(), collect(CommandLine)])
```

**MITRE**: T1082 (System Information Discovery), T1083 (File and Directory Discovery), T1057 (Process Discovery)

### 4.8.2 Archive Collection (T1560)
```cql
// Archive creation
#event_simpleName=ProcessRollup2
| ImageFileName=in(["7z.exe", "7za.exe", "winrar.exe", "rar.exe", "tar.exe", "gzip.exe"])
| test(match(CommandLine, "(?i)(a|add|create)"))
| groupBy([ComputerName, User], function=[count(), collect(CommandLine)])
```

**MITRE**: T1560 (Archive Collected Data)

---

## 4.9 Command & Control Hunting

### 4.9.1 DNS Tunneling (T1071.004)
```cql
// High volume DNS with long subdomains
#event_simpleName=DnsRequest
| RequestType=in([16, 255])  // TXT, ANY
| test(length(DomainName) > 100)
| groupBy([ComputerName, DomainName], function=[count(), collect(RequestType)])
| sort(_count, order=desc)
```

**MITRE**: T1071.004 (DNS)

### 4.9.2 Non-Application Layer Protocol (T1095)
```cql
// ICMP, raw sockets, custom protocols
#event_simpleName=NetworkConnectIP4
| Protocol=in([1, 58])  // ICMPv4, ICMPv6
| not(cidr(RemoteAddressIP4, subnet=["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]))
| groupBy([ComputerName, RemoteAddressIP4], function=[count(), collect(Protocol)])
```

**MITRE**: T1095 (Non-Application Layer Protocol)

---

## 4.10 Exfiltration Hunting

### 4.10.1 Data Exfiltration Over Web (T1041)
```cql
// Large uploads to external destinations
#event_simpleName=NetworkConnectIP4
| not(cidr(RemoteAddressIP4, subnet=["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]))
| RemotePort=in([80, 443, 8080, 8443])
| bytes_out > 10000000  // > 10MB
| ipLocation(RemoteAddressIP4, as=geo)
| asn(RemoteAddressIP4, as=asn)
| groupBy([ComputerName, RemoteAddressIP4], function=[sum(bytes_out, as=total_out), collect([geo.country, asn.org, RemotePort])])
| sort(total_out, order=desc)
```

**MITRE**: T1041 (Exfiltration Over Command and Control Channel)

### 4.10.2 Cloud Storage Exfiltration (T1567)
```cql
// Uploads to known cloud storage
#event_simpleName=NetworkConnectIP4
| cidr(RemoteAddressIP4, subnet=[
  "52.0.0.0/8", "54.0.0.0/8",    // AWS
  "13.0.0.0/8", "20.0.0.0/8",    // Azure
  "34.0.0.0/8", "35.0.0.0/8"     // GCP
])
| RemotePort=in([80, 443])
| bytes_out > 5000000
| groupBy([ComputerName, RemoteAddressIP4], function=[sum(bytes_out, as=total_out), collect(RemotePort)])
| sort(total_out, order=desc)
```

**MITRE**: T1567 (Exfiltration Over Web Service)

---

## 4.11 MITRE ATT&CK Mapping Table

| Technique ID | Technique Name | CQL Pattern | Chapter Section |
|--------------|----------------|-------------|-----------------|
| T1059.001 | PowerShell | Encoded commands, suspicious params | 4.3.3 |
| T1059.003 | Windows Command Shell | cmd.exe with suspicious args | 4.3.1 |
| T1059.005 | Visual Basic | wscript/cscript with remote scripts | 4.7.3 |
| T1053.005 | Scheduled Task | schtasks.exe /create, TaskRegistered | 4.6.1 |
| T1055 | Process Injection | OpenProcess + WriteProcessMemory | 4.7.2 |
| T1071.001 | Web Protocols | Beaconing to HTTP/HTTPS | 4.4.1 |
| T1071.004 | DNS | DNS tunneling, DGA, fast-flux | 4.4.2, 4.9.1 |
| T1082 | System Info Discovery | systeminfo, whoami, wmic | 4.8.1 |
| T1095 | Non-App Layer Protocol | ICMP, raw sockets | 4.9.2 |
| T1110.001 | Password Guessing | Failed logons single user multi-source | 4.5.1 |
| T1110.003 | Password Spraying | Failed logons single source multi-user | 4.5.1 |
| T1218 | System Binary Proxy | LOLBins (mshta, regsvr32, etc.) | 4.3.2 |
| T1543.003 | Windows Service | sc.exe create, ServiceInstalled | 4.6.3 |
| T1547.001 | Registry Run Keys | reg.exe add Run, RegistryValueSet | 4.6.2 |
| T1550 | Alternate Auth Material | Impossible travel, pass-the-hash | 4.5.2 |
| T1560 | Archive Collected Data | 7z, winrar, tar with create | 4.8.2 |
| T1567 | Exfil to Cloud | Large uploads to AWS/Azure/GCP | 4.10.2 |
| T1568 | Dynamic Resolution | DGA, fast-flux DNS | 4.4.2 |
| T1571 | Non-Standard Port | Connections on uncommon ports | 4.4.3 |

---

## 4.12 Detection Engineering Best Practices

1. **Always use tag filters first** — `#event_simpleName=` is indexed
2. **Limit cardinality** — `groupBy(..., limit=10000)` prevents OOM
3. **Filter before enrich** — `ipLocation()` on 1M events is slow; filter to 1K first
4. **Use `defineTable()` + `match()` for reference sets** — Not `join()` (200k limit)
5. **Test with synthetic data** — `createEvents()` for unit testing detections
6. **Document MITRE mapping** — Include technique IDs in detection names/comments
7. **Version control detections** — Store as code (Git), not just in UI

---

## 4.13 Performance-Aware Hunting

| Anti-Pattern | Problem | Fix |
|--------------|---------|-----|
| `groupBy([User])` no limit | High cardinality → OOM | `groupBy([User], limit=10000)` |
| `join()` on high-cardinality field | 200k row limit → silent truncation | `defineTable()` + `match()` |
| `ipLocation()` on full dataset | Network calls per event → timeout | Filter to <10K events first |
| `sort()` before `head()` | Sorts all, then limits | `sort() | head()` is OK; `head()` after aggregation |
| `timeChart()` without filter | Charts all time → slow | Add tag/field filters first |

---

## 4.14 What's Next

- **Chapter 5**: Joins, lookups, and multi-event correlation deep dive
- **Chapter 6**: Dashboards and visualization
- **Chapter 7**: Performance optimization and reference tables

---

⬆️ [Back to Top](#quick-navigation)

---

# Chapter 5 — Joins, Lookups & Multi-Event Correlation

**Part:** V — Correlation & Joins  
**Type:** Procedure

---

## 5.1 Why Correlation in LogScale?

Security detection requires correlating **multiple event types**: process + network, auth + process, parent + child. LogScale provides three correlation methods with different trade-offs.

---

## 5.2 Join Types Overview

| Method | Max Rows | Cardinality | Execution | Best For |
|--------|----------|-------------|-----------|----------|
| `join()` | 200,000 (hard limit) | Low-Medium | Sequential | Small reference sets, exact matches |
| `selfJoin()` | Memory-bound | High | Optimized filter-first | Parent-child, sessionization |
| `defineTable()` + `match()` | No hard limit | Any | Parallel | Reference sets, enrichment, large lookups |

---

## 5.3 `join()` — Subquery Correlation

### 5.3.1 Inner Join (Default)
```cql
// Enrich process events with user details from auth events
#event_simpleName=ProcessRollup2
| join(
  subquery={
    #event_simpleName=UserLogon
    | groupBy([User], function=tail(1))
    | select([User, ComputerName, SourceIp])
  },
  field=User,
  include=[ComputerName, SourceIp]
)
```
- **Inner join**: Only events with matches in both sides
- **Subquery runs first**, then main query filters to matching keys

### 5.3.2 Left Join
```cql
// Keep all process events, enrich where user exists
#event_simpleName=ProcessRollup2
| join(
  subquery={...},
  field=User,
  include=[ComputerName, SourceIp],
  mode=left
)
```
- **Left join**: All main query events kept, enrichment added where match exists

### 5.3.3 Right Join
```cql
// Keep all auth events, show processes where they exist
#event_simpleName=UserLogon
| join(
  subquery={
    #event_simpleName=ProcessRollup2
    | groupBy([User], function=tail(1))
  },
  field=User,
  include=[ImageFileName, CommandLine],
  mode=left
)
```

### 5.3.4 Join Performance: The 200k Row Limit
```cql
// ⚠️ DANGEROUS: Subquery returns 500k users → SILENTLY TRUNCATES to 200k
#event_simpleName=ProcessRollup2
| join(
  subquery={
    #event_simpleName=UserLogon
    | groupBy([User], function=tail(1))  // 500k unique users
  },
  field=User
)

// ✅ SAFE: Use defineTable + match instead
defineTable(
  name="recent_users",
  query={
    #event_simpleName=UserLogon
    | groupBy([User], function=tail(1))
    | select([User, ComputerName, SourceIp])
  }
)
#event_simpleName=ProcessRollup2
| match(table="recent_users", field=User, include=[ComputerName, SourceIp], strict=false)
```
- **Hard limit**: 200,000 rows from subquery — **no error, silent truncation**
- **Sequential execution**: Main query waits for subquery
- **Use `defineTable()` + `match()`** for production enrichment

**Official ref**: [join() Function](https://library.humio.com/data-analysis/functions-join.html), [Query Joins: Ad-Hoc Tables](https://library.humio.com/data-analysis/query-joins-methods-adhoc-tables.html)

---

## 5.4 `selfJoin()` — High-Cardinality Self-Join

### 5.4.1 `selfJoinFilter()`
```cql
// Parent-child process correlation (optimized)
#event_simpleName=ProcessRollup2
| selfJoinFilter(
  field=ProcessId,
  where=[
    { #event_simpleName=ProcessRollup2 | ParentProcessId=* },  // Parent events
    { #event_simpleName=ProcessRollup2 | ImageFileName="powershell.exe" }  // Child events
  ],
  include=[ImageFileName, CommandLine, User, ParentProcessId, ComputerName, @timestamp]
)
// Result: child events enriched with parent fields (prefixed with _join_)
```

### 5.4.2 When to Use `selfJoin()`
- **High cardinality**: ProcessId, SessionId, CorrelationId
- **Parent-child**: Process tree analysis
- **Sessionization**: Link events by session ID
- **No 200k limit** (within memory)
- **Filter-first**: Each `where` element is a filter pipeline — reduces data before join

**Official ref**: [selfJoin() Function](https://library.humio.com/data-analysis/functions-selfjoin.html), [selfJoinFilter()](https://library.humio.com/data-analysis/functions-selfjoinfilter.html)

---

## 5.5 Ad-Hoc Tables: `defineTable()` + `match()`

### 5.5.1 `defineTable()` Syntax
```cql
// Create ad-hoc table (runs in parallel with main query)
defineTable(
  name="asset_inventory",
  query={
    #repo=assets
    #event_simpleName=AssetInventory
    | select([ip, hostname, owner, department, criticality])
  }
)

// Use in same or different query
#event_simpleName=NetworkConnectIP4
| match(table="asset_inventory", field=RemoteAddressIP4, column="ip", include=[hostname, owner, department], strict=false)
```

### 5.5.2 `match()` Syntax
```cql
// Basic match
match(table="asset_inventory", field=src_ip, column="ip", include=[owner, department])

// Left join (keep unmatched)
match(table="asset_inventory", field=src_ip, column="ip", include=[owner], strict=false)

// Multiple columns
match(file="indicators.csv", column="ioc", field=FileHash, include=["threat_name", "severity", "tags"])
```

### 5.5.3 `defineTable()` vs `join()`: Decision Guide

| Scenario | Use |
|----------|-----|
| Reference set < 200k rows, one-time query | `join()` OK |
| Reference set > 200k rows | `defineTable()` + `match()` **required** |
| Reference set reused across queries | `defineTable()` (define once, use many) |
| Multi-cluster views | `defineTable()` + `match()` only |
| Static CSV/JSON file | `readFile()` + `match()` or `defineTable()` |
| Need parallel execution | `defineTable()` + `match()` |
| Right join semantics needed | `join(mode=left)` |

**LogScale recommends `defineTable()` + `match()` over `join()`** for production use.

**Official ref**: [defineTable()](https://library.humio.com/data-analysis/functions-definetable.html), [match()](https://library.humio.com/data-analysis/functions-match.html), [Query Joins](https://library.humio.com/data-analysis/query-joins-methods-adhoc-tables.html)

---

## 5.6 Lookup Files: `readFile()` + `match()`

### 5.6.1 CSV Lookup Files
```cql
// Upload CSV via UI (Files) or API
// File: indicators.csv
// Columns: ioc, threat_name, severity, tags, source

// Enrich events
#event_simpleName=ProcessRollup2
| match(file="indicators.csv", column="ioc", field=FileHash, include=["threat_name", "severity", "tags"], strict=false)
```

### 5.6.2 Enrichment Patterns
```cql
// IP reputation
match(file="ip_reputation.csv", column="ip", field=src_ip, include=["reputation", "category", "last_seen"])

// User risk scoring
match(file="user_risk.csv", column="user", field=User, include=["risk_score", "watchlist"], strict=false)

// Asset criticality
match(file="assets.csv", column="hostname", field=ComputerName, include=["criticality", "environment", "owner"], strict=false)
```

**Best practice**: Keep lookup files under 1M rows. Update via scheduled automation (API).

---

## 5.7 Correlation Patterns

### 5.7.1 Process Tree (Parent-Child)
```cql
// Full process tree for a host
#event_simpleName=ProcessRollup2
| ComputerName="WKS01"
| selfJoinFilter(
  field=ProcessId,
  where=[
    { #event_simpleName=ProcessRollup2 | ParentProcessId=* },
    { #event_simpleName=ProcessRollup2 }
  ],
  include=[ImageFileName, CommandLine, User, ParentProcessId, @timestamp]
)
| sort(@timestamp)
| select([@timestamp, ImageFileName, CommandLine, User, ParentProcessId, _join_ImageFileName, _join_CommandLine])
```

### 5.7.2 Session Reconstruction
```cql
// Link auth + process + network by session
defineTable(
  name="user_sessions",
  query={
    #event_simpleName=UserLogon
    | select([User, ComputerName, SourceIp, SessionId, @timestamp])
  }
)

#event_simpleName=ProcessRollup2
| match(table="user_sessions", field=[User, ComputerName], column=[User, ComputerName], include=[SessionId, SourceIp], strict=false)
| // Now enrich network events
| match(table="user_sessions", field=[User, ComputerName], column=[User, ComputerName], include=[SessionId], strict=false)
```

### 5.7.3 Lateral Movement
```cql
// SMB/PSExec lateral movement
#event_simpleName=NetworkConnectIP4
| RemotePort=in([445, 135, 139])
| not(cidr(RemoteAddressIP4, subnet=["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]))

// Enrich with process creating connection
| defineTable(
    name="process_network",
    query={
      #event_simpleName=ProcessRollup2
      | select([ProcessId, ImageFileName, CommandLine, User, ComputerName])
    }
  )
| // Requires correlation via ProcessId - use selfJoin if available
```

---

## 5.8 Multi-Cluster Views

LogScale **multi-cluster views** allow querying across clusters. `defineTable()` + `match()` works across clusters; `join()` does **not**.

```cql
// defineTable works in multi-cluster views
defineTable(
  name="global_assets",
  query={
    #repo=global_assets
    | select([ip, hostname, region])
  }
)

// In any cluster's query
#event_simpleName=NetworkConnectIP4
| match(table="global_assets", field=RemoteAddressIP4, column="ip", include=[hostname, region], strict=false)
```

---

## 5.9 What's Next

- **Chapter 6**: Dashboards and visualization
- **Chapter 7**: Performance optimization and reference tables

---

⬆️ [Back to Top](#quick-navigation)

---

# Chapter 6 — Dashboards, Widgets & Visualization

**Part:** VI — Dashboards & Visualization  
**Type:** Procedure

**Why this exists:** Raw query results are hard to consume at scale. Dashboards turn query results into visual answers that teams can monitor without writing CQL. A dashboard answers "what is happening now" and "what changed" at a glance, while individual queries answer "why did this happen."

**What it is:** Dashboard creation workflow, layout and time controls, 11 widget types, widget configuration, filters, sharing, scheduled reports, and best practices.

**How to use it:** Define the decision the dashboard supports first. Create one query per widget. Choose widget type by data shape (timeChart for trends, bar for comparisons, table for details, single value for KPIs). Add time range parameters. Set refresh frequency. Share with role-based access.

**What can go wrong:** A dashboard without a clear question becomes a collection of pretty charts that no one acts on. Widget queries that scan full repositories are expensive to refresh. Time range overrides on individual widgets can create inconsistent views. A dashboard shows what happened — it does not explain why without drilling into the underlying query.

---

## 6.1 Dashboard Creation Workflow

1. **Define questions** — What decisions will this dashboard support?
2. **Design queries** — One query per widget, optimized for dashboard refresh
3. **Create dashboard** — UI: Dashboards → New Dashboard
4. **Add widgets** — Choose type per data (timeChart → Time Chart, groupBy → Table/Bar)
5. **Add parameters** — Time range, repository, filter dropdowns
6. **Set refresh** — Live (30s-5m) or scheduled
7. **Share** — Role-based access, public links, scheduled PDF reports

---

## 6.2 Dashboard Layout & Time Controls

- **Time range selector**: Global (top-right) or per-widget override
- **Parameters**: `${parameter_name}` in queries, rendered as dropdowns/text inputs
- **Layout**: Drag-drop grid, resize widgets
- **Sections**: Group widgets with headers

```cql
// Parameterized query example
#event_simpleName=ProcessRollup2
| ComputerName=${computer_name}
| ImageFileName=${process_name}
| timeChart(span=${span}, function=count())
```

---

## 6.3 Widget Types Reference

### 6.3.1 Time Chart 📈
- **Query**: `timeChart(span=1h, function=count(), series=field)`
- **Use for**: Trends over time, multiple series comparison
- **Options**: Line/area/bar, stacking, legend, Y-axis scale

### 6.3.2 Bar / Column Chart 📊
- **Query**: `groupBy([field], function=count()) | sort(_count, order=desc) | head(20)`
- **Use for**: Top N categories, distribution
- **Options**: Horizontal/vertical, stacking, value labels

### 6.3.3 Pie Chart 🥧
- **Query**: `groupBy([field], function=count()) | head(10)`
- **Use for**: Proportions (max 10 slices)
- **Options**: Donut, labels, legend

### 6.3.4 Table 📋
- **Query**: `table([fields], limit=100)` or `groupBy(...) | table([fields])`
- **Use for**: Detailed event lists, aggregated results
- **Options**: Column formatting, sorting, pagination, drill-down

### 6.3.5 Single Value 🔢
- **Query**: `groupBy([], function=count())` or `count()`
- **Use for**: KPIs, totals, current status
- **Options**: Trend comparison, thresholds, colors, sparkline

### 6.3.6 Gauge 📐
- **Query**: Single numeric value
- **Use for**: Metrics with thresholds (CPU%, disk%, error rate)
- **Options**: Min/max, bands (green/yellow/red), needle/mark

### 6.3.7 Sankey 🔗
- **Query**: `groupBy([source, target], function=sum(weight))`
- **Use for**: Flow analysis (process tree, network paths, user journeys)
- **Options**: Node colors, link opacity, labels

### 6.3.8 World Map 🌍
- **Query**: `ipLocation(ip, as=geo) | groupBy([geo.country], function=count())`
- **Use for**: Geographic distribution
- **Options**: Projection, color scale, tooltips

### 6.3.9 Heat Map 🔥
- **Query**: `bucket(span=1h, function=count(), by=[field1, field2])`
- **Use for**: Density over time × category
- **Options**: Color scale, cell labels

### 6.3.10 Event List 📄
- **Query**: `select([@timestamp, field1, field2]) | sort(@timestamp, order=desc) | head(100)`
- **Use for**: Raw event inspection, drill-down from other widgets
- **Options**: Column selection, `@rawstring` expand, highlighting

### 6.3.11 Text / Markdown 📝
- **Content**: Static markdown, documentation, runbooks
- **Use for**: Context, instructions, links to playbooks

---

## 6.4 Widget Configuration

| Setting | Description |
|---------|-------------|
| **Title** | Descriptive name |
| **Description** | Hover tooltip |
| **Query** | CQL query (parameterized) |
| **Time range** | Widget-specific or global |
| **Refresh** | Live interval or manual |
| **Visualization options** | Per-widget-type (colors, axes, labels) |
| **Drill-down** | Click → filter other widgets or open query |

---

## 6.5 Dashboard Filters & Parameters

```cql
// Parameter syntax: ${parameter_name}
// In UI: Parameters tab → add parameter
// Types: Text, Dropdown (static or query-based), Time Range, Repository

// Example: Dropdown populated from query
// Parameter: computer_name
// Query for dropdown:
#event_simpleName=ProcessRollup2
| groupBy([ComputerName], function=count())
| sort(_count, order=desc)
| head(100)
| select([ComputerName])

// In widget query:
#event_simpleName=ProcessRollup2
| ComputerName=${computer_name}
| timeChart(span=1h, function=count())
```

---

## 6.6 Sharing & Scheduled Reports

- **Role-based access**: Assign dashboard to roles
- **Public links**: Time-limited, read-only
- **Scheduled PDF reports**: Daily/weekly/monthly, email delivery
- **Embed**: iframe embedding (with auth)

---

## 6.7 Export Options

- **CSV**: From Table/Event List widgets
- **JSON**: Via API
- **PDF**: Scheduled reports or manual export
- **Query results**: API `/queryjobs` endpoint

---

## 6.8 Dashboard Best Practices

1. **One question per dashboard** — Focused dashboards load faster
2. **Parameterize everything** — Time range, host, user, process
3. **Use `timeChart()` for time widgets** — Optimized for dashboards
4. **Limit widget queries** — `head(20)` for bars, `limit=100` for tables
5. **Set appropriate refresh** — Live for SOC (30s-1m), scheduled for exec (daily)
6. **Name widgets clearly** — "Top 10 Processes by Count" not "Chart 1"
7. **Document in Text widget** — Data source, refresh, owner, links

### Chapter 6 Quick Skepticism — When NOT to Use Dashboards

| Situation | When to Avoid Dashboard | Better Alternative |
|-----------|----------------------|-------------------|
| Real-time detection alerting | Dashboards are passive — no alert on threshold breach | Use detection rules (Chapter 4/5) |
| Ad-hoc investigation | Dashboards are pre-built; cannot answer new questions on the fly | Use raw Search/CQL queries |
| High-cardinality breakdowns | Widgets time out or truncate on high-cardinality fields | Use `tstats` or filtered aggregation queries |
| Debugging a specific event | Dashboards show aggregates, not individual events | Search for the specific event ID |
| One-time analysis | Dashboard setup overhead exceeds analysis value | Run a single CQL query |

</details>

## 6.9 What's Next

- **Chapter 7**: Performance optimization and reference tables

---

⬆️ [Back to Top](#quick-navigation)

---

# Chapter 7 — Performance, Optimization & Reference

**Part:** VII — Performance & Optimization  
**Type:** Reference

---

## 7.1 How LogScale Stores Data: Segment Files

LogScale writes events to **segment files** (compressed, columnar, time-partitioned).

```
Segment File Structure:
┌─────────────────────────────────────────────────────┐
│  Header: schema, time range, row count, bloom filters│
├─────────────────────────────────────────────────────┤
│  Column: @timestamp (compressed, sorted)           │
│  Column: @rawstring (compressed, dictionary encoded)│
│  Column: #repo (tagged, bloom filter)              │
│  Column: #type (tagged, bloom filter)              │
│  Column: #event_simpleName (tagged, bloom filter)  │
│  Column: host, source, ... (standard fields)       │
│  Column: ImageFileName, CommandLine, ... (parser)  │
└─────────────────────────────────────────────────────┘
```

**Key properties**:
- **Time-sorted**: `@timestamp` is primary sort key
- **Columnar**: Only read columns needed
- **Compressed**: Dictionary encoding, delta encoding for time
- **Bloom filters**: On tagged fields for fast segment elimination

---

## 7.2 Tagged Fields: The Index Advantage

```cql
// Tag filter: checks bloom filter → eliminates segments → reads only matching
#event_simpleName=ProcessRollup2
// Scans ~1% of segments vs 100% for non-tagged field

// Non-tagged field: reads all segments in time range
ImageFileName="powershell.exe"
// Scans 100% of segments in time range
```

**Performance difference**: 10x-1000x faster for tag filters.

---

## 7.3 Query Execution Model

```
Query → Parser → Optimizer → Executor
           │
           ▼
    ┌─────────────────┐
    │ Segment Pruning │  (tag filters, time range)
    └────────┬────────┘
             │
             ▼
    ┌─────────────────┐
    │ Column Reading  │  (only needed columns)
    └────────┬────────┘
             │
             ▼
    ┌─────────────────┐
    │ Pipeline Exec   │  (filter → transform → aggregate)
    └────────┬────────┘
             │
             ▼
         Results
```

**Pipeline execution**: Streaming where possible, materialization at aggregation.

---

## 7.4 Cardinality Management

### 7.4.1 Always Use `limit=` in `groupBy()`
```cql
// ❌ DANGEROUS: No limit → OOM on high cardinality
groupBy([User], function=count())

// ✅ SAFE: Limit prevents unbounded memory
groupBy([User], function=count(), limit=10000)

// ✅ SAFE: limit=max only for known small cardinality
groupBy([action], function=count(), limit=max)  // action has ~10 values
```

### 7.4.2 `limit=max` Only When Necessary
```cql
// Known low cardinality
groupBy([event_platform], function=count(), limit=max)  // Win/Lin/Mac only

// Unknown or high cardinality
groupBy([User], function=count(), limit=10000)
groupBy([FileHash], function=count(), limit=50000)
```

### 7.4.3 Filter Before Transform
```cql
// ❌ SLOW: Transform 1M events, then filter
#event_simpleName=ProcessRollup2
| fileName := lower(ImageFileName)
| fileName="powershell.exe"
| groupBy([ComputerName], function=count())

// ✅ FAST: Filter first (tag + field), then transform
#event_simpleName=ProcessRollup2
| ImageFileName="powershell.exe"
| fileName := lower(ImageFileName)
| groupBy([ComputerName], function=count(), limit=10000)
```

---

## 7.5 Statement Ordering Performance

| Order | Query | Why |
|-------|-------|-----|
| ❌ | `groupBy` → `filter` | Aggregates all, then filters |
| ✅ | `filter` → `groupBy` | Reduces cardinality before aggregation |
| ❌ | `sort` → `filter` | Sorts full dataset |
| ✅ | `filter` → `sort` | Sorts reduced dataset |
| ❌ | `timeChart` → `filter` | Charts all time buckets |
| ✅ | `filter` → `timeChart` | Charts filtered data only |
| ❌ | `ipLocation` → `filter` | GeoIP on all events |
| ✅ | `filter` → `ipLocation` | GeoIP on <10K events |

---

## 7.6 Time Range Optimization

```cql
// ❌ SLOW: Default time range (often 24h or 7d)
#event_simpleName=ProcessRollup2

// ✅ FAST: Explicit narrow time range
#event_simpleName=ProcessRollup2
// In UI: Set time range to "Last 1 hour"
// In API: start=2026-09-23T10:00:00Z end=2026-09-23T11:00:00Z

// ✅ FAST: Relative time in query (if supported)
#event_simpleName=ProcessRollup2
// Time range set in query context
```

**Smaller time range = fewer segments = faster query**.

---

## 7.7 `join()` vs `selfJoin()` vs `defineTable()` Performance

| Method | Max Rows | Execution | Memory | Use Case |
|--------|----------|-----------|--------|----------|
| `join()` | 200k (hard) | Sequential | Medium | Small ref sets (<50k) |
| `selfJoin()` | Memory | Filter-first parallel | High | Parent-child, high cardinality |
| `defineTable()` + `match()` | No limit | Parallel | Configurable | **Production enrichment** |

**Recommendation**: Default to `defineTable()` + `match()` for all enrichment. Use `selfJoin()` for sessionization/parent-child. Avoid `join()` in production.

---

## 7.8 Live vs Scheduled Query Performance

| Aspect | Live Query | Scheduled Query |
|--------|------------|-----------------|
| **Refresh** | 30s-5m | Cron schedule |
| **Time range** | Rolling window | Fixed window |
| **Results** | Streamed | Materialized |
| **Use case** | SOC dashboards, real-time alerting | Reports, daily summaries |
| **Optimization** | Narrow time range, `limit=` | Can use wider ranges, pre-aggregate |

---

## 7.9 Query Debugging

```cql
// Inspect intermediate results
#event_simpleName=ProcessRollup2
| ImageFileName="powershell.exe"
| // Add this to see rows at this point
| select([@timestamp, ComputerName, ImageFileName, CommandLine])
| head(10)

// Count events at each stage
#event_simpleName=ProcessRollup2
| count(as=stage1)
| ImageFileName="powershell.exe"
| count(as=stage2)
| test(match(CommandLine, "(?i)encoded"))
| count(as=stage3)
// Returns: stage1, stage2, stage3 counts
```

**UI Tools**: Query Jobs panel shows execution time, rows scanned, segments read, memory used.

---

## 7.10 Optimization Checklist

- [ ] Tag filters first (`#event_simpleName=`, `#repo=`)
- [ ] Explicit narrow time range
- [ ] Field filters before complex filters (`in`, `test`, `cidr`)
- [ ] `limit=` on every `groupBy()`, `collect()`, `top()`
- [ ] `defineTable()` + `match()` for enrichment (not `join()`)
- [ ] Filter before enrichment (`ipLocation`, `asn`, `rdns`)
- [ ] Filter before transform (`:=`, `format`, `regex`)
- [ ] `select()` instead of `table()` for event lists (no aggregation)
- [ ] `timeChart()` for dashboard time series (not `bucket()` + `sort`)
- [ ] Test with Job Inspector: segments read, rows processed, memory, time

---

## 7.11 Reference: Decision Tables & Cheat Sheets

### 7.11.1 Filter Function Decision Table

| Need | Function | Example |
|------|----------|---------|
| Tagged field exact | `#tag=value` | `#event_simpleName=ProcessRollup2` |
| Tagged field prefix | `#tag=prefix*` | `#event_simpleName=Process*` |
| Field exact | `field=value` | `ImageFileName="powershell.exe"` |
| Field prefix | `field=prefix*` | `ImageFileName="power*"` |
| Multiple values (OR) | `in(field, values=[...])` | `ImageFileName=in(["ps.exe","pwsh.exe"])` |
| Field comparison | `test(field1 > field2)` | `test(bytes_out > bytes_in)` |
| Complex boolean | `test((A AND B) OR C)` | `test((user="admin" AND src_ip!="10/8") OR fail>5)` |
| IP in range | `cidr(ip, subnet=[...])` | `cidr(src_ip, ["10.0.0.0/8"])` |
| Regex match | `test(match(field, "regex"))` | `test(match(cmd, "(?i)enc"))` |
| Field exists | `test(field=X)` | `test(field=ParentProcessId)` |
| Field missing | `test(not(field=X))` | `test(not(field=User))` |

### 7.11.2 Aggregation Function Quick Reference

| Need | Function | Example |
|------|----------|---------|
| Count events | `count()` | `groupBy([host], function=count())` |
| Sum field | `sum(field=X)` | `sum(bytes)` |
| Average field | `avg(field=X)` | `avg(bytes)` |
| Min/Max field | `min(field=X)` / `max(field=X)` | `min(@timestamp)` |
| Collect values | `collect(field=X, limit=N)` | `collect(ImageFileName, limit=100)` |
| Multiple aggs | `function=[count(), sum(X)]` | `function=[count(), sum(bytes)]` |
| Time buckets | `bucket(span=1h, function=...)` | `bucket(span=1h, function=count())` |
| Time chart | `timeChart(span=1h, function=...)` | `timeChart(span=1h, function=count(), series=host)` |
| Top N | `top(N, field=X)` | `groupBy([f], function=count()) | top(10, field=_count)` |
| Distinct count | `dc(field=X, as=Y)` | `dc(User, as=unique_users)` |

### 7.11.3 Join Method Decision Guide

| Scenario | Recommended |
|----------|-------------|
| Reference set < 50k, one-off | `join()` |
| Reference set > 50k | `defineTable()` + `match()` |
| Reference set reused | `defineTable()` + `match()` |
| Multi-cluster view | `defineTable()` + `match()` |
| Parent-child (ProcessId) | `selfJoinFilter()` |
| Sessionization (SessionId) | `selfJoinFilter()` |
| Static CSV file | `readFile()` + `match()` |
| Right join needed | `join(mode=left)` |

### 7.11.4 CQL vs SPL Syntax Cheat Sheet

| Operation | CQL | SPL |
|-----------|-----|-----|
| Field assignment | `x := y + 1` | `eval x=y+1` |
| Concat | `a + " " + b` / `concat(a," ",b)` | `a." ".b` |
| Rename | `rename(old, as=new)` | `rename old AS new` |
| Group + count | `groupBy([f], function=count())` | `stats count by f` |
| Time bucket | `bucket(span=1h, function=count())` | `bin span=1h \| stats count` |
| Time chart | `timeChart(span=1h, function=count())` | `timechart span=1h count` |
| Tag filter | `#tag=value` | N/A |
| Field filter | `field=value` | `field=value` |
| In (OR) | `in(field, values=[...])` | `field IN (...)` |
| Regex extract | `regex("(?<f>...)", field=@rawstring)` | `rex field=_raw "(?<f>...)"` |
| Regex filter | `test(match(field, "regex"))` | `regex field="regex"` |
| Lookup enrich | `match(file="x.csv", column="c", field=f)` | `lookup x.csv c AS f` |
| Join | `join(subquery={...}, field=f)` | `join f [ search ... ]` |
| Table output | `table([fields], limit=N)` | `table fields` |
| Select fields | `select([fields])` | `fields f1, f2` |
| Sort | `sort(field, order=desc)` | `sort -field` |
| Head | `head(N)` | `head N` |
| Format time | `formatTime("%Y-%m-%d", field=@timestamp)` | `strftime(_time, "%Y-%m-%d")` |

### 7.11.5 Statement Ordering Cheat Sheet

```
1. TAG FILTERS          #event_simpleName=X #repo=Y
2. FIELD FILTERS        field="value" field="prefix*"
3. COMPLEX FILTERS      in(), test(), cidr(), match()
4. TRANSFORMATIONS      :=, format(), concat(), split(), lower(), replace()
5. ENRICHMENT           ipLocation(), asn(), rdns(), match(), join()
6. AGGREGATION          groupBy(), bucket(), timeChart(), stats(), collect()
7. POST-PROCESSING      sort(), head(), tail(), table(), select(), rename(), drop()
```

### 7.11.6 Common Mistakes & Anti-Patterns

| Mistake | Problem | Fix |
|---------|---------|-----|
| No `limit=` on `groupBy()` | OOM on high cardinality | Always `limit=10000` (or appropriate) |
| `join()` for enrichment | 200k silent truncation | `defineTable()` + `match()` |
| `ipLocation()` on full dataset | Timeout, slow | Filter to <10K events first |
| `sort()` before `filter()` | Sorts all data | Filter first |
| `table()` for event list | Aggregates (loses events) | Use `select()` |
| No time range | Scans all data | Set explicit time range |
| `field=*` for existence | Slow (full scan) | `test(field=X)` |
| `regex()` without named groups | No fields created | Use `(?<name>...)` |
| `cidr()` with huge subnet list | Slow | Use `defineTable()` for large CIDR lists |

### 7.11.7 Glossary

| Term | Definition |
|------|------------|
| **Event** | Single record with `@timestamp`, `@rawstring`, fields |
| **Repository** | Physical storage container with retention/access |
| **View** | Logical subset of repository(s) with optional field mapping |
| **Tagged Field** | Indexed field (`#tag`) with bloom filter for fast filtering |
| **Parser** | Ingestion-time transformation (regex, kvParse, JSON) |
| **CPS** | CrowdStrike Parsing Standard — normalized field names |
| **Segment File** | Compressed, columnar, time-partitioned storage unit |
| **Bloom Filter** | Probabilistic index for tagged fields |
| **Cardinality** | Number of unique values in a field |
| **Ad-Hoc Table** | `defineTable()` — named subquery for `match()` |
| **Live Query** | Continuously refreshing query (dashboard) |
| **Scheduled Query** | Runs on cron, materializes results |

### 7.11.8 File Inventory

```
chatgpt-cql/
├── README.md           # Overview, learning path, evidence standard
├── INDEX.md            # This file (table of contents)
├── SOURCES.md          # Official docs, community refs, evidence standard
├── CQL.md              # This comprehensive reference (all chapters)
├── labs/
│   ├── data/
│   │   ├── process_events.json      # Synthetic ProcessRollup2 events
│   │   ├── network_events.json      # Synthetic NetworkConnectIP4 events
│   │   ├── auth_events.json         # Synthetic UserLogon/Failed events
│   │   ├── dns_events.json          # Synthetic DnsRequest events
│   │   └── lookup_files/            # CSV files for match() practice
│   ├── 01-syntax-fundamentals/
│   │   └── README.md                # Lab: CQL vs SPL, field assignment, filtering
│   ├── 02-function-practice/
│   │   └── README.md                # Lab: groupBy, timeChart, ipLocation, match
│   ├── 03-threat-hunting/
│   │   └── README.md                # Lab: Brute force, beaconing, process chains
│   └── 04-dashboards/
│       └── README.md                # Lab: Widget creation, parameters, sharing
```

### 7.11.9 Version History

| Version | Date | Changes |
|---------|------|---------|
| 1.0 | 2026-11-19 | Initial release: 7 chapters, 3.8 function lookup, MITRE mapping, labs structure |

### 7.11.10 Contributing

This is a living reference. Contributions welcome for:

- New CQL functions/features (LogScale updates)
- Corrections to function classifications
- Additional threat hunting patterns
- Performance benchmarks
- Lab exercises with synthetic data

**Requirements**:
1. Provide reproducible example with `createEvents()`
2. Identify LogScale version
3. Show expected output
4. Cite official LogScale documentation

---

# Chapter 8 — Arrays & Nested Data

**Part:** III — Functions & Data Reference  
**Type:** Reference

**Why this exists:** Log events often contain lists — multiple IP addresses, multiple DNS answers, multiple users in a group. CQL represents these as numbered fields (`field[0]`, `field[1]`, ...) rather than a true array type. If you treat a repeated field as a single value, your equality tests, counts and lookups will silently return wrong results.

**What it is:** Flat vs nested arrays, array utilities (`array:contains`, `array:exists`, `array:filter`, `array:length`, `array:dedup`, `array:append`), nested array functions (`objectArray:eval`, `objectArray:exists`), and real hunting examples.

**How to use it:** Identify whether your field is flat (numbered fields) or nested (objects with sub-fields). Use `array:*` functions for flat arrays, `objectArray:*` for nested. Filter with `array:contains()` or `array:exists()`. Count with `array:length()`. Reduce with `objectArray:eval()`.

**What can go wrong:** Pointing a flat-array function at a nested array returns nothing — `users[0]` has no value, only `users[0].name` does. `array:contains()` checks exact values, not conditions. `array:exists()` checks conditions but is slower. An empty array and a missing field are different — test both. Index zero may vary by source; never assume order.

---

<details open>
<summary><strong>## 8.1 How CQL Writes Arrays 📦</strong></summary>

LogScale has no special "array type." An array is simply a naming convention on ordinary fields, borrowed from JSON:

```cql
emails[0] = alice@corp.com
emails[1] = bob@corp.com
emails[2] = eve@evil.com
```

Three normal fields. The `[number]` in the name is what makes CQL treat them as one array.

When a function needs the whole array, you write the name with empty brackets:

```cql
"emails[]"
```

Read `emails[]` as: "The array called emails — all of its elements."

And `emails[0]` as: "Only the first element."

That's the entire notation. Numbered = one element, empty = all of them.

</details>

---

<details>
<summary><strong>## 8.2 Flat vs Nested — The Distinction That Decides Everything ⚠️</strong></summary>

This distinction is extremely important, because it decides which function family you're allowed to use.

| Type | Example | Functions |
|------|---------|-----------|
| **FLAT array** | `ips[0] = 10.0.0.5`, `ips[1] = 10.0.0.9` | `array:*` (contains, filter, exists, length, reduce) |
| **NESTED array** | `users[0].name = alice`, `users[0].role = admin` | `objectArray:*` (eval, exists) |

**Rule**: Point a flat-array function at a nested array and it simply won't see the elements — because `users[0]` itself has no value; only `users[0].name` does. This mismatch is the #1 source of "my array query returns nothing" confusion.

</details>

---

<details>
<summary><strong>## 8.3 Filtering Events by Array Content 🔍</strong></summary>

### 8.3.1 `array:contains()` — Exact Value Match
```cql
#event_simpleName=DnsRequest
| array:contains("dns_answers[]", value="185.220.101.4")
```
- **Filters EVENTS** (keeps/drops whole events)
- **Exact match only** — no wildcards, no comparisons
- **Hard limit**: Cannot wildcard-search across an array

### 8.3.2 `array:exists()` — Condition Match
```cql
| array:exists(array="fileSizes[]", var=x, condition=test(x > 100000000))
```
- **Filters EVENTS** by condition on elements
- `var=x` — nickname for "current element" inside condition
- Uses full `test()` expression language → [§3.2.4](#324-test-expression-evaluation-)

### 8.3.3 `array:filter()` — Transform Elements (Not Events)
```cql
| array:filter(array="emails[]", var=e, function={e = /example\.com$/}, asArray="external[]")
```
- **Filters ELEMENTS** into a NEW array — all events survive
- Original array unchanged
- Order preserved

**Decision Guide**:
| Need | Function |
|------|----------|
| Exact value in array | `array:contains()` |
| Comparison/logic/regex on elements | `array:exists()` |
| Extract matching elements to new array | `array:filter()` |

</details>

---

<details>
<summary><strong>## 8.4 Array Utilities 🔧</strong></summary>

### 8.4.1 `array:dedup()` — Remove Duplicates
```cql
| array:dedup("dns_answers[]")
```
DNS logs love repeating answers; threat-intel lists love duplicate IOCs. Dedup before you count, or your numbers lie.

### 8.4.2 `array:append()` — Add Elements
```cql
| array:append(array="tags[]", values=["reviewed"])
```
Typical use: building up an enrichment array as your pipeline progresses — tag events as they pass through checks, then filter or group on the tags at the end.

</details>

---

<details>
<summary><strong>## 8.5 Calculating Over Arrays 📊</strong></summary>

### 8.5.1 `array:length()` — Count Elements (Flat Arrays Only)
```cql
| array:length("dns_answers[]", as=answerCount)
| answerCount > 10
```
⚠️ **Gotcha**: Only works on **flat arrays**. On nested arrays (`resources[0].ARN`), elements have no direct values → count comes back empty.

**Workaround for nested arrays**:
```cql
| objectArray:eval(array="resources[]", asArray="tmp[]", function={tmp := true})
| array:length("tmp[]", as=resourceCount)
| array:drop("tmp[]")
```

### 8.5.2 The `reduce` Family — Aggregate Arrays

| Function | Direction | Use Case |
|----------|-----------|----------|
| `array:reduceRow()` | Across each event's array (per row) | Average score per event |
| `array:reduceColumn()` | Down each index (per column) | Sensor 0 vs Sensor 1 averages |
| `array:reduceAll()` | Everything (one number) | Overall average |

```cql
// Per event (row)
| array:reduceRow("scores[]", var=x, function=avg(x))

// Per position (column)
| array:reduceColumn("scores[]", var=x, function=avg(x))

// All elements
| array:reduceAll("scores[]", var=x, function=avg(x))
```

⚠️ **Production warning**: Parts marked experimental; verify in your tenant before wiring into production detections.

</details>

---

<details>
<summary><strong>## 8.6 Nested Arrays: objectArray:* Functions 🏗️</strong></summary>

### 8.6.1 `objectArray:eval()` — The Bridge to Flat
```cql
| objectArray:eval(array="users[]", asArray="names[]", var=x, function={names := x.name})
```
Walks an array of objects and builds a **new flat array** from extracted fields. Once flat, the entire `array:*` toolbox applies.

```cql
// Combine sub-fields (from docs)
| objectArray:eval("in[]", asArray="out[]", var=x, function={out := format("%s:%s", field=[x.key, x.value])})
// in[0].key=a, in[0].value=b  →  out[0] = a:b
```

### 8.6.2 `objectArray:exists()` — Filter by Nested Content
```cql
| objectArray:exists(array="Vendor.resources[]", condition=test(Vendor.resources.ARN == "arn:aws:*"))
```
For arrays of objects, you **must** use this (not `array:exists()`). Deep nesting: `objectArray:exists()` outermost with `array:exists()` inside condition.

</details>

---

<details>
<summary><strong>## 8.7 Real SOC Example — Hunting in DNS Arrays 🎯</strong></summary>

```cql
#event_simpleName=DnsRequest
| array:exists(array="dns_answers[]", var=ip, condition=test(ip == "185.220.*"))
| array:filter(array="dns_answers[]", var=ip, function={ip = "185.220.*"}, asArray="torIPs[]")
| array:length("dns_answers[]", as=totalAnswers)
| groupBy(ComputerName, function=[
    count(as=Queries),
    collect([torIPs[0]])
])
```

**Chapters stacking**:
- Ch 8 → `exists`, `filter`, `length` (array work)
- Ch 7 → `test()` inside condition (logic)
- Ch 5 → `groupBy`, `count`, `collect` (summary)

</details>

---

<details>
<summary><strong>## 8.8 KQL Comparison 🔄</strong></summary>

| KQL | CQL |
|-----|-----|
| `where DnsAnswers has_any ("185.220.101.4")` | `array:contains("dns_answers[]", value="185.220.101.4")` |
| `where array_length(DnsAnswers) > 10` | `array:length("dns_answers[]", as=n) \| n > 10` |
| `mv-expand answer = DnsAnswers \| where answer startswith "185.220"` | `array:exists(array="dns_answers[]", var=x, condition=test(x == "185.220.*"))` |

**Philosophy**: KQL explodes arrays into rows (`mv-expand`) then uses row operators. CQL walks arrays in place with `var`-based functions. Don't look for `mv-expand` in CQL — use `array:filter()`/`objectArray:eval()` instead.

</details>

---

<details>
<summary><strong>## 8.9 Common Mistakes ❌</strong></summary>

| Mistake | Problem | Fix |
|---------|---------|-----|
| `dns_answers[] = *evil*` | Wildcard doesn't search array | Use `array:exists()` + `test()` |
| `array:contains("users[]", "alice")` on nested | Silently finds nothing | Use `objectArray:*` or `objectArray:eval()` bridge |
| Missing `[]` or quotes | `array:length(dns_answers)` fails | Use `array:length("dns_answers[]")` |
| `array:filter()` didn't shrink results | It reshapes arrays, doesn't drop events | Chain `array:exists()` first if you want both |

</details>

### Chapter 8 Quick Skepticism — Arrays and Nested Data Limitations

| Situation | Problem | Avoidance |
|-----------|---------|-----------|
| Flat array function on nested array | Returns nothing — `users[0]` has no value, only `users[0].name` does | Check flat vs nested before choosing function family |
| `array:contains()` for conditional match | Checks exact values only, not conditions | Use `array:exists()` for conditions |
| `array:exists()` on every event | Slower than `array:contains()` for exact matches | Use `contains` when exact value is enough |
| Empty array vs missing field | Different conditions — test both separately | `array:length("field[]") = 0` vs `test(not(field=*))` |
| Assuming array order | Index zero may vary by source | Never assume `field[0]` is first or most recent |
| `array:filter()` without follow-up | Reshapes arrays but does not drop events | Chain `array:exists()` after filter if you need both |

</details>

---

# Chapter 9 — Correlating Events (Joins, Self-Joins, Lookups)

**Part:** V — Correlation & Joins  
**Type:** Worked Example

---

<details open>
<summary><strong>## 9.1 The Correlation Problem 🔗</strong></summary>

Everything until now compared events to conditions. **Correlation compares events to OTHER events from somewhere else.**

```
STREAM A (ProcessRollup2)          STREAM B (NetworkListenIP4)
"powershell started, PID 4712"     "PID 4712 opened port 4444"
                    └──────────────┘
                    SAME PROCESS → Now it's a finding
```

Neither event is suspicious alone. PowerShell starts constantly; ports open constantly. **PowerShell that opens a listener = backdoor.**

</details>

---

<details>
<summary><strong>## 9.2 Method Comparison 📊</strong></summary>

| Method | Max Rows | Cardinality | Execution | Best For |
|--------|----------|-------------|-----------|----------|
| `join()` | 200,000 (hard limit) | Low-Medium | Sequential | Small reference sets, exact matches |
| `selfJoin()` | Memory-bound | High | Filter-first parallel | Parent-child, sessionization |
| `defineTable()` + `match()` | No hard limit | Any | Parallel | **Production enrichment**, large lookups |
| `readFile()` + `match()` | File size | Any | Parallel | Static CSV/JSON reference data |

**LogScale recommends `defineTable()` + `match()` over `join()`** for production use.

</details>

---

<details>
<summary><strong>## 9.3 join() — Subquery Correlation ⚠️</strong></summary>

### 9.3.1 Inner Join (Default)
```cql
#event_simpleName=ProcessRollup2
| join(
  subquery={
    #event_simpleName=UserLogon
    | groupBy([User], function=tail(1))
    | select([User, ComputerName, SourceIp])
  },
  field=User,
  include=[ComputerName, SourceIp]
)
```

### 9.3.2 Left Join
```cql
#event_simpleName=ProcessRollup2
| join(subquery={...}, field=User, include=[ComputerName, SourceIp], mode=left)
```

### 9.3.3 Right Join — Use Left Join with Swapped Inputs

**LogScale CQL only supports `inner` and `left` join modes.** There is no `mode=right`. To achieve right join semantics, swap the inputs: put the table you want to preserve as the main query, and use `mode=left`.

```cql
# Right join equivalent: preserve right table, join to left
#event_simpleName=UserLogon
| join(subquery={ #event_simpleName=ProcessRollup2 | groupBy([User], function=tail(1)) }, field=User, include=[ImageFileName, CommandLine], mode=left)
```

**Equivalent left join approach** (swap which side is the main query):
```cql
#event_simpleName=ProcessRollup2
| join(subquery={ #event_simpleName=UserLogon | groupBy([User], function=tail(1)) }, field=User, include=[User], mode=left)
```

> **Reference:** [join() Function](https://library.humio.com/data-analysis/functions-join.html)

---

### 9.3.4 The 200k Row Hard Limit
```cql
// ❌ DANGEROUS: Subquery returns 500k users → SILENTLY TRUNCATES to 200k
#event_simpleName=ProcessRollup2
| join(subquery={ #event_simpleName=UserLogon | groupBy([User], function=tail(1)) }, field=User)

// ✅ SAFE: Use defineTable + match
defineTable(name="recent_users", query={ #event_simpleName=UserLogon | groupBy([User], function=tail(1)) | select([User, ComputerName, SourceIp]) })
#event_simpleName=ProcessRollup2
| match(table="recent_users", field=User, include=[ComputerName, SourceIp], strict=false)
```

- **Hard limit**: 200,000 rows from subquery — **no error, silent truncation**
- **Sequential**: Main query waits for subquery
- **Not for high-cardinality** — use `defineTable()` + `match()` instead

</details>

---

<details>
<summary><strong>## 9.4 selfJoin() / selfJoinFilter() — High-Cardinality Self-Join 🔄</strong></summary>

### 9.4.1 `selfJoinFilter()` — Parent-Child Process Correlation
```cql
#event_simpleName=ProcessRollup2
| selfJoinFilter(
  field=ProcessId,
  where=[
    { #event_simpleName=ProcessRollup2 | ParentProcessId=* },  // Parent events
    { #event_simpleName=ProcessRollup2 | ImageFileName="powershell.exe" }  // Child events
  ],
  include=[ImageFileName, CommandLine, User, ParentProcessId, ComputerName, @timestamp]
)
// Result: child events enriched with parent fields (prefixed with _join_)
```

### 9.4.2 When to Use `selfJoin()`
- **High cardinality**: ProcessId, SessionId, CorrelationId
- **Parent-child**: Process tree analysis
- **Sessionization**: Link events by session ID
- **No 200k limit** (within memory)
- **Filter-first**: Each `where` element is a filter pipeline — reduces data before join

</details>

---

<details>
<summary><strong>## 9.5 Ad-Hoc Tables: defineTable() + match() 📋</strong></summary>

### 9.5.1 `defineTable()` Syntax
```cql
defineTable(
  name="asset_inventory",
  query={
    #repo=assets
    #event_simpleName=AssetInventory
    | select([ip, hostname, owner, department, criticality])
  }
)

// Use in same or different query
#event_simpleName=NetworkConnectIP4
| match(table="asset_inventory", field=RemoteAddressIP4, column="ip", include=[hostname, owner, department], strict=false)
```

### 9.5.2 `match()` Syntax
```cql
// Basic match
match(table="asset_inventory", field=src_ip, column="ip", include=[owner, department])

// Left join (keep unmatched)
match(table="asset_inventory", field=src_ip, column="ip", include=[owner], strict=false)

// Multiple columns from CSV
match(file="indicators.csv", column="ioc", field=FileHash, include=["threat_name", "severity", "tags"])
```

### 9.5.3 Decision Guide: `defineTable()` vs `join()`

| Scenario | Use |
|----------|-----|
| Reference set < 200k, one-time | `join()` OK |
| Reference set > 200k | `defineTable()` + `match()` **required** |
| Reused across queries | `defineTable()` (define once, use many) |
| Multi-cluster views | `defineTable()` + `match()` **only** |
| Static CSV/JSON file | `readFile()` + `match()` or `defineTable()` |
| Need parallel execution | `defineTable()` + `match()` |
| Right join semantics | `join(mode=left)` with swapped inputs |

</details>

---

<details>
<summary><strong>## 9.6 Lookup Files: readFile() + match() 📁</strong></summary>

### 9.6.1 CSV Lookup Files
```cql
// Upload CSV via UI (Files) or API
// File: indicators.csv | Columns: ioc, threat_name, severity, tags, source

#event_simpleName=ProcessRollup2
| match(file="indicators.csv", column="ioc", field=FileHash, include=["threat_name", "severity", "tags"], strict=false)
```

### 9.6.2 Enrichment Patterns
```cql
// IP reputation
match(file="ip_reputation.csv", column="ip", field=src_ip, include=["reputation", "category", "last_seen"])

// User risk scoring
match(file="user_risk.csv", column="user", field=User, include=["risk_score", "watchlist"], strict=false)

// Asset criticality
match(file="assets.csv", column="hostname", field=ComputerName, include=["criticality", "environment", "owner"], strict=false)
```

**Best practice**: Keep lookup files under 1M rows. Update via scheduled automation (API).

</details>

---

<details>
<summary><strong>## 9.7 Correlation Patterns 🎯</strong></summary>

### 9.7.1 Process Tree (Parent-Child)
```cql
#event_simpleName=ProcessRollup2
| ComputerName="WKS01"
| selfJoinFilter(
  field=ProcessId,
  where=[
    { #event_simpleName=ProcessRollup2 | ParentProcessId=* },
    { #event_simpleName=ProcessRollup2 }
  ],
  include=[ImageFileName, CommandLine, User, ParentProcessId, @timestamp]
)
| sort(@timestamp)
| select([@timestamp, ImageFileName, CommandLine, User, ParentProcessId, _join_ImageFileName, _join_CommandLine])
```

### 9.7.2 Session Reconstruction
```cql
defineTable(name="user_sessions", query={
  #event_simpleName=UserLogon
  | select([User, ComputerName, SourceIp, SessionId, @timestamp])
})

#event_simpleName=ProcessRollup2
| match(table="user_sessions", field=[User, ComputerName], column=[User, ComputerName], include=[SessionId, SourceIp], strict=false)
| match(table="user_sessions", field=[User, ComputerName], column=[User, ComputerName], include=[SessionId], strict=false)
```

### 9.7.3 Lateral Movement (SMB/PSExec)
```cql
#event_simpleName=NetworkConnectIP4
| RemotePort=in([445, 135, 139])
| not(cidr(RemoteAddressIP4, subnet=["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]))
| defineTable(name="process_network", query={
  #event_simpleName=ProcessRollup2
  | select([ProcessId, ImageFileName, CommandLine, User, ComputerName])
})
// Requires correlation via ProcessId — use selfJoin if available
```

</details>

---

<details>
<summary><strong>## 9.8 Multi-Cluster Views 🌐</strong></summary>

LogScale **multi-cluster views** allow querying across clusters. `defineTable()` + `match()` works across clusters; `join()` does **not**.

```cql
defineTable(name="global_assets", query={
  #repo=global_assets
  | select([ip, hostname, region])
})

// In any cluster's query
#event_simpleName=NetworkConnectIP4
| match(table="global_assets", field=RemoteAddressIP4, column="ip", include=[hostname, region], strict=false)
```

</details>

---

<details>
<summary><strong>## 9.9 KQL Comparison 🔄</strong></summary>

| KQL | CQL |
|-----|-----|
| `join kind=inner (subquery) on ProcessId` | `join(subquery={...}, field=ProcessId)` |
| `join kind=leftouter ...` | `join(..., mode=left)` |
| `lookup tables` / `externaldata` | `defineTable()` + `match()` / `readFile()` + `match()` |
| `row_window_session()` (advanced) | `selfJoinFilter()` + `partition()` |

</details>

---

<details>
<summary><strong>## 9.10 Common Mistakes ❌</strong></summary>

| Mistake | Problem | Fix |
|---------|---------|-----|
| `join()` on high-cardinality field | 200k silent truncation | `defineTable()` + `match()` |
| `selfJoin()` without `groupBy(entity)` | All entities share one timeline | Wrap in `groupBy([EntityField], function=selfJoinFilter(...))` |
| `match()` with `strict=true` (default) | Drops unmatched events | Use `strict=false` for left-join behavior |
| `join()` in multi-cluster view | Doesn't work | Use `defineTable()` + `match()` |

</details>

---

## Common Detection Patterns (Cross-Platform)

This section documents detection patterns that appear across **CQL**, **YARA-L** and **SPL**. Each pattern shows the CQL form first, then notes how the same logic translates to YARA-L and SPL. Use these as starting points — replace field names, values and thresholds with your own environment's data.

---

### Pattern 1 · Allowlist / Denylist Filtering

Use a maintained lookup file to drop known-good events or flag known-bad ones.

```cql
# Denylist: known-bad IPs (inline for small sets)
not(in(src_ip, values=["10.0.1.10", "10.0.1.11", "10.0.1.12"]))

# Allowlist: reference list of known-good service accounts
match(file="svc_accounts.csv", column="account", field=User, include=["reason"], strict=false)
| reason=*
```

**YARA-L**: `%svc_accounts` reference list with `in %list` / `not($field in %list)`
**SPL**: `lookup svc_accounts.csv account OUTPUT found` + `where isnull(found)`

**When to use**: Small denylists inline; large or frequently-changing lists in a lookup file.

---

### Pattern 2 · IOC Matching (Threat Intelligence)

Match event fields against threat-intel indicators (IPs, domains, file hashes).

```cql
match(file="ioc_feed.csv", column="indicator", field=RemoteAddressIP4, include=["threat_type", "confidence", "source"], strict=false)
| threat_type=*
```

**YARA-L**: `$e.target.ip in %threat_intel_ips` reference list
**SPL**: `lookup ioc_feed.csv indicator AS dest_ip OUTPUT threat_type, confidence`

**When to use**: When you have an external threat-feed file to match against.

---

### Pattern 3 · Time Series Graphs & Charts

Plot event counts over time buckets.

```cql
#event_simpleName=UserLogon
| action="failure"
| timeChart(span=5m, function=count(), series=User, timezone=UTC)
```

**YARA-L**: `match: $user by 5m` with `outcome: $failures = count_distinct(metadata.id)`, chart by `window_start`
**SPL**: `bin _time span=5m | stats count() AS failures BY _time, user`

**When to use**: Dashboards, trend analysis, spotting spikes over time.

---

### Pattern 4 · Threshold / Burst Detection

Fire when N or more events occur within a time window, grouped by a key.

```cql
#event_simpleName=UserLogon
| action="failure"
| groupBy([User], function=[count(as=failures)], limit=10000)
| failures >= 5
```

**YARA-L**: `match: $user over 10m` + `condition: #fail >= 5`
**SPL**: `stats count() AS failures BY user | where failures >= 5`

*Time-bounded SPL:* `bin _time span=10m | stats count() AS failures BY _time, user | where failures >= 5`

**When to use**: Brute force, password spray, rapid repeated actions.

---

### Pattern 5 · Sequence / Correlation (A then B)

Detect event A followed by event B, linked by a shared key within a time window.

```cql
defineTable(name="writes", query={
  #event_simpleName=GCS_ObjectCreate
  | select([bucket_path, user, @timestamp])
})

#event_simpleName=GCS_SetIamPolicy
| match(table="writes", field=bucket_path, column=bucket_path, include=[user, @timestamp], strict=false)
| @timestamp > _join_@timestamp
| @timestamp - _join_@timestamp <= 1800000  # 30 minutes in ms
```

**YARA-L**: Separate event roles (`$write`, `$grant`) + `match: $bucket_path over 30m after $write`
**SPL**: `transaction bucket_path maxspan=30m startswith="..." endswith="..."`

**When to use**: Process chains, write-then-grant, login-then-escalation.

---

### Pattern 6 · Baseline / Anomaly Detection

Compare current activity to a historical baseline.

```cql
#event_simpleName=UserLogon
| timeChart(span=1h, function=count(), series=User)
| streamstats window=7 avg(count) AS baseline_avg
| count > (baseline_avg * 2)
```

**YARA-L**: `metrics.*` functions (e.g., `metrics.auth_attempts_success`) in Search
**SPL**: `eventstats avg(hourly_count) AS baseline_avg BY user | where hourly_count > (baseline_avg * 2)`

**When to use**: Unusual volume, off-hours activity, deviation from a user's normal baseline.

---

### Pattern 7 · Geolocation & IP Intelligence

Enrich IP fields with geo/ASN context and flag unexpected origins.

```cql
#event_simpleName=NetworkConnectIP4
| ipLocation(RemoteAddressIP4)
| not(cidr(RemoteAddressIP4, subnet=["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]))
| Country != "US" and Country != "CA"
```

**YARA-L**: `net.ip_in_range_cidr($e.principal.ip, "10.0.0.0/8")` + reference list of allowed IPs
**SPL**: `lookup geo_ips.csv ip AS dest_ip OUTPUT country, asn` + `cidrmatch()` + `where`

**When to use**: Impossible travel, connections from unexpected countries, unknown ASNs.

---

### Pattern 8 · Process Lineage (Parent-Child Tree)

Trace a process tree: parent launched child.

```cql
#event_simpleName=ProcessRollup2
| selfJoinFilter(
  field=ProcessId,
  where=[
    { #event_simpleName=ProcessRollup2 | ParentProcessId=* },
    { #event_simpleName=ProcessRollup2 }
  ],
  include=[ImageFileName, CommandLine, User, ParentProcessId, @timestamp]
)
| sort(@timestamp)
```

**YARA-L**: Separate event roles (`$parent`, `$child`) linked by PID over a time window
**SPL**: `autoregress process_name AS parent_name | where parent_pid = ProcessId`

**When to use**: Living-off-the-land, process injection, suspicious parent-child pairs.

---

### Pattern 9 · Lateral Movement

Detect an account authenticating to an unusual host.

```cql
#event_simpleName=UserLogon
| action="success"
| defineTable(name="user_host_baseline", query={
  #event_simpleName=UserLogon
  | groupBy([User, ComputerName], function=count())
})
| match(table="user_host_baseline", field=[User, ComputerName], column=[User, ComputerName], strict=false)
| not(_join_User=*)
```

**YARA-L**: `not($host in %user_baseline_hosts[$user])` per-user reference list
**SPL**: `stats values(dest) AS hosts BY user | lookup user_host_baseline.csv user OUTPUT baseline_hosts`

**When to use**: Pass-the-hash, RDP to new server, SSH jump hosts, unusual remote logon.

---

### Pattern 10 · Data Exfiltration

Detect large outbound data transfers.

```cql
#event_simpleName=NetworkConnectIP4
| timeChart(span=1h, function=sum(BytesOut), series=User)
| sum > (baseline_avg * 5)
```

**YARA-L**: `outcome: $outbound_bytes = sum($e.network.sent_bytes)` + threshold condition
**SPL**: `stats sum(bytes_out) AS total_out BY user | where total_out > 10000000`

**When to use**: Large uploads, unusual external destinations, data staging before exfil.

---

### Pattern Selection Guide

| What you want to detect | Best pattern | CQL tool | YARA-L tool | SPL tool |
|---|---|---|---|---|
| Block known-bad / allow known-good | Pattern 1 (List) | `match(file=...)` | `%list`, `in %list` | `lookup`, `inputlookup` |
| Match threat-intel indicators | Pattern 2 (IOC) | `match()` | `%list`, `in %list` | `lookup` |
| Chart counts over time | Pattern 3 (Graph) | `timeChart()` | `match: $k by 5m` | `bin` + `stats` + `timechart` |
| N events in window | Pattern 4 (Threshold) | `groupBy()` + count | `match: $k over 10m` + `#e >= N` | `stats count() BY key` |
| A then B sequence | Pattern 5 (Sequence) | `defineTable()` + `match()` | `match: $k over Xm after $a` | `transaction` |
| Deviate from baseline | Pattern 6 (Baseline) | `streamstats` + `eventstats` | `metrics.*` / `window.*` | `eventstats` + `where` |
| Geo / IP reputation | Pattern 7 (Geo) | `ipLocation()` | `net.ip_in_range_cidr` | `lookup` + `cidrmatch` |
| Process parent-child | Pattern 8 (Lineage) | `selfJoinFilter()` | Separate roles + keys | `autoregress` + `streamstats` |
| Unusual host for user | Pattern 9 (Lateral) | `defineTable()` + `match()` | Reference list per user | `lookup` + `stats values()` |
| Large outbound transfer | Pattern 10 (Exfil) | `timeChart(sum(...))` | `sum()` outcome / `metrics.*` | `stats sum()` + `where` |

**Cross-platform note**: All three platforms support the same detection logic; the syntax differs. Start from the investigation question (what key, what time window, what threshold), then pick the pattern and translate to your platform's syntax.

# Chapter 10 — Falcon Platform Context

**Part:** IV — Detection & Hunting Patterns  
**Type:** Concept

**Why this exists:** Understanding where CQL fits in the broader CrowdStrike Falcon platform helps you write queries that work with your data pipeline, not against it. Knowing how events flow from sensor to repository lets you choose the right log source, time range, and fields for your detection.

**What it is:** The data flow from CrowdStrike Falcon sensors through collectors into LogScale repositories, plus how Fusion correlation rules and the Falcon Data Replicator fit into the picture.

**How to use it:** When writing a CQL query, first identify which repository holds your data (windows, linux, cloud, etc.), then confirm the parser normalizes the fields you need, then write your query against that repository.

**What can go wrong:** Querying the wrong repository returns no results. Using a field that doesn't exist in your parser's schema returns empty values. Understanding the pipeline helps you avoid these mistakes.

---

## 10.1 Sensor to LogScale Data Flow

```
Falcon Sensor/Collector
        │
        ▼
Falcon Cloud / Self-Hosted Ingest
        │
        ▼
LogScale Repository (windows, linux, cloud, etc.)
        │
        ▼
CQL Query (search-time)
```

**Sensor → Collector:** Falcon sensors (Windows, Linux, macOS) send events to CrowdStrike Cloud or a self-hosted collector.

**Collector → LogScale:** Events are parsed and written to LogScale repositories based on event type and customer configuration.

**LogScale → CQL:** You write CQL queries against repositories at search time. The query reads from segment files, not directly from sensors.

---

## 10.2 Falcon Data Replicator (FDR)

FDR replicates Falcon event data from CrowdStrike Cloud into your own LogScale environment. This gives you:

- Local control over data retention
- Ability to combine Falcon data with other LogScale repositories
- Offline analysis without egress costs

**Skepticism:** FDR replication has latency. Data available in CrowdStrike Cloud may not yet be in your LogScale repository. Check replication lag when investigating recent incidents.

---

## 10.3 Fusion Correlation Rules

CrowdStrike Fusion correlates events across sensors and generates detections. CQL queries can:

- Search Fusion detection events in dedicated repositories
- Enrich Fusion detections with additional context from raw event repositories
- Build custom detections that complement Fusion's built-in rules

**Skepticism:** Fusion detections and CQL rules operate independently. A Fusion alert doesn't automatically trigger a CQL rule, and vice versa. Use both layers for defense in depth.

---

## 10.4 Repository Mapping

| Repository | Typical Contents | Common Use Cases |
|------------|-----------------|------------------|
| `windows` | Windows event logs (ProcessRollup2, etc.) | Process execution, authentication, registry changes |
| `linux` | Linux audit logs | Process execution, file access, network connections |
| `cloud` | Cloud audit logs (GCP, AWS, Azure) | Resource creation, IAM changes, storage access |
| `falcon_detection` | Fusion detection events | Reviewing and enriching Fusion alerts |
| `falcon_audit` | Falcon platform audit logs | User access, policy changes, sensor health |

---

# Chapter 11 — Falcon Event Catalog

**Part:** IV — Detection & Hunting Patterns  
**Type:** Reference

**Why this exists:** Knowing which fields exist on each event type is essential for writing CQL. Guessing field names produces queries that compile but return nothing.

**What it is:** A reference of common `event_simpleName` values with their key fields and sample events.

**How to use it:** When writing a detection, first identify the event type(s) you need, then check this catalog for the correct field names.

**What can go wrong:** Field names vary by parser version and CrowdStrike release. Always verify against your actual events before deploying a detection.

---

## 11.1 ProcessRollup2

**Description:** Process execution events from Falcon sensor.

**Key Fields:**
- `ImageFileName` — Full path to the executed image
- `CommandLine` — Full command line
- `ComputerName` — Hostname
- `User` — User account
- `ProcessId` — Process ID
- `ParentProcessId` — Parent process ID
- `ParentImageFileName` — Parent image path
- `CommandLine` — Full command line
- `SHA256HashData` — SHA256 hash of the image

**Sample Event:**
```json
{
  "@timestamp": "2026-09-23T10:15:22Z",
  "#event_simpleName": "ProcessRollup2",
  "ImageFileName": "C:\\Windows\\System32\\powershell.exe",
  "CommandLine": "powershell -enc ABC123",
  "ComputerName": "WKS01",
  "User": "DOMAIN\\admin",
  "ProcessId": 4567,
  "ParentProcessId": 1234,
  "ParentImageFileName": "C:\\Windows\\System32\\services.exe",
  "SHA256HashData": "a1b2c3d4e5f6..."
}
```

---

## 11.2 NetworkConnectIP4

**Description:** Network connection events.

**Key Fields:**
- `RemoteAddressIP4` — Destination IP
- `RemotePort` — Destination port
- `LocalAddressIP4` — Source IP
- `LocalPort` — Source port
- `ComputerName` — Hostname
- `User` — User account
- `ImageFileName` — Process that initiated the connection
- `Protocol` — TCP/UDP

**Sample Event:**
```json
{
  "@timestamp": "2026-09-23T10:15:22Z",
  "#event_simpleName": "NetworkConnectIP4",
  "RemoteAddressIP4": "185.220.101.44",
  "RemotePort": 443,
  "LocalAddressIP4": "10.0.1.50",
  "LocalPort": 49152,
  "ComputerName": "WKS01",
  "User": "DOMAIN\\admin",
  "ImageFileName": "C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe",
  "Protocol": "tcp"
}
```

---

## 11.3 DnsRequest

**Description:** DNS query events.

**Key Fields:**
- `QueryName` — Domain being queried
- `dns_answers[]` — Array of resolved IP addresses
- `ComputerName` — Hostname
- `User` — User account
- `ImageFileName` — Process that initiated the query

**Sample Event:**
```json
{
  "@timestamp": "2026-09-23T10:15:22Z",
  "#event_simpleName": "DnsRequest",
  "QueryName": "malicious.example.com",
  "dns_answers": ["185.220.101.44", "185.220.101.45"],
  "ComputerName": "WKS01",
  "User": "DOMAIN\\admin",
  "ImageFileName": "C:\\Windows\\System32\\svchost.exe"
}
```

---

## 11.4 UserLogon

**Description:** User authentication events.

**Key Fields:**
- `User` — User account
- `ComputerName` — Hostname
- `src_ip` — Source IP address
- `action` — Logon action (success, failure)
- `LogonType` — Windows logon type

**Sample Event:**
```json
{
  "@timestamp": "2026-09-23T10:15:22Z",
  "#event_simpleName": "UserLogon",
  "User": "DOMAIN\\admin",
  "ComputerName": "WKS01",
  "src_ip": "10.0.1.10",
  "action": "success",
  "LogonType": 3
}
```

---

## 11.5 Registry Events (RegistryValueSet, RegistryKeySet)

**Description:** Registry modification events.

**Key Fields:**
- `TargetObject` — Registry key path
- `Details` — Value name and data
- `ComputerName` — Hostname
- `User` — User account
- `ImageFileName` — Process that made the change

**Sample Event:**
```json
{
  "@timestamp": "2026-09-23T10:15:22Z",
  "#event_simpleName": "RegistryValueSet",
  "TargetObject": "HKLM\\Software\\Microsoft\\Windows\\CurrentVersion\\Run",
  "Details": "malicious = C:\\Temp\\evil.exe",
  "ComputerName": "WKS01",
  "User": "DOMAIN\\admin",
  "ImageFileName": "C:\\Windows\\System32\\regedit.exe"
}
```

---

## 11.6 File Events (FileCreate, FileModify)

**Description:** File creation and modification events.

**Key Fields:**
- `TargetFilename` — Full file path
- `ComputerName` — Hostname
- `User` — User account
- `ImageFileName` — Process that created/modified the file
- `SHA256HashData` — File hash

**Sample Event:**
```json
{
  "@timestamp": "2026-09-23T10:15:22Z",
  "#event_simpleName": "FileCreate",
  "TargetFilename": "C:\\Users\\admin\\Downloads\\evil.exe",
  "ComputerName": "WKS01",
  "User": "DOMAIN\\admin",
  "ImageFileName": "C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe",
  "SHA256HashData": "a1b2c3d4e5f6..."
}
```

---

## 11.7 ASEP Events (AutorunsScheduledTask, etc.)

**Description:** Auto-start extensibility point events (scheduled tasks, services, etc.).

**Key Fields:**
- `TargetObject` — Task or service name
- `Details` — Command or path
- `ComputerName` — Hostname
- `User` — User account

**Sample Event:**
```json
{
  "@timestamp": "2026-09-23T10:15:22Z",
  "#event_simpleName": "AutorunsScheduledTask",
  "TargetObject": "\\Microsoft\\Windows\\Update\\ScheduledTask",
  "Details": "C:\\Windows\\System32\\evil.exe",
  "ComputerName": "WKS01",
  "User": "DOMAIN\\admin"
}
```

---

# Chapter 12 — Getting Data In and Parsing

**Part:** IV — Detection & Hunting Patterns  
**Type:** Procedure

**Why this exists:** You can't write CQL against data that hasn't been ingested and parsed correctly. Understanding how data gets into LogScale helps you troubleshoot missing events and choose the right fields.

**What it is:** Ingestion options, parser structure, timestamp handling, field naming conventions, and testing parsers against sample data.

**How to use it:** When a field is missing from your query results, check whether it exists in the raw event and whether the parser extracts it.

**What can go wrong:** Fields not extracted by the parser are unavailable at search time. Timestamps in the wrong format break time-based queries. Case-sensitive field names cause missed matches.

---

## 12.1 Ingestion Options

| Method | Use Case | Pros | Cons |
|--------|----------|------|------|
| Falcon Sensor | Endpoint telemetry | Native CrowdStrike format | Falcon-only data |
| Falcon Data Replicator | Replicate cloud data to local LogScale | Local control, combined search | Replication latency |
| LogScale Collector | General log shipping | Flexible, multiple sources | Requires infrastructure |
| API Ingestion | Custom applications | Programmatic control | Development effort |
| Ingest API | Bulk data loading | High throughput | Requires formatting |

---

## 12.2 Parser Structure

LogScale parsers convert raw event text into structured fields at ingest time:

1. **Parser receives raw event** — Unstructured text from the sensor
2. **Parser applies rules** — Regex, KV parsing, JSON parsing
3. **Parser assigns fields** — `ImageFileName`, `User`, `ComputerName`, etc.
4. **Parser writes to segment file** — Structured fields stored for search-time

**Skepticism:** Parser changes only apply to new events. Historical events retain their original parsing. If you add a new field to the parser, old events won't have it.

---

## 12.3 Timestamp Handling

LogScale uses `@timestamp` as the primary event time. CrowdStrike events may have multiple time fields:

| Field | Description |
|-------|-------------|
| `@timestamp` | Primary event time (used for time-range filtering) |
| `EventTime` | Original event time from the sensor |
| `IngestionTime` | When LogScale received the event |

**Skepticism:** `@timestamp` may differ from the original event time if there's ingestion delay. Use `@timestamp` for time-range filters, `EventTime` for understanding when the activity actually occurred.

---

## 12.4 Field Naming

Falcon LogScale uses CPS (CrowdStrike Parsing Standard) field names:

| CPS Field | Description | Example |
|-----------|-------------|---------|
| `ImageFileName` | Full path to executed image | `C:\Windows\System32\powershell.exe` |
| `CommandLine` | Full command line | `powershell -enc ABC` |
| `ComputerName` | Hostname | `WKS01` |
| `User` | User account | `DOMAIN\admin` |
| `ProcessId` | Process ID | `4567` |
| `ParentProcessId` | Parent process ID | `1234` |
| `SHA256HashData` | SHA256 hash | `a1b2c3d4...` |
| `RemoteAddressIP4` | Destination IP | `185.220.101.44` |
| `RemotePort` | Destination port | `443` |
| `QueryName` | DNS query name | `example.com` |

**Skepticism:** Field names are case-sensitive. `User` ≠ `user`. `ImageFileName` ≠ `imagefilename`.

---

## 12.5 Testing a Parser

```cql
// Test parser against sample data
createEvents([
  "@timestamp=2026-09-23T10:15:22Z, #event_simpleName=ProcessRollup2, ImageFileName=powershell.exe, CommandLine=powershell -enc ABC, ComputerName=WKS01, User=admin"
])
| kvParse()
| table([@timestamp, ImageFileName, CommandLine, ComputerName, User])
```

**Expected output:** One row with parsed fields. If fields are missing, the parser needs adjustment.

---

# Chapter 13 — Alerts and Scheduled Searches

**Part:** IV — Detection & Hunting Patterns  
**Type:** Procedure

**Why this exists:** Writing a CQL query is only half the detection. You need to schedule it, set thresholds, configure alerting, and understand how live vs scheduled queries differ in cost and behavior.

**What it is:** Trigger design, throttling, alert actions, scheduled search limits, and live vs scheduled query differences.

**How to use it:** Write your CQL query, test it against known-bad and known-good data, then schedule it with appropriate triggers and actions.

**What can go wrong:** Scheduled searches consume resources continuously. Poorly designed triggers fire too often (alert fatigue) or too rarely (missed detections). Live queries are expensive for long time ranges.

---

## 13.1 Scheduled vs Live Queries

| Aspect | Scheduled Query | Live Query |
|--------|----------------|------------|
| Execution | Runs on a cron schedule | Runs continuously |
| Cost | Predictable (fixed interval) | Higher (continuous) |
| Use case | Routine detections, reports | Real-time alerting, dashboards |
| Alerting | Yes, with throttling | Yes, immediate |
| Time range | Fixed (e.g., last 1 hour) | Sliding window |

**Skepticism:** Live queries on high-volume repositories can be expensive. Use scheduled queries for routine detections, live queries only for critical real-time alerting.

---

## 13.2 Trigger Design

A trigger defines when a scheduled query creates an alert:

```cql
// Example: 5 or more failures in 10 minutes
#event_simpleName=UserLogon
| action="failure"
| groupBy([User, src_ip], function=count(), limit=10000)
| count >= 5
```

**Trigger Components:**
- **Condition:** The CQL expression that must be true to fire
- **Threshold:** Numeric threshold (count, sum, avg, etc.)
- **Time window:** The period over which to evaluate

**Skepticism:** A trigger that's too sensitive fires on normal activity. A trigger that's too insensitive misses real attacks. Tune based on your environment's baseline.

---

## 13.3 Throttling and Suppression

Throttling prevents alert spam by limiting how often the same alert fires:

| Setting | Description |
|---------|-------------|
| `suppression_window` | Time window during which repeat alerts are suppressed |
| `suppression_key` | Field(s) used to group related alerts |
| `throttle_count` | Maximum alerts per window |

**Skepticism:** Over-aggressive throttling can hide real attacks. Under-aggressive throttling creates alert fatigue. Start conservative, then tune based on observed alert volume.

---

## 13.4 Alert Actions

| Action | Use Case |
|--------|----------|
| `sendemail` | Email notification to analysts |
| `webhook` | Send to SOAR, Slack, PagerDuty |
| `create_ticket` | Create ticket in ITSM system |
| `run_playbook` | Trigger automated response |

**Skepticism:** Alert actions require integration setup. Test alert delivery before relying on it for critical detections.

---

## 13.5 Live vs Scheduled Cost Comparison

| Factor | Live Query | Scheduled Query |
|--------|-----------|-----------------|
| Resource usage | Continuous | Periodic |
| Cost per alert | Higher | Lower |
| Detection latency | Near real-time | Up to schedule interval |
| Best for | Critical real-time detections | Routine detections, reports |

---

# Chapter 14 — Detection Quality

**Part:** IV — Detection & Hunting Patterns  
**Type:** Procedure

**Why this exists:** A detection that fires too often is ignored. A detection that never fires is useless. Detection quality is about balancing sensitivity (catching attacks) with specificity (avoiding false positives).

**What it is:** False-positive tuning, allowlists, testing with `createEvents()`, validating ATT&CK mappings, and Git-based storage of detections.

**How to use it:** Test each detection against known-bad and known-good data. Tune thresholds based on your environment's baseline. Document false positives and adjust.

**What can go wrong:** Untuned detections create alert fatigue. Untested detections fail in production. Undocumented detections become orphaned when the author leaves.

---

## 14.1 False-Positive Tuning

| Technique | When to Use | Example |
|-----------|-------------|---------|
| Allowlist | Known-good IPs, users, hosts | Exclude `10.0.1.10` (admin workstation) |
| Threshold adjustment | Reduce noise from normal activity | Raise threshold from 3 to 5 failures |
| Time window | Account for normal burstiness | Expand from 5m to 15m window |
| Additional field | Require more specific conditions | Add `ImageFileName=powershell.exe` |

**Skepticism:** Each tuning adjustment reduces false positives but may also reduce true positives. Balance carefully.

---

## 14.2 Testing with createEvents()

```cql
// Test brute force detection
createEvents([
  "@timestamp=2026-09-23T10:00:00Z, #event_simpleName=UserLogon, action=failure, User=admin, src_ip=10.0.1.10",
  "@timestamp=2026-09-23T10:00:30Z, #event_simpleName=UserLogon, action=failure, User=admin, src_ip=10.0.1.10",
  "@timestamp=2026-09-23T10:01:00Z, #event_simpleName=UserLogon, action=failure, User=admin, src_ip=10.0.1.10",
  "@timestamp=2026-09-23T10:01:30Z, #event_simpleName=UserLogon, action=failure, User=admin, src_ip=10.0.1.10",
  "@timestamp=2026-09-23T10:02:00Z, #event_simpleName=UserLogon, action=failure, User=admin, src_ip=10.0.1.10"
])
| kvParse()
| action="failure"
| groupBy([User, src_ip], function=count(), limit=10000)
| count >= 5
```

**Expected output:** One row showing `admin` from `10.0.1.10` with count=5 — detection fires correctly.

---

## 14.3 Validating ATT&CK Mappings

| ATT&CK Technique | CQL Detection | Validation |
|-----------------|---------------|------------|
| T1110 Brute Force | `groupBy([User, src_ip], function=count()) \| count >= 5` | Test with 5+ failures from one IP |
| T1059 PowerShell | `ImageFileName=powershell.exe \| CommandLine=*-enc*` | Test with encoded PowerShell |
| T1071 Standard Web Protocol | `RemotePort=443 \| not(cidr(RemoteAddressIP4, ...))` | Test with external HTTPS connections |

**Skepticism:** ATT&CK mappings are guidelines, not guarantees. A technique mapping doesn't mean your detection catches all variants of that technique.

---

## 14.4 Git-Based Detection Storage

Store detections in Git for version control, peer review, and audit:

```
detections/
├── brute_force.cql
├── powershell_encoded.cql
├── lateral_movement.cql
└── README.md
```

**Benefits:**
- Version history for all changes
- Peer review before deployment
- Rollback if a detection causes issues
- Audit trail for compliance

**Skepticism:** Git storage doesn't automatically deploy to LogScale. You still need to copy queries into the detection engine.

---

## 14.5 Detection Quality Checklist

- [ ] Tested with `createEvents()` against known-bad data
- [ ] Tested against known-good data (no false positives)
- [ ] Threshold tuned to environment baseline
- [ ] ATT&CK mapping documented
- [ ] Owner assigned
- [ ] Review schedule established
- [ ] Suppression/throttling configured
- [ ] Alert action configured (email, webhook, etc.)

---


This repository includes synthetic datasets for hands-on validation:

```
labs/
├── data/
│   ├── process_events.json      # Synthetic ProcessRollup2 events
│   ├── network_events.json      # Synthetic NetworkConnectIP4 events
│   ├── auth_events.json         # Synthetic UserLogon/Failed events
│   ├── dns_events.json          # Synthetic DnsRequest events
│   └── lookup_files/
│       ├── indicators.csv       # FileHash, threat_name, severity
│       ├── assets.csv           # ip, hostname, owner, department
│       └── ip_reputation.csv    # ip, reputation, category
├── 01-syntax-fundamentals/
│   └── README.md                # Lab: CQL vs SPL, field assignment, filtering
├── 02-function-practice/
│   └── README.md                # Lab: groupBy, timeChart, ipLocation, match
├── 03-threat-hunting/
│   └── README.md                # Lab: Brute force, beaconing, process chains
└── 04-dashboards/
    └── README.md                # Lab: Widget creation, parameters, sharing
```

**To use labs:**
1. Import `labs/data/*.json` into a test LogScale repository (via API or UI)
2. Import `labs/data/lookup_files/*.csv` via Files UI
3. Run examples from each lab after adjusting repository name
4. Compare result counts and fields
5. Inspect query performance in LogScale UI (Query Jobs)
6. Adapt to your own lab only after validating expected output

---

# Chapter 15 — Cross-Platform Detection Scenarios

**Part:** IV — Detection & Hunting Patterns  
**Type:** Reference

**Why this exists:** The same detection logic can be written in CQL, YARA-L, and SPL. This chapter shows all ten detection patterns side-by-side so you can translate between platforms and understand which tool is best for each scenario.

**What it is:** Ten detection scenarios (allowlist/denylist, IOC matching, time-series charts, threshold/burst, sequence/correlation, baseline/anomaly, geolocation, process lineage, lateral movement, data exfiltration) written in all three query languages against the same sample events.

**How to use it:** Read the scenario, understand the question, then see how each platform expresses it. Use this as a reference when translating detections between platforms.

**What can go wrong:** Each platform has different syntax, function names, and limitations. A direct line-by-line translation may not work — you must adapt to each platform's capabilities and limitations.

---

### Pattern 1 — Allowlist / Denylist Filtering

**Question:** Block known-bad IPs and allow known-good service accounts.

| Platform | Query |
|----------|-------|
| **CQL** | `match(file="denylist.csv", column="ip", field=src_ip, strict=false)` + `not(field=*)` for allowlist |
| **YARA-L** | `re.capture(...)` + `not($ip in %denylist)` |
| **SPL** | `| lookup denylist.csv ip AS src_ip OUTPUT threat_type \| where isnull(threat_type)` |

---

### Pattern 2 — IOC Matching (Threat Intelligence)

**Question:** Match event fields against threat-intel indicators (IPs, domains, file hashes).

| Platform | Query |
|----------|-------|
| **CQL** | `match(file="ioc_feed.csv", column="indicator", field=RemoteAddressIP4, include=["threat_type"], strict=false)` |
| **YARA-L** | `$e.target.ip in %threat_intel_ips` |
| **SPL** | `| lookup ioc_feed.csv indicator AS dest_ip OUTPUT threat_type \| where isnull(threat_type) == false` |

---

### Pattern 3 — Time Series Graphs & Charts

**Question:** Plot event counts over time buckets.

| Platform | Query |
|----------|-------|
| **CQL** | `timeChart(span=5m, function=count(), series=User, timezone=UTC)` |
| **YARA-L** | `match: $user by 5m` + `outcome: $failures = count_distinct(metadata.id)` |
| **SPL** | `bin _time span=5m \| stats count() AS failures BY _time, user` |

---

### Pattern 4 — Threshold / Burst Detection

**Question:** Fire when N events occur within a time window, grouped by a key.

| Platform | Query |
|----------|-------|
| **CQL** | `groupBy([User], function=[count(as=failures)], limit=10000) \| failures >= 5` |
| **YARA-L** | `match: $user over 10m` + `condition: #fail >= 5` |
| **SPL** | `stats count() AS failures BY user \| where failures >= 5` |

---

### Pattern 5 — Sequence / Correlation (A → B)

**Question:** Detect event A followed by event B within a time window, linked by a shared key.

| Platform | Query |
|----------|-------|
| **CQL** | `defineTable()` + `match(table=...)` with timestamp comparison |
| **YARA-L** | Separate event roles (`$write`, `$grant`) + `match: $bucket_path over 30m after $write` |
| **SPL** | `transaction bucket_path maxspan=30m startswith="..." endswith="..."` |

---

### Pattern 6 — Baseline / Anomaly Detection

**Question:** Compare current activity to historical baseline.

| Platform | Query |
|----------|-------|
| **CQL** | `timeChart()` + `streamstats` + `eventstats` |
| **YARA-L** | `metrics.*` functions (e.g., `metrics.auth_attempts_success`) in Search |
| **SPL** | `eventstats avg(hourly_count) AS baseline_avg BY user \| where hourly_count > (baseline_avg * 2)` |

---

### Pattern 7 — Geolocation & IP Intelligence

**Question:** Flag connections from unexpected countries or networks.

| Platform | Query |
|----------|-------|
| **CQL** | `ipLocation(RemoteAddressIP4)` + `not(cidr(...))` |
| **YARA-L** | `net.ip_in_range_cidr($e.principal.ip, "10.0.0.0/8")` + reference list |
| **SPL** | `lookup geo_ips.csv ip AS dest_ip OUTPUT country, asn` + `cidrmatch()` |

---

### Pattern 8 — Process Lineage (Parent-Child)

**Question:** Trace a process tree: parent launched child.

| Platform | Query |
|----------|-------|
| **CQL** | `selfJoinFilter(field=ProcessId, where=[...])` |
| **YARA-L** | Separate event roles (`$parent`, `$child`) linked by PID over time window |
| **SPL** | `autoregress process_name AS parent_name \| where parent_pid = ProcessId` |

---

### Pattern 9 — Lateral Movement

**Question:** Detect account authenticating to unusual host.

| Platform | Query |
|----------|-------|
| **CQL** | `defineTable(name="user_host_baseline", ...)` + `match()` |
| **YARA-L** | `not($host in %user_baseline_hosts[$user])` per-user reference list |
| **SPL** | `stats values(dest) AS hosts BY user` + `lookup user_host_baseline.csv` |

---

### Pattern 10 — Data Exfiltration

**Question:** Detect large outbound data transfers.

| Platform | Query |
|----------|-------|
| **CQL** | `timeChart(span=1h, function=sum(BytesOut), series=User) \| sum > (baseline_avg * 5)` |
| **YARA-L** | `outcome: $outbound_bytes = sum($e.network.sent_bytes)` + threshold condition |
| **SPL** | `stats sum(bytes_out) AS total_out BY user \| where total_out > 10000000` |

---

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 1.0 | 19 November 2026 | Initial release: 14 chapters, function reference, MITRE ATT&CK mapping, common detection patterns, labs structure |
| 1.1 | 13 December 2026 | Fixed CQL example syntax (in() function, field-exists checks), added CONTRIBUTING.md, added labs/ with createEvents()-based examples |
| 1.2 | 13 December 2026 | Added Chapters 10-14: Falcon Platform Context, Falcon Event Catalog, Getting Data In & Parsing, Alerts & Scheduled Searches, Detection Quality; added Chapter 15: Cross-Platform Detection Scenarios |

**Tested on:** Falcon LogScale Cloud / Self-Hosted (latest, as of 13 December 2026)

---

⬆️ [Back to Top](#quick-navigation)

---

*End of CQL Complete Reference v1.1*
