> **Status:** imported · **Source:** repo `ajettesla/Spl` (`spl.md`) · **Last tested:** — · **Applies to:** Splunk Enterprise 9.x / Splunk Cloud, SPL + SPL2

# Splunk SPL + SPL2 — Complete Unified Reference (v3.0)

> Single-file edition. Combines all 15 chapters + Edge/Ingest Processor deep-dive appendix.
> **Research baseline**: 1 November 2026 | **Products**: Splunk Enterprise 9.x / Cloud, Edge Processor, Ingest Processor

---

## Table of Contents

### Part I — Foundations
- [Chapter 1 — Foundations: Events, Fields, Data Model & Search Fundamentals](#chapter-1-foundations-events-fields-data-model-search-fundamentals) — **Concept**

### Part II — Language & Command Taxonomy
- [Chapter 2 — Command Classification Taxonomy](#chapter-2-command-classification-taxonomy) — **Reference**
- [Chapter 3 — SPL vs SPL2 Deep Comparison](#chapter-3-spl-vs-spl2-deep-comparison) — **Reference**

### Part III — Command Reference
- [Chapter 4 — Search Commands Reference & Time-Based Analysis](#chapter-4-search-commands-reference-classified-time-based-analysis) — **Reference**
- [Chapter 8 — Eval and Conversion Functions](#chapter-8-eval-and-conversion-functions-reference) — **Reference**

### Part IV — Detection Patterns & Hunting
- [Chapter 5 — Sequence & Correlation + SOC Detection Patterns](#chapter-5-sequence-correlation-analysis-soc-detection-patterns) — **Worked Example**
- [Chapter 9 — Getting Data In (props, transforms, sourcetypes)](#chapter-9-getting-data-in-props-transforms-sourcetypes) — **Procedure**
- [Chapter 10 — Normalization and Knowledge Objects](#chapter-10-normalization-and-knowledge-objects) — **Procedure**
- [Chapter 11 — Alerting and Scheduling](#chapter-11-alerting-and-scheduling) — **Procedure**
- [Chapter 12 — Detection Operations (ES and Beyond)](#chapter-12-detection-operations-es-and-beyond) — **Procedure**
### Part VI — Performance & Optimization
- [Chapter 7 — Performance, Reference & Cheat Sheets](#chapter-7-performance-reference-cheat-sheets) — **Reference**
- [Chapter 13 — Performance, Reference & Cheat Sheets Additions](#chapter-13-performance-reference-cheat-sheets-additions) — **Reference**
- [Chapter 14 — SPL2 Deep Dive](#chapter-14-spl2-deep-dive-reference) — **Reference**

### Part VII — Practice
- [Chapter 15 — Cross-Platform Detection Scenarios](#chapter-15-cross-platform-detection-scenarios-appendix) — **Reference**
- [Chapter 16 — Practice Exercises](#chapter-16-practice-exercises) — **Practice**

### Appendix
- [Appendix A — SPL2 Edge Processor Deep Dive (official-doc-cited)](#appendix-a-spl2-edge-processor-deep-dive) — **Reference**

---

# Splunk SPL + SPL2 — Complete Reference

## Chapter 1 — Foundations: Events, Fields, Data Model & Search Fundamentals

**Part:** I — Foundations  
**Type:** Concept

> **Research baseline**: 1 November 2026 | **Products**: Splunk Enterprise 9.x / Cloud, Edge Processor, Ingest Processor

---

## 1.1 Why This Chapter Exists

Before writing **SPL** or **SPL2** searches, you must understand **what you are searching**. Most beginners start with syntax:

```spl
# Traditional SPL
index=windows EventCode=4625
| stats count by user

# SPL2
FROM windows
WHERE EventCode=4625
GROUP BY user
SELECT count(), user
```

They learn syntax but don't understand where `index`, `EventCode`, `user`, `_time`, `_raw` come from. That becomes a problem when working with:
- Field extraction (index-time vs search-time)
- Filtering, routing, masking
- `props.conf`, `transforms.conf`, `SEDCMD`, `INGEST_EVAL`
- Heavy Forwarders, Ingest Processor, Edge Processor
- SPL2 pipelines (different behavior from search)

**This chapter gives you the vocabulary for everything that follows.**

---

## 1.2 What Is an Event?

An **event** is a single record representing something that happened at a point in time.

```
┌─────────────────────────────────────────────────────────────┐
│  One Splunk Event                                           │
├─────────────────────────────────────────────────────────────┤
│  _time      = 2026-09-23 10:15:22                          │
│  _raw       = Sep 23 10:15:22 host=DC01 user=admin         │
│              EventCode=4625 LogonType=3                    │
│  host       = DC01                                          │
│  source     = WinEventLog:Security                         │
│  sourcetype = WinEventLog:Security                         │
│  index      = windows                                       │
│  user       = administrator                                 │
│  EventCode  = 4625                                          │
│  LogonType  = 3                                             │
└─────────────────────────────────────────────────────────────┘
```

**Key insight**: An event is not a "row" in a database. It's a semi-structured blob (`_raw`) with metadata fields attached.

---

## 1.3 Where Do Events Come From?

```
Data Source          →  Forwarder  →  Indexer  →  Index
━━━━━━━━━━━━━━━━━━━━━   ━━━━━━━━━━   ━━━━━━━━━   ━━━━━━
Windows Event Logs      UF/HF          │       windows
Linux /var/log          UF/HF          │       linux
Firewall syslog         HF             │       firewall
Cloud APIs              HEC            │       cloud
Custom scripts          Scripted Input │       custom
```

**Critical path**: Data → Parsing (index-time) → Indexing → Search (search-time)

---

## 1.4 What Is an Index?

An **index** is a physical storage bucket for events — like a database partition.

```spl
# Traditional SPL
index=windows

# SPL2 search syntax
search index=windows

# SPL2 FROM syntax
FROM windows
```

Indexes control: data retention, access permissions, performance.

---

## 1.5 SPL vs SPL2: Same Data, Different Syntax

| Task | Traditional SPL | SPL2 (search) | SPL2 (FROM) |
|------|-----------------|---------------|-------------|
| Select index | `index=windows` | `search index=windows` | `FROM windows` |
| Filter | `EventCode=4625` | `search EventCode=4625` | `WHERE EventCode=4625` |
| Pipe | `\| stats count` | `\| stats count()` | `\| stats count()` |

**The data doesn't change.** Only the language does.

---

## 1.6 Internal Fields (`_*` prefix)

Fields prefixed with `_` are Splunk-internal. They exist on every event.

| Field | Meaning | Use Case |
|-------|---------|----------|
| `_raw` | Original unparsed event text | Regex extraction, masking, debugging |
| `_time` | Event timestamp (UNIX epoch) | Time-range filtering, `timechart`, `bin` |
| `_indextime` | When Splunk indexed the event | Ingestion latency: `eval lag=_indextime-_time` |
| `_cd` | Clustered index: bucket ID + offset | `tstats`, `walklex`, troubleshooting |
| `_bkt` | Bucket ID | `tstats`, bucket-level analysis |

> **`_raw` is the source of truth.** All search-time extractions derive from it.

---

## 1.7 Default Fields (Indexed, Automatic)

Splunk automatically adds these to every event at index time.

| Field | Description | Example |
|-------|-------------|---------|
| `index` | Which index stores this event | `windows`, `firewall` |
| `host` | Originating host | `DC01`, `web-01` |
| `source` | Input source (file, port, script) | `/var/log/secure`, `WinEventLog:Security` |
| `sourcetype` | Data format identifier | `linux_secure`, `cisco:asa` |

**Search usage:**
```spl
# SPL
index=windows host=DC01 sourcetype=WinEventLog:Security

# SPL2 FROM
FROM windows
WHERE host="DC01" AND sourcetype="WinEventLog:Security"
```

---

## 1.8 Extracted Fields: Search-Time vs Index-Time

### Index-Time Extraction (rare, expensive)
- Configured in `props.conf` / `transforms.conf` on Heavy Forwarder / Indexer
- Fields written to `tsidx` (inverted index)
- **Use case**: High-cardinality fields needed for `tstats`, sub-second filtering
- **Cost**: Larger index, slower ingestion, no schema flexibility

### Search-Time Extraction (default, recommended)
- Configured in `props.conf` on Search Head / Heavy Forwarder
- Fields extracted at search time from `_raw`
- **Use case**: Almost everything else
- **Benefit**: Flexible, no index bloat, schema-on-read

```
Index-Time:    Raw Event → [INDEXER: props/transforms] → tsidx + _raw
                                                          ↓
Search-Time:                                                    [SEARCH HEAD: props] → fields
```

---

## 1.9 Indexed Fields vs Search-Time Fields

| Aspect | Indexed Field | Search-Time Field |
|--------|---------------|-------------------|
| Storage | In `tsidx` (inverted index) | Not in `tsidx` |
| `tstats` support | ✅ Yes | ❌ No |
| `walklex` visible | ✅ Yes | ❌ No |
| Schema change | Requires re-index | Instant (config reload) |
| Index size impact | Increases | None |
| Ingestion latency | Adds processing | No impact |
| Typical use | `host`, `source`, `sourcetype`, custom high-value fields | `user`, `src_ip`, `CommandLine`, `EventCode` |

**How to check if a field is indexed:**
```spl
| tstats count WHERE index=windows BY <field>
# If it works → indexed
# If error → search-time only
```

---

## 1.10 Field Categories Summary

```
┌────────────────────────────────────────────────────────────────────┐
│                    FIELD ORIGIN TAXONOMY                           │
├──────────────────┬────────────────────┬───────────────────────────┤
│ Category         │ Examples           │ When Available            │
├──────────────────┼────────────────────┼───────────────────────────┤
│ Internal         │ _raw, _time,       │ Always                    │
│                  │ _indextime, _cd    │                           │
├──────────────────┼────────────────────┼───────────────────────────┤
│ Default (indexed)│ index, host,       │ At index time             │
│                  │ source, sourcetype │ (auto)                    │
├──────────────────┼────────────────────┼───────────────────────────┤
│ Custom Indexed   │ CustomField        │ At index time             │
│                  │ (via props.conf)   │ (configured)              │
├──────────────────┼────────────────────┼───────────────────────────┤
│ Search-Time      │ user, src_ip,      │ At search time            │
│ (auto KV)        │ EventCode          │ (auto key=value)          │
├──────────────────┼────────────────────┼───────────────────────────┤
│ Search-Time      │ CustomField        │ At search time            │
│ (regex/REX)      │ (via props/REX)    │ (configured)              │
├──────────────────┼────────────────────┼───────────────────────────┤
│ Calculated       │ lag, is_admin,     │ At search time            │
│ (eval)           │ bytes_per_sec      │ (inline)                  │
└──────────────────┴────────────────────┴───────────────────────────┘
```

---

## 1.11 Ingestion-Time vs Search-Time Processing

**Most important architectural distinction in Splunk.**

### Search-Time Processing (What you do in SPL)
```spl
index=windows EventCode=4625
| stats count BY user
```
- Runs on **already-indexed** data
- Does **not** modify stored events
- Results exist only for this search

### Ingestion-Time Processing (Before indexing)
```
Raw Data → [HF/Indexer: props.conf, transforms.conf, SEDCMD, INGEST_EVAL]
                    ↓
           Modified _raw / routed / dropped
                    ↓
              Written to Index
```
- Modifies **what gets stored**
- Affects **all future searches**
- Configured on Heavy Forwarder or Indexer

### Modern: Edge Processor / Ingest Processor (SPL2 Pipelines)
```
Raw Data → [EP/IP: SPL2 Pipeline] → Destination
```
- SPL2 pipelines (`from $source | ... | into $destination`)
- Filter, mask, route, enrich **before** indexing
- Replaces legacy `props.conf`/`transforms.conf` for new deployments

---

## 1.12 Filtering, Routing, Masking: Three Different Problems

| Problem | Question | Search-Time | Ingestion-Time (EP/IP) |
|---------|----------|-------------|------------------------|
| **Filtering** | Should this event exist in results? | `search EventCode=4625` | `where EventCode=4625` → drops event |
| **Routing** | Where should this event go? | N/A (results only) | `route profile="linux" [into $dest]` |
| **Masking** | Should sensitive data be hidden? | `eval _raw=replace(...)` (results only) | `eval _raw=replace(...)` → stored masked |

**Why this matters**: Beginners confuse these.
- "Drop debug logs" → Ingestion-time `where` (saves license, storage)
- "Hide passwords in dashboards" → Search-time `eval` or field-level masking
- "Windows logs in one index, Linux in another" → Ingestion-time routing (partition)

---

## 1.13 Key Takeaways

1. **Events = `_raw` + metadata fields**. `_raw` is immutable at search time.
2. **Index-time = write path**. Search-time = read path. Different tools.
3. **Default fields** (`index`, `host`, `source`, `sourcetype`) are indexed; use for fast filtering.
4. **Custom fields** are search-time by default. Only index them if `tstats` needs them.
5. **SPL and SPL2 query the same data**. Syntax differs; semantics don't.
6. **Filtering ≠ Routing ≠ Masking**. Know which problem you're solving.

---

## 1.14 Search Fundamentals: Pipeline, `search` vs `where`, SPL2 Syntax

### 1.14.1 The Pipeline Model

Every SPL search is a **pipeline** — commands connected by `|`.

```
INPUT EVENTS → [COMMAND 1] → [COMMAND 2] → [COMMAND 3] → OUTPUT RESULTS
                    │              │              │
                    ▼              ▼              ▼
               filtering      transforming    reporting
```

```spl
index=windows EventCode=4625
| stats count BY user
| sort -count
| head 10
```

Flow:
1. `index=windows EventCode=4625` → Generate events (implicit `search`)
2. `\| stats count BY user` → Transform to summary (1 row per user)
3. `\| sort -count` → Reorder rows
4. `\| head 10` → Limit to 10 rows

---

### 1.14.2 Traditional SPL: Implicit `search`

In traditional SPL, a search starting with field-value pairs **implicitly** runs the `search` command.

```spl
# These are IDENTICAL:
index=windows EventCode=4625
search index=windows EventCode=4625
```

The implicit `search` is a **generating command** — it creates the initial event stream from the index.

**Later in pipeline**, `search` becomes a **filtering command**:
```spl
index=windows
| search EventCode=4625    # Filters the already-retrieved events
```

---

### 1.14.3 SPL2: Explicit `search` and `FROM`

SPL2 requires explicit generating commands.

#### `search` command (SPL-compatible)
```spl2
search index=windows EventCode=4625 earliest=-1h
```

#### `FROM` command (SQL-style, dataset-oriented)
```spl2
FROM windows
WHERE EventCode=4625 AND earliest=-1h
```

**Critical difference**: `FROM` treats the index as a **dataset** with schema awareness. `search` treats it as a keyword filter on `_raw`.

---

### 1.14.4 Three Ways to Write the Same Search

| Style | Syntax | When to Use |
|-------|--------|-------------|
| **Traditional SPL** | `index=windows EventCode=4625 \| stats count BY user` | Quick ad-hoc, muscle memory |
| **SPL2 Pipeline** | `search index=windows EventCode=4625 \| stats count() BY user` | Migrating SPL → SPL2 incrementally |
| **SPL2 Structured** | `FROM windows WHERE EventCode=4625 GROUP BY user SELECT count(), user` | New development, SQL backgrounds, complex queries |

All three produce **identical results** on the same data.

---

## 1.15 `search` Command vs `where` Command: The Critical Difference

**This is the #1 source of confusion. They are not interchangeable.**

### `search` command
- **Language**: Keyword/field search syntax (like Google)
- **Matches**: `_raw` by default, or specific fields
- **Wildcard**: `*` (matches any chars)
- **Use for**: Simple field-value filtering, keyword search

```spl
# Keyword search on _raw
index=windows "failed logon"

# Field-value search
index=windows EventCode=4625 user=admin

# Wildcard
index=windows CommandLine="*powershell*"
```

### `where` command (pipeline) / `WHERE` clause (SPL2 FROM)
- **Language**: Expression evaluation (like programming)
- **Evaluates**: Boolean expression per event
- **Wildcard**: `LIKE` with `%` and `_`, or `match()` for regex
- **Use for**: Field-to-field comparison, math, complex logic

```spl
# Field-to-field comparison (IMPOSSIBLE with search)
index=windows
| where src_ip=dest_ip

# Math
index=network
| where bytes_in > bytes_out * 10

# Complex boolean
index=auth
| where (action="failure" AND attempts>5) OR (user="admin" AND src_ip!="10.0.0.0/8")
```

### Decision Table: `search` vs `where`

| Need | Use |
|------|-----|
| Simple field=value | `search field=value` (or implicit) |
| Keyword in `_raw` | `search "keyword"` |
| Wildcard in field | `search field="prefix*"` |
| Field A = Field B | `where fieldA=fieldB` |
| Arithmetic/comparison | `where field > 100` |
| Complex boolean | `where (A AND B) OR C` |
| Regex match | `where match(field, "regex")` |
| SQL-style pattern | `WHERE field LIKE "prefix%"` |

### `NOT field=value` vs `field!=value` — Critical Distinction

| Expression | Matches Events Where |
|------------|---------------------|
| `NOT user="admin"` | `user` is not "admin" **OR `user` field does not exist** |
| `user!="admin"` | `user` exists **AND** is not "admin" |

```spl
# Find events WITHOUT a user field (e.g., system events)
index=windows NOT user=*

# Find events where user exists but isn't admin
index=windows user!="admin"
```

---

## 1.16 SPL2 Structured Syntax: Clauses in Fixed Order

SPL2 Structured (`FROM ... WHERE ... GROUP BY ... SELECT ...`) has fixed clause order:

```
FROM
  ↓
JOIN
  ↓
WHERE
  ↓
EVAL
  ↓
GROUP BY
  ↓
SELECT
  ↓
HAVING
  ↓
ORDER BY
  ↓
LIMIT
  ↓
OFFSET
```

**You cannot reorder clauses.** Pipeline `|` allows any order.

---

## 1.17 Wildcards: `*` in `search` vs `%`/`_` in `LIKE`

### `search` command (and traditional SPL)
```spl
# * = zero or more characters
CommandLine="*powershell*"
host="DC*"
user="*admin*"
```

### `WHERE` clause / `where` command (expression language)
```spl2
# % = zero or more characters (LIKE)
WHERE CommandLine LIKE "%powershell%"
WHERE host LIKE "DC%"

# _ = exactly one character (LIKE)
WHERE host LIKE "DC0_"

# match() for full regex
WHERE match(CommandLine, "(?i)powershell")
```

**Mnemonic**: `search` uses `*` (glob-style). `WHERE` uses `%`/`_` (SQL-style).

---

## 1.18 Regular Expressions: `regex` vs `match()` vs `rex`

| Command/Function | Purpose | Syntax |
|------------------|---------|--------|
| `regex` (SPL command) | **Filter** events by regex | `\| regex field="pattern"` |
| `match()` (SPL/SPL2 function) | **Evaluate** boolean per event | `where match(field, "pattern")` |
| `rex` (SPL command) | **Extract** fields from text | `\| rex field=_raw "pattern"` |

### Examples

```spl
# FILTER: Keep only events matching pattern
index=windows
| regex CommandLine="(?i)powershell.*-enc"

# EVALUATE: Boolean result for where/if
index=windows
| where match(CommandLine, "(?i)powershell.*-enc")

# EXTRACT: Create new fields
index=windows
| rex field=CommandLine "(?<tool>powershell|pwsh|cscript)"
```

### SPL2: `regex` command not available in `FROM` pipelines
Use `match()` in `WHERE` or `where` command:
```spl2
FROM windows
WHERE match(CommandLine, "(?i)powershell.*-enc")

# Or pipeline style
FROM windows
| where match(CommandLine, "(?i)powershell.*-enc")
```

---

### Basic Patterns: Negation, Regex & Empty Checks — Quick Reference

| Goal | Traditional SPL | SPL2 (FROM) | Notes |
|------|-----------------|-------------|-------|
| Field equals value | `user="admin"` | `WHERE user="admin"` | Exact match |
| Field NOT equals value | `user!="admin"` | `WHERE user!="admin"` | Field exists AND is not value |
| NOT (field equals value) | `NOT user="admin"` | `WHERE NOT user="admin"` | Field is not value OR field missing |
| Field exists | `user=*` | `WHERE isnotnull(user)` | Any non-null value |
| Field missing | `NOT user=*` | `WHERE isnull(user)` | No value at all |
| Regex filter (SPL only) | \| `regex user="(?i)admin"` | N/A | PCRE filter command |
| Regex evaluate | `| where match(user, "(?i)admin")` | `WHERE match(user, "(?i)admin")` | Boolean result |
| Regex NOT match | `| where !match(user, "(?i)admin")` | `WHERE NOT match(user, "(?i)admin")` | Field does NOT match regex |
| Regex NOT filter | `NOT regex user="(?i)admin"` | N/A | Negate regex command filter |
| Field empty string | `user=""` | `WHERE user=""` | Empty text, field exists |

### Negation with regular expressions — exclude a pattern

| Pattern | Meaning | When field is missing |
|---------|---------|----------------------|
| `where !match(field, "pattern")` | Field does NOT match regex (boolean) | Excluded — `match()` returns `false` |
| `NOT regex field="pattern"` | Negate regex command filter | Excluded |
| `where match(field, "pattern")` | Field matches the regex | Excluded |

```spl
# Keep events where CommandLine does NOT contain base64-encoded PowerShell
index=windows
| where !match(CommandLine, "(?i)-enc\s+\w+")

# Same using regex command negation (traditional SPL only)
index=windows
| NOT regex CommandLine="(?i)-enc\s+\w+"

# Keep events where user does NOT look like a service account
index=windows
| where !match(user, "(?i)(svc|service)_")

# Combine: failed logons NOT from known admin IPs
index=windows EventCode=4625
| where !match(src_ip, "^10\.0\.1\.(10|11|12)$")
```

```spl2
FROM windows
WHERE NOT match(CommandLine, "(?i)-enc\s+\w+")

FROM windows
WHERE NOT match(user, "(?i)(svc|service)_")
```

```spl
# Keep events where user exists but is not "admin"
index=windows user!="admin"

# Keep events where user is not "admin" — including events with no user field
index=windows NOT user="admin"

# Keep only events missing the user field (system events, etc.)
index=windows NOT user=*
```

---

## 1.19 Building a Search Step by Step

**Investigation question**: "Which users had failed logons in the last hour?"

```
STEP 1: What data?          → index=windows (or FROM windows)
STEP 2: What events?        → EventCode=4625 (failed logon)
STEP 3: What time range?    → earliest=-1h
STEP 4: What to compute?    → count by user
STEP 5: How to present?     → sort by count desc, top 10
```

```spl
# Traditional SPL
index=windows EventCode=4625 earliest=-1h
| stats count BY user
| sort -count
| head 10

# SPL2 Structured
FROM windows
WHERE EventCode=4625 AND earliest=-1h
GROUP BY user
SELECT user, count() AS count
ORDER BY count DESC
LIMIT 10
```

**Think in questions, not syntax.**

---

## 1.20 Command Classification Primer (Preview)

Every SPL command has a runtime behavior. Knowing the classification tells you: where it runs, memory impact, parallelization, and pipeline ordering.

| Category | Examples | Runs Where | Memory |
|----------|----------|------------|--------|
| **Generating** | `search`, `from`, `inputlookup`, `makeresults` | Indexers/Search Head | — |
| **Distributable Streaming** | `where`, `eval`, `rex`, `fields`, `lookup` (small) | **Indexers** (parallel) | O(1)/event |
| **Centralized Streaming** | `sort`, `head`, `dedup`, `eventstats`, `streamstats` (global) | **Search Head** only | O(n) |
| **Reporting** | `stats`, `chart`, `timechart`, `top`, `rare` | Search Head | O(groups) |
| **Orchestrating** | `join`, `append`, `route`, `thru`, `branch`, `if` | Search Head / Pipeline | Varies |

**Golden Rule**: Filter early (distributed), sort/dedup late (centralized), aggregate last (reporting).

---

## 1.21 SPL2 Compatibility Profiles: Why Syntax Compiles in One Product but Fails in Another

SPL2 is a shared language, but **each Splunk product implements a subset**. A **compatibility profile** is the list of SPL2 features supported by a particular product.

| Product / Feature | Profile |
|-------------------|---------|
| Splunk Search app | `splunkd` |
| Splunk Enterprise/Cloud app development | `splunkd` |
| Edge Processor Search tab | `splunkd` |
| **Edge Processor pipelines** | `edgeProcessor` |
| **Ingest Processor pipelines** | `ingestProcessor` |
| Federated search | `federatedSearch` |

**Why this matters**: A command valid in SPL2 Search (`splunkd`) may be **unsupported in Edge/Ingest Processor pipelines**.

```spl2
# Valid in Search (splunkd)
FROM main
WHERE status=500
| append [ search index=errors ]
| table _time host error_message

# INVALID in Edge Processor (edgeProcessor profile)
# append, join, table are not in the pipeline command set
```

### Edge Processor Profile (`edgeProcessor`)
Current command list: `branch, decrypt, dedup, eval, expand, fields, flatten, from, if, into, lookup, mvexpand, ocsf, rename, replace, rex, route, spath, stats, thru, where`

### Ingest Processor Profile (`ingestProcessor`)
Current command list: `branch, decrypt, eval, expand, fields, flatten, from, if, into, logs_to_metrics, lookup, mvexpand, ocsf, rename, replace, rex, route, spath, stats, thru, where`
- **Key difference**: Includes `logs_to_metrics`; **does NOT include `dedup`** (EP has it)

**Compiler errors are evidence about the profile** — don't override them because general SPL2 Search reference shows similar syntax.

---

## 1.22 Evidence Standard (Required for All Examples)

Every substantial example in this reference follows this standard:

| Requirement | Description |
|-------------|-------------|
| **Product & Version** | Splunk Enterprise 9.x / Cloud, Edge Processor, Ingest Processor |
| **Syntax Family** | Classic SPL or SPL2 (explicitly stated) |
| **SPL2 Compatibility Profile** | `splunkd` (Search), `edgeProcessor`, `ingestProcessor`, `federatedSearch` |
| **Input Example** | Small synthetic event showing relevant fields |
| **Exact Query/Pipeline** | Copy-pasteable SPL/SPL2 |
| **Expected Output** | Table or description of result |
| **Why This Command** | Explanation of classification & intent |
| **Execution/Performance Note** | Where it runs, memory impact, boundary crossing |
| **Official Splunk Reference** | Link to current docs |

**Official documentation is the authority.** Community answers and articles are useful for learning patterns and troubleshooting, but must not override current product documentation.

---

## 1.23 Labs (Hands-On Practice)

This repository includes a synthetic dataset for hands-on validation:

```
labs/
├── data/
│   └── auth_events.csv          # Synthetic auth events (no real data)
├── 01-search-vs-where/          # Lab: when to use each
├── 02-command-execution/        # Lab: Job Inspector evidence
├── 03-statistical-commands/     # Lab: stats vs eventstats vs streamstats
└── 04-spl2-and-pipelines/       # Lab: SPL2 structured vs pipeline vs EP/IP
```

**To use labs:**
1. Import `labs/data/auth_events.csv` into a test Splunk index
2. Run examples after changing the index name
3. Compare result counts and fields
4. Inspect Job Inspector for execution placement
5. Adapt to your own lab only after validating expected output

---

## 1.24 What's Next

- **Chapter 2**: Command Classification Taxonomy — every command categorized by execution behavior
- **Chapter 3**: SPL vs SPL2 Deep Comparison — 40+ syntax mappings, compatibility profiles
- **Chapter 4**: Search Commands Reference — every command with classification badge
- **Chapter 5**: Sequence & Correlation Analysis — detection patterns
- **Chapter 6**: Edge/Ingest Processor Pipeline Design — custom commands
- **Chapter 7**: Performance, Reference & Cheat Sheets
---

# Chapter 2 — Command Classification Taxonomy

**Part:** II — Language & Command Taxonomy  
**Type:** Reference

> **Goal**: Every SPL command has a runtime behavior. Knowing the classification tells you: where it runs, memory impact, parallelization, pipeline ordering, and SPL2 profile compatibility.

---

## 2.1 Why Classification Matters

| Question | Answer Requires Classification |
|----------|-------------------------------|
| Can this command run on indexers? | Distributed streaming vs centralized |
| Will this command kill my search memory? | Non-streaming (reporting) vs streaming |
| Can I put this before `stats`? | Streaming vs reporting |
| Does this work in Edge Processor pipeline? | Pipeline-compatible vs search-only |
| Why is my search slow? | Cardinality, streaming vs non-streaming boundary |

**The classification is not academic — it's operational.**

---

## 2.2 The Complete Taxonomy

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                        SPL COMMAND CLASSIFICATION                            │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│  GENERATING (Dataset Processing)                                            │
│  ├─ Search Generating: search, from, metadata, typeahead                    │
│  ├─ Lookup Generating: inputlookup, inputcsv                                │
│  ├─ REST Generating: rest, savedsearch                                      │
│  └─ Synthetic: makeresults, gentimes, range                                 │
│                                                                              │
│  STREAMING (Event → Event, distributable to indexers)                       │
│  ├─ Filtering: where, search, regex, match, CASE, TERM                     │
│  ├─ Transform: eval, rex, replace, rename, fields, fillnull, filldown      │
│  ├─ Enrichment: lookup (streaming mode)                                    │
│  ├─ Stats (windowed): streamstats, accum, autoregress, delta               │
│  ├─ Structure: mvexpand, expand, flatten, mvcombine, mvfilter              │
│  ├─ Anonymize: anonymize                                                    │
│  └─ Conversion: convert, strcat                                             │
│                                                                              │
│  STREAMING (Centralized - runs on search head only)                         │
│  ├─ Ordering: sort, head, tail, reverse                                    │
│  ├─ Deduplication: dedup                                                   │
│  ├─ Event Stats: eventstats                                                │
│  ├─ Global streamstats: streamstats (window=0, global=t)                   │
│  ├─ Sampling: sample, sampleratio                                          │
│  └─ Transaction: transaction (centralized)                                 │
│                                                                              │
│  REPORTING / NON-STREAMING (Events → Summary, centralized)                 │
│  ├─ Aggregation: stats, chart, timechart, sichart, sirare, sitop           │
│  ├─ Top/rare: top, rare                                                    │
│  ├─ Geospatial: geom, geostats, cluster                                     │
│  ├─ ML: fit, apply, kmeans, anomalydetection                               │
│  └─ Summary: sistats, sichart, sitimechart                                 │
│                                                                              │
│  ORCHESTRATING (Pipeline Control / Multi-dataset)                          │
│  ├─ Subsearch: join, selfjoin, append, appendpipe, appendcols, map         │
│  ├─ Lookup Subsearch: lookup (with subsearch)                              │
│  ├─ Control Flow: if, foreach, foreach                                     │
│  ├─ Pipeline (EP/IP): route, thru, branch                                  │
│  └─ Dataset: union, diff, intersect (SPL2)                                 │
│                                                                              │
│  CUSTOM COMMAND TYPES                                                       │
│  ├─ Generating (no input, produces events)                                 │
│  ├─ Streaming (event in → event out, distributable)                        │
│  ├─ Reporting (events in → summary out, centralized)                       │
│  └─ Distributable vs Centralized (configured in commands.conf)             │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## 2.3 Streaming Commands (Distributable) 🟢

**Definition**: Process one event at a time, output zero or more events. Can run on indexers (map-reduce).

### Characteristics
- ✅ Runs on indexers (parallel)
- ✅ Memory: O(1) per event
- ✅ Can precede `stats`/`chart`/`timechart`
- ✅ Works in Edge/Ingest Processor pipelines

### Commands

| Command | Category | Description |
|---------|----------|-------------|
| `where` | Filtering | Boolean expression per event |
| `search` | Filtering | Keyword/field search syntax |
| `regex` | Filtering | PCRE filter (SPL only) |
| `eval` | Transform | Calculate fields, `replace()`, `if()` |
| `rex` | Transform | Regex field extraction |
| `replace` | Transform | String replacement (via `eval`) |
| `rename` | Transform | Rename fields |
| `fields` | Transform | Keep/remove fields |
| `fillnull` | Transform | Fill missing with default |
| `filldown` | Transform | Fill missing with previous value |
| `lookup` | Enrichment | Streaming mode (small lookup) |
| `streamstats` | Stats | Running calculations (windowed) |
| `accum` | Stats | Running sum |
| `autoregress` | Stats | Previous event values |
| `delta` | Stats | Difference from previous |
| `mvexpand` | Structure | Multivalue → multiple events |
| `expand` | Structure | Array/object → events |
| `flatten` | Structure | Object → fields |
| `mvcombine` | Structure | Combine multivalue fields |
| `mvfilter` | Structure | Filter multivalue with eval |
| `anonymize` | Anonymize | Hash/mask fields |
| `convert` | Conversion | Field type conversion |
| `strcat` | Conversion | Concatenate fields |

---

## 2.4 Streaming Commands (Centralized) 🟡

**Definition**: Stream events but require global view or search-head resources. Cannot run on indexers.

### Characteristics
- ❌ Runs only on search head
- ⚠️ Memory: O(n) where n = events seen so far
- ⚠️ Breaks map-reduce (forces all events to search head)
- ✅ Still event→event (not summarizing)

### Commands

| Command | Why Centralized |
|---------|-----------------|
| `sort` | Needs global ordering |
| `head` / `tail` | Needs global position |
| `reverse` | Needs full result set |
| `dedup` | Needs global seen-set |
| `eventstats` | Adds aggregate to every event |
| `streamstats (window=0, global=t)` | Global running calculation |
| `sample` / `sampleratio` | Global sampling decision |
| `transaction` | Groups events globally |

---

## 2.5 Non-Streaming / Reporting Commands 🔴

**Definition**: Consume all events, produce summary results (fewer rows than input). Always centralized.

### Characteristics
- ❌ Runs only on search head
- ❌ Memory: O(groups) — can explode with high cardinality
- ❌ Output is **summary rows**, not events
- ❌ Cannot be followed by streaming commands (without `eventstats`/`streamstats`)

### Commands

| Command | Output |
|---------|--------|
| `stats` | One row per `BY` group |
| `chart` | Pivot table (rows × columns) |
| `timechart` | Time-series (`_time` + series) |
| `top` / `rare` | Ranked frequency table |
| `sistats` / `sichart` / `sitimechart` | Summary index format |
| `geom` / `geostats` | Geospatial aggregation |
| `cluster` | Event clustering |
| `kmeans` / `anomalydetection` | ML model output |

### The Streaming → Reporting Boundary

```
STREAMING COMMANDS          REPORTING COMMANDS
(event → event)             (events → summary)
        │                           │
        ▼                           ▼
where, eval, rex, ...        stats, chart, timechart
        │                           │
        │        ┌──────────────────┘
        │        ▼
        │  BOUNDARY: After reporting command,
        │  you have summary rows, not events.
        │  Streaming commands won't work as expected.
        ▼
eventstats, streamstats   ← Special: can cross boundary
```

---

## 2.6 Generating Commands (Dataset Processing) 🟣

**Definition**: Create the initial event stream. No input events.

### Search-Generating
| Command | Purpose |
|---------|---------|
| `search` (implicit/explicit) | Query index |
| `from` (SPL2) | Query dataset (index, lookup, datamodel) |
| `metadata` | Index metadata (hosts, sources, sourcetypes) |
| `typeahead` | Search-time typeahead suggestions |

### Lookup-Generating
| Command | Purpose |
|---------|---------|
| `inputlookup` | Load lookup table as events |
| `inputcsv` | Load CSV file as events |

### REST-Generating
| Command | Purpose |
|---------|---------|
| `rest` | Query Splunk REST API |
| `savedsearch` | Run saved search |

### Synthetic
| Command | Purpose |
|---------|---------|
| `makeresults` | Generate test events |
| `gentimes` | Generate time series |
| `range` | Generate number sequence |

---

## 2.7 Orchestrating Commands (Pipeline Control) 🟠

**Definition**: Control flow, combine datasets, or manage pipeline branching.

### Subsearch / Dataset Combination
| Command | Behavior |
|---------|----------|
| `join` | Left join with subsearch (centralized) |
| `selfjoin` | Join events within same search |
| `append` | Concatenate subsearch results |
| `appendpipe` | Append subsearch on current results |
| `appendcols` | Append columns from subsearch |
| `map` | Run subsearch per input event |
| `lookup` (with subsearch) | Dynamic lookup |

### Control Flow (SPL2)
| Command | Purpose |
|---------|---------|
| `if` | Conditional pipeline branches |
| `foreach` | Apply subpipeline per field/value |

### Pipeline Control (Edge/Ingest Processor) 🔵
| Command | Purpose |
|---------|---------|
| `route` | Divert subset to another path |
| `thru` | Copy + continue main path |
| `branch` | Split into multiple independent paths |

### Dataset Operations (SPL2)
| Command | Purpose |
|---------|---------|
| `union` | Combine datasets (UNION ALL) |
| `diff` | Dataset difference |
| `intersect` | Dataset intersection |

---

## 2.8 Custom Command Types ⚪

When building custom commands (Python SDK), you choose a type:

| Type | Input | Output | Runs Where | Use Case |
|------|-------|--------|------------|----------|
| **Generating** | None | Events | Search head | Data source connectors |
| **Streaming** | Events | Events | Indexers (if distributable) | Enrichment, parsing, filtering |
| **Reporting** | Events | Summary | Search head | Custom aggregation, ML |

### Distributable vs Centralized (in `commands.conf`)

```ini
[my_streaming_command]
type = streaming
distributed = true        # Runs on indexers
streaming = true
local = false             # Not search-head only

[my_reporting_command]
type = reporting
distributed = false       # Centralized
local = true
```

**Rule**: If your command maintains global state (dedup, sort, sessionization), it **must** be centralized.

---

## 2.9 Command Classification Reference Table

| Command | Class | Distributed? | Memory | Pipeline OK? | EP/IP Profile |
|---------|-------|--------------|--------|--------------|---------------|
| `search` | Generating | ✅ | — | ✅ | `splunkd` |
| `from` | Generating | ✅ | — | ✅ (EP/IP) | `splunkd` |
| `where` | Streaming | ✅ | O(1) | ✅ | All |
| `eval` | Streaming | ✅ | O(1) | ✅ | All |
| `rex` | Streaming | ✅ | O(1) | ✅ | All |
| `fields` | Streaming | ✅ | O(1) | ✅ | All |
| `rename` | Streaming | ✅ | O(1) | ✅ | All |
| `lookup` | Streaming* | ✅* | O(lookup) | ✅ | `splunkd`, `edgeProcessor`, `ingestProcessor` |
| `streamstats` | Streaming | ✅ | O(window) | ✅ | `splunkd` |
| `eventstats` | Streaming (centralized) | ❌ | O(groups) | ✅ | `splunkd` |
| `sort` | Streaming (centralized) | ❌ | O(n) | ⚠️ | `splunkd` |
| `dedup` | Streaming (centralized) | ❌ | O(unique) | ⚠️ | `splunkd`, `edgeProcessor` |
| `head` | Streaming (centralized) | ❌ | O(n) | ⚠️ | `splunkd` |
| `stats` | Reporting | ❌ | O(groups) | ❌ | All |
| `chart` | Reporting | ❌ | O(groups) | ❌ | `splunkd` |
| `timechart` | Reporting | ❌ | O(groups) | ❌ | `splunkd` |
| `top` | Reporting | ❌ | O(groups) | ❌ | `splunkd` |
| `join` | Orchestrating | ❌ | O(subsearch) | ❌ | `splunkd` |
| `append` | Orchestrating | ❌ | O(subsearch) | ❌ | `splunkd` |
| `route` | Orchestrating | N/A | — | ✅ (EP/IP only) | `edgeProcessor`, `ingestProcessor` |
| `thru` | Orchestrating | N/A | — | ✅ (EP/IP only) | `edgeProcessor`, `ingestProcessor` |
| `branch` | Orchestrating | N/A | — | ✅ (EP/IP only) | `edgeProcessor`, `ingestProcessor` |

* `lookup` is distributed only for small lookups; large lookups force centralized.

---

## 2.10 How Classification Affects Performance

### Distributed Streaming = Fast
```spl
index=windows
| where EventCode=4625          # Runs on indexers
| eval normalized_user=lower(user)  # Runs on indexers
| stats count BY normalized_user   # Runs on indexers (map), then search head (reduce)
```

### Centralized Streaming = Bottleneck
```spl
index=windows
| where EventCode=4625
| sort -_time           # FORCES all events to search head
| head 100
| stats count BY user   # Now runs only on search head
```

### Reporting = Memory Risk
```spl
index=windows
| stats values(CommandLine) BY user   # HIGH CARDINALITY = OOM RISK
```

---

## 2.11 Distributed Streaming vs Centralized Streaming: Decision Guide

```
Need to process every event?
    │
    ├─ YES → Can it work on one event at a time?
    │           │
    │           ├─ YES → Does it need global knowledge (sort, dedup, seen-set)?
    │           │           │
    │           │           ├─ YES → CENTRALIZED STREAMING (sort, dedup, head, eventstats)
    │           │           │
    │           │           └─ NO  → DISTRIBUTED STREAMING (where, eval, rex, streamstats windowed)
    │           │
    │           └─ NO (needs all events) → REPORTING (stats, chart, timechart)
    │
    └─ NO (creates events) → GENERATING (search, from, inputlookup)
```

---

## 2.12 Pipeline Ordering Rules

```
GENERATING
    │
    ▼
DISTRIBUTED STREAMING (filter, transform, enrich)
    │
    ▼
[OPTIONAL] CENTRALIZED STREAMING (sort, dedup, head) — MINIMIZE USE
    │
    ▼
REPORTING (stats, chart, timechart) — BOUNDARY
    │
    ▼
POST-REPORTING STREAMING (eventstats, streamstats on summary) — LIMITED
    │
    ▼
ORCHESTRATING (join, append, route, branch) — END OF PIPELINE
```

**Golden Rule**: Filter early (distributed), sort/dedup late (centralized), aggregate last (reporting).

---

## 2.13 Indexer-to-Search-Head Handoff: Visual Execution Model

### How Distributed Search Actually Works

```
Search head dispatches search
          |
          v
┌─────────────────────────────────────────────────────────────────────┐
│                    INDEXER LAYER (Map Phase)                        │
├─────────────┬─────────────┬─────────────┬───────────────────────────┤
│  Indexer A  │  Indexer B  │  Indexer C  │        ...                │
│     |       │     |       │     |       │                           │
│  search     │  search     │  search     │                           │
│  lookup     │  lookup     │  lookup     │  (distributable streaming)│
│  where      │  where      │  where      │                           │
│  eval       │  eval       │  eval       │                           │
│  fields     │  fields     │  fields     │                           │
│     \       │      \      │      \      │                           │
│      \______|_______\_____|_______\_____|                           │
│                  |                                               │
│          partial results return                                   │
└──────────────────|────────────────────────────────────────────────┘
                   |
                   v
┌─────────────────────────────────────────────────────────────────────┐
│                    SEARCH HEAD LAYER (Reduce Phase)                 │
├─────────────────────────────────────────────────────────────────────┤
│                                                                      │
│  1. Merge partial results from all indexers                        │
│                                                                      │
│  2. Execute centralized commands:                                  │
│     sort, head, dedup, eventstats, streamstats (global),           │
│     transaction, sample, join, append, map                         │
│                                                                      │
│  3. Execute remaining distributable commands (now on SH):          │
│     where, eval, rex, stats, chart, timechart, etc.               │
│                                                                      │
└─────────────────────────────────────────────────────────────────────┘
```

### Practical Example: The Boundary Crossing

```spl
# GOOD: Filter early, centralized late
index=web
| where status=500                    # Distributable - runs on indexers
| eval total=bytes_in+bytes_out       # Distributable - runs on indexers
| stats count BY uri                  # Distributable (map) on indexers
| sort -count                         # CENTRALIZED - forces to SH
| head 10                             # CENTRALIZED - on SH
| table uri count                     # On search head

# BAD: Centralized early wastes distribution
index=web
| sort -_time                         # CENTRALIZED - forces ALL to SH FIRST
| where status=500                    # Now runs on SH (not indexers!)
| head 100
| stats count BY uri
```

The second search brings ALL events to the search head before filtering, wasting network and indexer CPU.

### Job Inspector Evidence

In Job Inspector, look for:
- `dispatch.stream.remote` → work done on indexers
- `dispatch.stream.local` → work done on search head
- `command.search.kv` → key-value extraction time
- `command.search.typer` → event typing time

**Optimization goal**: Maximize `dispatch.stream.remote`, minimize `dispatch.stream.local`.

---

## 2.14 Mode-Dependent Command Classification (Critical)

**Splunk's six categories are NOT mutually exclusive.** A command's classification can depend on its **position, arguments, options, or mode**. Do not memorize one fixed label for every command.

### 2.14.1 `search` — Position Changes Everything

| Position | Classification | Why |
|----------|----------------|-----|
| First command | Generating | Creates event stream from index |
| After pipe (`| search ...`) | Distributable Streaming | Filters existing stream |

```spl
# Generating
search index=web status=500

# Distributable streaming
index=web | search status=500
```

### 2.14.2 `lookup` — `local` Option Changes Classification

| Option | Classification | Why |
|--------|----------------|-----|
| `local=false` (default) | Distributable Streaming | Runs on indexers |
| `local=true` | Orchestrating | Forces lookup to search head |

```spl
# Distributable streaming (default)
index=auth | lookup user_assets user OUTPUT department

# Orchestrating - forces central processing
index=auth | lookup local=true user_assets user OUTPUT department
```

**SPL2 Note**: The `local` and `update` options are **not supported in SPL2**. Always check the command reference for your language/profile.

### 2.14.3 `dedup` — Hybrid, Mode-Dependent

| Mode / Options | Classification |
|----------------|----------------|
| Default (distributed pre-dedup + centralized merge) | Hybrid |
| `sortby` specified | Dataset Processing |
| `keepevents=true` | Dataset Processing |

### 2.14.4 `fillnull` — Field List Changes Behavior

| Options | Classification |
|---------|----------------|
| Field list specified | Distributable Streaming |
| No field list (fill all) | Dataset Processing |

### 2.14.5 `bin` — `span` Changes Behavior

| Options | Classification |
|---------|----------------|
| `span` specified | Streaming |
| No `span` (auto) | Dataset Processing |

### 2.14.6 `join` — Field List Changes Behavior

| Options | Classification |
|---------|----------------|
| Join fields defined | Centralized Streaming |
| No field list | Dataset Processing |

### 2.14.7 `xyseries` — `grouped` Option Changes Behavior

| Option | Classification |
|--------|----------------|
| `grouped=false` (default) | Streaming |
| `grouped=true` | Transforming (Reporting) |

### 2.14.8 `addtotals` — Row vs Column Changes Behavior

| Type | Classification |
|------|----------------|
| Row totals | Distributable Streaming |
| Column totals | Transforming (Reporting) |

### 2.14.9 Why This Matters for Pipeline Design

```
Indexer-side (distributable)          Search-head side (centralized)
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━       ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
where (filtering)                     sort
eval (transform)                      head / tail
rex (extract)                         dedup
fields (project)                      eventstats
lookup (local=false)                  streamstats (global)
fillnull (with fields)                transaction
bin (with span)                       streamstats (window=0)
addtotals (row)                       join (no fields)
```

**Golden Rule**: Put distributable streaming commands BEFORE any centralized command. Once data crosses to the search head, it doesn't go back to indexers.

---

## 2.15 SPL2 Compatibility Profiles: Pipeline Command Availability

Not all commands exist in every SPL2 profile. This affects pipeline design for Edge/Ingest Processor.

| Command | `splunkd` (Search) | `edgeProcessor` | `ingestProcessor` |
|---------|-------------------|-----------------|-------------------|
| `from` (dataset) | ✅ | ❌ (uses `$source`) | ❌ (uses `$source`) |
| `from $source` | ❌ | ✅ | ✅ |
| `into` | ❌ | ✅ | ✅ |
| `route` | ❌ | ✅ | ✅ |
| `thru` | ❌ | ✅ | ✅ |
| `branch` | ❌ | ✅ | ✅ |
| `if` | ✅ | ✅ | ✅ |
| `append` | ✅ | ❌ | ❌ |
| `join` | ✅ | ❌ | ❌ |
| `table` | ✅ | ❌ | ❌ |
| `chart`/`timechart` | ✅ | ❌ | ❌ |
| `dedup` | ✅ | ✅ | ❌ |
| `logs_to_metrics` | ❌ | ❌ | ✅ |
| `stats` | ✅ | ✅ | ✅ |
| `streamstats` | ✅ | ❌ | ❌ |
| `eventstats` | ✅ | ❌ | ❌ |
| `transaction` | ✅ | ❌ | ❌ |
| `lookup` (with `local`) | ✅ | ❌ | ❌ |

**Pipeline-only commands** (EP/IP only): `route`, `thru`, `branch`, `if`, `into`

---

## 2.16 Decision Guide: Which Classification Do I Need?

```
Is this a custom command?
    │
    ├─ YES → Choose type in commands.conf:
    │         Generating / Streaming / Reporting
    │         Set distributed=true/false
    │
    ├─ NO (built-in) → What does it do?
    │
    ├─ Creates events from nothing? → Generating
    │
    ├─ Transforms each event independently?
    │       │
    │       ├─ Can run on indexers? → Distributable Streaming
    │       └─ Needs global view? → Centralized Streaming
    │
    ├─ Collapses events to summary? → Reporting
    │
    ├─ Controls flow / combines datasets? → Orchestrating
    │
    └─ SPL2 pipeline only? → Check profile: edgeProcessor / ingestProcessor
```

---

## 2.17 What's Next

- **Chapter 3**: SPL vs SPL2 Deep Comparison — 40+ syntax mappings, compatibility profiles
- **Chapter 4**: Search Commands Reference — every command with classification badge
- **Chapter 5**: Sequence & Correlation Analysis — `streamstats`, `eventstats`, `autoregress`, `delta`
- **Chapter 6**: Edge/Ingest Processor Pipeline Design — pipeline commands
- **Chapter 7**: Performance, Reference & Cheat Sheets
---

# Chapter 3 — SPL vs SPL2: Deep Comparison

**Part:** II — Language & Command Taxonomy  
> **Goal**: SPL2 is not "new SPL" — it's a dual-syntax language. Understand semantic differences, not just syntax. Includes SPL2 compatibility profiles.

---

## 3.1 Philosophy: Evolution, Not Replacement

```
SPL (Traditional)          SPL2
━━━━━━━━━━━━━━             ━━━━━━
Pipeline-only              Pipeline + Structured clauses
Implicit search            Explicit generating commands
Keyword search syntax      Expression language (WHERE)
Space-separated args       Comma-separated args
No parentheses for funcs   Functions require ()
```

**Both run on the same engine.** SPL2 adds SQL-style structured syntax (`FROM ... WHERE ... GROUP BY ... SELECT ...`) while retaining pipeline syntax (`|`).

---

## 3.2 Generating Commands: `search` vs `FROM`

### Traditional SPL
```spl
index=windows EventCode=4625 earliest=-1h
# Implicit: search index=windows EventCode=4625 earliest=-1h
```

### SPL2 Pipeline Syntax
```spl2
search index=windows EventCode=4625 earliest=-1h
# Explicit search command required
```

### SPL2 Structured Syntax (`FROM`)
```spl2
FROM windows
WHERE EventCode=4625 AND earliest=-1h
```

### Semantic Differences

| Aspect | `search` | `FROM` |
|--------|----------|--------|
| **Data model** | Keyword filter on `_raw` | Dataset with schema |
| **Field existence** | Not required | Validated against dataset |
| **Time modifiers** | `earliest`/`latest` args | `WHERE earliest=...` |
| **Multiple datasets** | Subsearch / `join` | `JOIN` clause |
| **SQL familiarity** | Low | High |

---

## 3.3 Filtering: `search` vs `where` vs `WHERE` Clause

### Traditional SPL
```spl
# Implicit search (generating)
index=windows EventCode=4625

# Explicit search (filtering in pipeline)
index=windows | search EventCode=4625

# where command (expression)
index=windows | where src_ip=dest_ip
```

### SPL2 Pipeline
```spl2
# search command (generating)
search index=windows EventCode=4625

# search command (filtering)
FROM windows | search EventCode=4625

# where command (expression)
FROM windows | where src_ip=dest_ip

# WHERE clause (structured)
FROM windows WHERE src_ip=dest_ip
```

### The Critical Difference: `search` vs `where`/`WHERE`

| Capability | `search` / implicit | `where` / `WHERE` |
|------------|---------------------|-------------------|
| Field = value | ✅ `field=value` | ✅ `field=value` |
| Field ≠ value | ✅ `field!=value` | ✅ `field!=value` |
| Field A = Field B | ❌ | ✅ `fieldA=fieldB` |
| Arithmetic | ❌ | ✅ `bytes > 1000` |
| Function calls | ❌ | ✅ `match(field, "regex")` |
| `IN` list | ✅ `field IN (...)` | ✅ `field IN (...)` |
| Keyword in `_raw` | ✅ `"keyword"` | ❌ (use `match(_raw, "keyword")`) |
| Wildcard | `*` | `LIKE "%"` / `match()` |

### `NOT field=value` vs `field!=value` — Same in Both Languages

| Expression | Matches |
|------------|---------|
| `NOT user="admin"` | No `user` field **OR** `user ≠ "admin"` |
| `user!="admin"` | Has `user` field **AND** `user ≠ "admin"` |

---

## 3.4 Pipeline Syntax: `|` vs Structured Clauses

### Traditional SPL / SPL2 Pipeline
```spl
index=windows EventCode=4625
| eval normalized=lower(user)
| stats count BY normalized
| sort -count
| head 10
```

### SPL2 Structured (Clauses in Fixed Order)
```spl2
FROM windows
WHERE EventCode=4625
EVAL normalized=lower(user)
GROUP BY normalized
SELECT normalized, count() AS count
ORDER BY count DESC
LIMIT 10
```

### Clause Order (Fixed in SPL2 Structured)
```
FROM
  ↓
JOIN
  ↓
WHERE
  ↓
EVAL
  ↓
GROUP BY
  ↓
SELECT
  ↓
HAVING
  ↓
ORDER BY
  ↓
LIMIT
  ↓
OFFSET
```

**You cannot reorder clauses.** Pipeline `|` allows any order.

---

## 3.5 Field Selection: `fields`/`table` vs `SELECT`

### Traditional SPL
```spl
# Keep specific fields (order not guaranteed in output)
| fields _time host user EventCode

# Table: specific order, tabular output
| table _time host user EventCode

# Remove fields
| fields - _raw _indextime
```

### SPL2 Pipeline
```spl2
| fields _time, host, user, EventCode    # Comma required!
| table _time, host, user, EventCode
| fields - _raw, _indextime
```

### SPL2 Structured (`SELECT`)
```spl2
FROM windows
WHERE EventCode=4625
SELECT _time, host, user, EventCode
```

### Key Difference: `SELECT` vs `fields`

| Behavior | `fields` / `table` | `SELECT` |
|----------|-------------------|----------|
| Internal fields (`_time`, `_raw`) | Kept by default | **Excluded** unless listed |
| Field order | `table` yes, `fields` no | Yes |
| Expressions | No | Yes (`SELECT count(), upper(user)`) |
| Renaming | `rename` / `AS` in pipeline | `SELECT field AS alias` |

---

## 3.6 Aggregation: `stats` vs `GROUP BY`/`SELECT`

### Traditional SPL
```spl
index=windows EventCode=4625
| stats count BY user, host
| stats sum(bytes) AS total, avg(bytes) AS avg BY host
```

### SPL2 Pipeline
```spl2
search index=windows EventCode=4625
| stats count() BY user, host
| stats sum(bytes) AS total, avg(bytes) AS avg BY host
```

### SPL2 Structured
```spl2
FROM windows
WHERE EventCode=4625
GROUP BY user, host
SELECT user, host, count() AS count

FROM network
GROUP BY host
SELECT host, sum(bytes) AS total, avg(bytes) AS avg
```

### Differences

| Aspect | SPL `stats` | SPL2 `stats` | SPL2 `GROUP BY` |
|--------|-------------|--------------|-----------------|
| Function parens | Optional: `count` | Required: `count()` | Required: `count()` |
| Multiple aggs | Space-separated | Comma-separated | Comma-separated in `SELECT` |
| `BY` fields | Space-separated | Comma-separated | Comma-separated |
| `AS` alias | `count AS c` | `count() AS c` | `count() AS c` |

---

## 3.7 Sorting: `sort` vs `ORDER BY`

### Traditional SPL / SPL2 Pipeline
```spl
| sort -count           # Descending
| sort +_time           # Ascending
| sort 0 -_time         # 0 = no limit (sort all)
| sort -count, +host    # Multi-field
```

### SPL2 Structured
```spl2
ORDER BY count DESC
ORDER BY _time ASC
ORDER BY count DESC, host ASC
```

### IP-Aware Sorting (SPL2 only)
```spl2
| sort ip(src_ip)       # Numeric IP sort, not lexicographic
ORDER BY ip(src_ip) ASC
```

---

## 3.8 Limiting: `head` vs `LIMIT`/`OFFSET`

### Traditional SPL / SPL2 Pipeline
```spl
| head 10               # First 10
| tail 5                # Last 5
```

### SPL2 Structured
```spl2
LIMIT 10
OFFSET 20 LIMIT 10      # Pagination
```

---

## 3.9 Wildcards: `*` vs `LIKE`/`like()`

### `search` Command (Both SPL/SPL2)
```spl
search CommandLine="*powershell*"
search host="DC*"
```

### `WHERE` Clause / `where` Command
```spl2
WHERE CommandLine LIKE "%powershell%"
WHERE host LIKE "DC%"
WHERE like(CommandLine, "%powershell%")   # Function form
```

### Pattern Mapping

| `search` pattern | `LIKE` pattern | Meaning |
|------------------|----------------|---------|
| `*` | `%` | Zero or more chars |
| (no single-char) | `_` | Exactly one char |
| `prefix*` | `prefix%` | Starts with |
| `*suffix` | `%suffix` | Ends with |
| `*middle*` | `%middle%` | Contains |

---

## 3.10 Regex: `regex` Command vs `match()` Function

### Traditional SPL
```spl
# regex command (filtering)
| regex CommandLine="(?i)powershell.*-enc"

# where + match() (expression)
| where match(CommandLine, "(?i)powershell.*-enc")
```

### SPL2
```spl2
# where command + match()
FROM windows | where match(CommandLine, "(?i)powershell.*-enc")

# WHERE clause + match()
FROM windows WHERE match(CommandLine, "(?i)powershell.*-enc")

# NO regex command in SPL2
```

**SPL2 does not have a `regex` command.** Use `match()` in `where`/`WHERE`.

---

## 3.11 Time Grouping: `bin`/`bucket` vs `span` in `stats`/`GROUP BY`

### Traditional SPL
```spl
index=windows
| bin _time span=10m
| stats count BY _time
```

### SPL2 Pipeline
```spl2
search index=windows
| bin _time span=10m
| stats count() BY _time

# OR: span directly in stats (SPL2 only!)
search index=windows
| stats count() BY _time span=10m
```

### SPL2 Structured
```spl2
FROM windows
GROUP BY span(_time, 10m)
SELECT _time, count() AS count
```

**SPL2 `stats` with `span`** is a major ergonomic improvement — no `bin` needed.

---

## 3.12 Time Series: `timechart` in Both

### Traditional SPL
```spl
index=windows EventCode=4625
| timechart span=1h count BY user
```

### SPL2 Pipeline
```spl2
search index=windows EventCode=4625
| timechart span=1h count() BY user
```

### SPL2 Structured (No Direct Equivalent)
```spl2
# Use stats with span + ORDER BY
FROM windows
WHERE EventCode=4625
GROUP BY span(_time, 1h), user
SELECT _time, user, count() AS count
ORDER BY _time, user
```

---

## 3.13 Streaming Commands: `streamstats`, `eventstats`, `autoregress`, `delta`

### Traditional SPL
```spl
| streamstats count AS seq BY user
| streamstats window=5 current=f avg(bytes) AS moving_avg
| eventstats dc(src_ip) AS uniq_ips BY host
| autoregress src_ip AS prev_ip
| delta _time AS time_diff p=1
```

### SPL2 Pipeline
```spl2
| streamstats count() AS seq BY user
| streamstats window=5 current=false avg(bytes) AS moving_avg
| eventstats dc(src_ip) AS uniq_ips BY host
| autoregress src_ip AS prev_ip
| delta _time AS time_diff p=1
```

### SPL2 Structured
```spl2
# No direct structured equivalent for streaming commands
# Use pipeline syntax after FROM/WHERE
FROM windows
| streamstats count() AS seq BY user
```

**Streaming commands remain pipeline-only in SPL2.**

---

## 3.14 Pipeline-Only Commands: `route`, `thru`, `branch`, `if`

These exist **only in SPL2 Edge/Ingest Processor pipelines**, not in search.

```spl2
$pipeline = | from $source
    | where profile != "debug"
    | route profile="linux" [ | into $linux_dest ]
    | thru [ | into $archive_dest ]
    | branch
        [ | eval env="prod" | into $prod_dest ]
        [ | eval env="dev" | into $dev_dest ]
    ;
```

**No SPL equivalent.** These control data flow in ingestion pipelines.

---

## 3.15 SPL2 in Edge/Ingest Processor vs Search

| Feature | SPL2 Search | SPL2 Pipeline (EP/IP) |
|---------|-------------|----------------------|
| `FROM` dataset | Index, lookup, datamodel | `$source` (partition) |
| `INTO` | Not used | Required: `into $destination` |
| `route`/`thru`/`branch` | ❌ | ✅ |
| `where` drops events | Results only | Drops from pipeline (saves license) |
| `eval _raw=...` | Search results | Modifies stored event |
| `lookup` | Search-time | Ingestion-time enrichment |
| Partition config | Search-time `WHERE` | Builder UI (separate) |

---

## 3.16 SPL2 Compatibility Profiles: Why Syntax Compiles in One Product but Fails in Another

SPL2 is a shared language, but **each Splunk product implements a subset**. A **compatibility profile** is the list of SPL2 features supported by a particular product.

| Product / Feature | Profile |
|-------------------|---------|
| Splunk Search app | `splunkd` |
| Splunk Enterprise/Cloud app development | `splunkd` |
| Edge Processor Search tab | `splunkd` |
| **Edge Processor pipelines** | `edgeProcessor` |
| **Ingest Processor pipelines** | `ingestProcessor` |
| Federated search | `federatedSearch` |

**Official reference**: [SPL2 Compatibility Profiles](https://help.splunk.com/en/splunk-enterprise/search/spl2-search-reference/spl2-compatibility-profiles-and-quick-references/spl2-compatibility-profiles)

### Why This Matters

A command valid in SPL2 Search (`splunkd` profile) may be **unsupported in Edge/Ingest Processor pipelines**.

```spl2
# Valid in Search (splunkd)
FROM main
WHERE status=500
| append [ search index=errors ]
| table _time host error_message

# INVALID in Edge Processor (edgeProcessor profile)
# append, join, table are not in the pipeline command set
```

### Edge Processor Profile (`edgeProcessor`)

Current command list: `branch, decrypt, dedup, eval, expand, fields, flatten, from, if, into, lookup, mvexpand, ocsf, rename, replace, rex, route, spath, stats, thru, where`

**Pipeline skeleton:**
```spl2
$pipeline = | from $source
    | <processing commands>
    | into $destination;
```
- `from $source` subset selected by **pipeline partition** configured in builder
- Destination variable configured in builder
- **Regex uses PCRE2** (not PCRE)

### Ingest Processor Profile (`ingestProcessor`)

Current command list: `branch, decrypt, eval, expand, fields, flatten, from, if, into, logs_to_metrics, lookup, mvexpand, ocsf, rename, replace, rex, route, spath, stats, thru, where`
- **Key difference**: Includes `logs_to_metrics`; **does NOT include `dedup`** (EP has it)

### `splunkd` Profile (Search & App Development)

Much broader command set including: `append`, `join`, `transaction`, `makeresults`, `table`, `chart`, `timechart`, `top`, `rare`, `map`, `foreach`, `localop`, `noop`, `redistribute`, `require`, `xyseries`, `addtotals`, `fieldsummary`, `dbinspect`, `metadata`, `typeahead`, `rest`, `savedsearch`, `inputlookup`, `inputcsv`, `outputlookup`, `collect`, `mcollect`, `meventcollect`, `sendalert`, `runscript`, `script`, `python`, `r`, `apply`, `fit`, `anomalydetection`, `kmeans`, `cluster`, `geom`, `geostats`, `iplocation`, `lookup` (with `local`/`update`), `dedup` (with `sortby`/`keepevents`), `fillnull` (without field list), `bin` (without span), `sort`, `eventstats`, `streamstats`, `autoregress`, `delta`, `accum`, `head`, `tail`, `reverse`, `sample`, `sampleratio`, `where`, `search`, `regex`, `rex`, `spath`, `eval`, `fields`, `rename`, `replace`, `mvcombine`, `mvfilter`, `mvexpand`, `expand`, `flatten`, `anonymize`, `convert`, `strcat`, `makecontinuous`, `filldown`, `rangemap`, `erex`, `regsub`, `typer`, `kvtovc`, `vtojson`, `json`, `xml`, `csv`, `tscollect`, `tsidx`, `walklex`, `gauge`, `marker`, `addinfo`, `addcoltotals`, `eventcount`, `distribtune`

### Example: Same Concept, Different Syntax Context

**Search-time SPL2 (`splunkd` profile):**
```spl2
FROM main
WHERE status = 500
SELECT host, status
```

**Edge Processor Pipeline (`edgeProcessor` profile):**
```spl2
$pipeline = | from $source
    | where status == 500
    | into $destination;
```

The first reads a named search dataset. The second processes a partition-selected ingestion stream.

### Compiler Errors Are Evidence About the Profile

If a command compiles in Search but fails in Edge Processor:

1. Check the command is listed in the target profile
2. Check the argument type expected by that profile
3. Check whether search syntax is available in a pipeline
4. Check whether command form and evaluation-function form differ
5. Check the exact Edge/Ingest Processor release documentation

**Do not override compiler output** merely because a general SPL2 Search reference shows similar syntax.

### Quick Compatibility Reference

| Command | `splunkd` (Search) | `edgeProcessor` | `ingestProcessor` |
|---------|-------------------|-----------------|-------------------|
| `from` (dataset) | ✅ | ❌ (uses `$source`) | ❌ (uses `$source`) |
| `from $source` | ❌ | ✅ | ✅ |
| `into` | ❌ | ✅ | ✅ |
| `route` | ❌ | ✅ | ✅ |
| `thru` | ❌ | ✅ | ✅ |
| `branch` | ❌ | ✅ | ✅ |
| `if` | ✅ | ✅ | ✅ |
| `append` | ✅ | ❌ | ❌ |
| `join` | ✅ | ❌ | ❌ |
| `table` | ✅ | ❌ | ❌ |
| `chart`/`timechart` | ✅ | ❌ | ❌ |
| `dedup` | ✅ | ✅ | ❌ |
| `logs_to_metrics` | ❌ | ❌ | ✅ |
| `stats` | ✅ | ✅ | ✅ |
| `streamstats` | ✅ | ❌ | ❌ |
| `eventstats` | ✅ | ❌ | ❌ |
| `transaction` | ✅ | ❌ | ❌ |
| `lookup` (with `local`) | ✅ | ❌ | ❌ |

---

## 3.17 Migration Decision Table

| You Have | You Want | Approach |
|----------|----------|----------|
| Working SPL searches | Keep working | Don't migrate |
| New detection development | SPL2 structured | Use `FROM/WHERE/GROUP BY/SELECT` |
| SQL-fluent team | SPL2 structured | Lower cognitive load |
| Edge/Ingest Processor | Pipeline SPL2 | Required |
| Complex subsearches (`join`, `map`) | SPL2 | Use `JOIN` clause or pipeline `join` |
| `regex` command | SPL2 | Replace with `match()` in `where`/`WHERE` |
| `sort` + `head` for top-N | SPL2 structured | `ORDER BY ... LIMIT` |

---

## 3.18 What's Next

- **Chapter 4**: Search Commands Reference — every command with classification badge
- **Chapter 5**: Sequence & Correlation Analysis — `streamstats`, `eventstats`, `autoregress`, `delta`
- **Chapter 6**: Edge/Ingest Processor Pipeline Design — pipeline commands
- **Chapter 7**: Performance, Reference & Cheat Sheets
---

# Chapter 4 — Search Commands Reference (Classified) & Time-Based Analysis

**Part:** III — Command Reference  
**Type:** Reference

> **Goal**: Look up any command — see its classification, syntax, and key behaviors instantly. Master time as a first-class dimension with streaming commands.

## 4.1 Classification Badges

| Badge | Meaning |
|-------|---------|
| 🟢 **DIST-STREAM** | Distributed streaming (runs on indexers) |
| 🟡 **CENT-STREAM** | Centralized streaming (search head only) |
| 🔴 **REPORTING** | Non-streaming / reporting (events → summary) |
| 🟣 **GENERATING** | Generating command (creates event stream) |
| 🟠 **ORCHESTRATING** | Pipeline control / multi-dataset |
| 🔵 **PIPELINE-ONLY** | Edge/Ingest Processor pipeline only |
| ⚪ **CUSTOM** | Custom command type |

---

## 4.2 Search Commands Reference (Classified)

### 4.2.1 Generating Commands 🟣

#### `search` / Implicit Search
```
🟣 GENERATING | 🟢 DIST-STREAM (generating phase)
```
**Purpose**: Retrieve events from index  
**Why**: Every pipeline needs a starting event stream; `search`/`from` is that entry point.  
**Skepticism**: Don't use `search` as a filter mid-pipeline when `where` gives boolean expressions; don't run `search index=*` over massive indexes without a time range.
```spl
# Traditional SPL (implicit)
index=windows EventCode=4625

# Explicit
search index=windows EventCode=4625 earliest=-1h
```
**Key**: Implicit at start of traditional SPL pipeline. Keyword syntax on `_raw`.

---

#### `from` (SPL2)
```
🟣 GENERATING | 🟢 DIST-STREAM
```
**Purpose**: Retrieve from dataset (index, lookup, datamodel)  
**Why**: SPL2 structured entry point with explicit dataset schema and field validation.  
**Skepticism**: Requires the dataset to exist; cannot express arbitrary keyword search on `_raw` like `search` can.
```spl2
# Pipeline
search index=windows WHERE EventCode=4625

# Structured
FROM windows WHERE EventCode=4625
FROM main WHERE sourcetype="cisco:asa"
FROM lookup:my_lookup WHERE key="value"
```

---

#### `inputlookup`
```
🟣 GENERATING | 🟢 DIST-STREAM
```
**Purpose**: Load lookup table as events  
**Why**: Brings static reference data (allowlists, denylists, asset inventories) into the pipeline as events.  
**Skepticism**: Large lookup tables (>100k rows) slow the query; use `defineTable()`/`match()` equivalent patterns or filter before joining.
```spl
| inputlookup my_lookup
| inputlookup my_lookup WHERE status="active"
| inputlookup my_lookup MAXRESULTS=10000
```

---

#### `inputcsv`
```
🟣 GENERATING | 🟡 CENT-STREAM (file on search head)
```
**Purpose**: Load CSV file as events  
**Why**: Ad-hoc ingestion of small CSV reference data without creating a lookup definition.  
**Skepticism**: File must exist on the search head; not suitable for production recurring use — use `inputlookup` instead.
```spl
| inputcsv mydata.csv
```

---

#### `makeresults`
```
🟣 GENERATING | 🟡 CENT-STREAM
```
**Purpose**: Generate synthetic events for testing  
**Why**: Create controlled test data without needing real events; useful for validating logic and examples.  
**Skepticism**: Never use in production detection pipelines — it produces synthetic, not real, events.
```spl
| makeresults count=5
| makeresults count=1 data="test"
```

---

#### `metadata` / `typeahead` / `rest` / `savedsearch`
```
🟣 GENERATING | Various
```
**Purpose**: Access index metadata, typeahead suggestions, REST API, and saved searches  
**Why**: Expose Splunk metadata and external API results as event streams for discovery and automation.  
**Skepticism**: `rest` and `savedsearch` are centralized and can be slow; `typeahead` is for interactive UI, not detection pipelines.

---

### 4.2.2 Filtering Commands 🟢

#### `where` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Boolean expression filter per event  
**Why**: Filter events using arbitrary expressions, field-to-field comparisons, and functions like `match()`.  
**Skepticism**: Cannot filter on fields that don't exist on every event without `isnotnull()`; more expensive than simple `field=value` keyword filters.
```spl
# SPL
| where src_ip=dest_ip
| where bytes > 1000000
| where match(CommandLine, "(?i)powershell")
| where user IN ("admin","root","administrator")

# SPL2
| where src_ip=dest_ip
WHERE src_ip=dest_ip
```

---

#### `search` (filtering mode) 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Keyword/field filter in pipeline  
**Why**: Apply additional keyword or field filters after the initial generating command.  
**Skepticism**: Redundant when the generating `search`/`where` already filtered; don't chain multiple `search` filters when `where` with `AND` is clearer.
```spl
index=windows | search EventCode=4625
index=windows | search "failed logon"
index=windows | search CommandLine="*powershell*"
```

---

#### `regex` (SPL only) 🟢
```
🟢 DIST-STREAM
```
**Purpose**: PCRE filter  
**Why**: Filter events using regular expression patterns when keyword/wildcard matching isn't specific enough.  
**Skepticism**: Not available in SPL2. More expensive than literal field=value filters — use only when you need pattern matching.
```spl
| regex CommandLine="(?i)powershell.*-enc"
| regex _raw="error|fail"
```
**Note**: Not available in SPL2. Use `match()` in `where`/`WHERE`.

---

#### `CASE()` / `TERM()` 🟢
```
🟢 DIST-STREAM (search modifiers)
```
**Purpose**: Case-sensitive / indexed-term matching  
**Why**: `CASE()` forces case-sensitive keyword matching; `TERM()` matches a value as a single indexed term (faster than wildcard).  
**Skepticism**: `TERM()` only works on indexed terms — if the value contains characters that aren't indexed separators (like `/` in paths), it won't match.
```spl
search CASE("ERROR")           # Case-sensitive
search TERM(127.0.0.1)         # Match as single indexed term
```

---

### 4.2.3 Streaming Transform Commands 🟢

#### `eval` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Calculate/transform fields  
**Why**: Create derived fields, mask sensitive data, or compute values on the fly without changing stored data.  
**Skepticism**: Runs on every event — expensive on high-volume streams. Complex `eval` expressions (especially regex replacements on `_raw`) can significantly slow searches.
```spl
| eval normalized=lower(user)
| eval is_admin=if(user="admin",1,0)
| eval _raw=replace(_raw, /password=\w+/, "password=****")
| eval total=bytes_in+bytes_out
```

---

#### `rex` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Regex field extraction  
**Why**: Extract structured fields from unstructured `_raw` text using named capture groups.  
**Skepticism**: Runs on every event; complex regex on `_raw` is expensive. Use field=value filters first to reduce event count before `rex`.
```spl
| rex field=_raw "(?<ip>\d+\.\d+\.\d+\.\d+)"
| rex field=CommandLine "(?<tool>powershell|pwsh|cscript)"
| rex mode=sed "s/password=\w+/password=****/g"
```

---

#### `replace` (via `eval`) 🟢
```
🟢 DIST-STREAM
```
**Purpose**: String replacement within `eval`  
**Why**: Mask or normalize field values without changing stored data.  
**Skepticism**: Runs on every event; regex replacement is CPU-intensive. Consider masking at ingest time (SEDCMD/INGEST_EVAL) instead of search time for repeated use.
```spl
| eval _raw=replace(_raw, /CreditCard=\d+/, "CreditCard=XXXX")
| eval message=replace(message, "error", "ERROR")
```

---

#### `rename` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Rename fields for clarity or consistency  
**Why**: Map cryptic source field names to human-readable names for output or downstream use.  
**Skepticism**: Renaming doesn't change data — it only affects display. Downstream commands still reference original names unless you use the new names consistently.
```spl
| rename user AS Account, host AS Endpoint
| rename "field with spaces" AS field_no_spaces
```

---

#### `fields` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Keep or remove fields from events  
**Why**: Reduce memory and network transfer by discarding unused fields early in the pipeline.  
**Skepticism**: Removing `_raw` or `_time` can break downstream commands that need them. `fields -` doesn't prevent the field from being extracted — it only removes it from output.
```spl
| fields _time host user EventCode      # Keep (comma in SPL2)
| fields - _raw _indextime              # Remove
```

---

#### `fillnull` / `filldown` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Replace nulls or propagate last-known values  
**Why**: Make missing values explicit for downstream comparison, or carry a value forward across events.  
**Skepticism**: `fillnull` creates values that didn't exist — downstream `isnull()` checks will no longer distinguish truly missing from filled values. `filldown` assumes the previous event's value is relevant, which may not hold for unrelated events.
```spl
| fillnull value=0 bytes
| fillnull value="unknown" user host
| filldown user host                    # Fill with previous value
```

---

#### `lookup` 🟢*
```
🟢 DIST-STREAM* (small lookups) | 🟡 CENT-STREAM (large lookups)
```
**Purpose**: Enrich events from lookup table  
**Why**: Add contextual fields (reputation, asset owner, user department) from a static lookup table without scanning raw events.  
**Skepticism**: Large lookups force centralized execution (search head only), losing indexer parallelism. `lookup` doesn't filter — it adds fields; use `where` after `lookup` to filter on enriched values.
```spl
| lookup ip_reputation ip AS src_ip OUTPUT reputation, category
| lookup user_assets user OUTPUT department, manager
```
*Large lookups force centralized execution.

---

### 4.2.4 Streaming Stats Commands 🟢

#### `streamstats` 🟢
```
🟢 DIST-STREAM (windowed) | 🟡 CENT-STREAM (window=0 global=t)
```
**Purpose**: Running calculations per event  
**Why**: Compute cumulative counts, averages, or time deltas as events flow through — useful for sequence detection without losing individual events.  
**Skepticism**: `window=0` or `global=t` forces centralized execution (all events to search head). Large windows consume significant memory on the search head.
```spl
# Running count per user
| streamstats count AS seq BY user

# Moving average (5-event window)
| streamstats window=5 current=f avg(bytes) AS moving_avg

# Reset on condition
| streamstats count(eval(action="failure")) AS failures
    reset_after="(action=\"success\")"
    BY user

# SPL2 syntax differences
| streamstats current=false reset before (action="success") count() BY user
```

---

#### `eventstats` 🟡
```
🟡 CENT-STREAM
```
**Purpose**: Aggregate + attach to every event  
**Why**: Compute group-level statistics and attach them to each event for comparison — e.g., flag events above their host's average.  
**Skepticism**: Centralized only — all matching events go to the search head. High-cardinality `BY` fields (e.g., `BY src_ip`) can explode memory.
```spl
# Per-host average bytes
| eventstats avg(bytes) AS host_avg BY host
| where bytes > host_avg          # Events above host average

# Per-user unique IP count
| eventstats dc(src_ip) AS user_uniq_ips BY user
| where user_uniq_ips > 50        # Users with many source IPs
```

---

#### `autoregress` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Copy previous event's field value  
**Why**: Compare the current event to the immediately preceding event — useful for detecting changes in process, user, or IP between consecutive events.  
**Skepticism**: Results depend entirely on event order — always `sort 0 _time` first. With multiple events per timestamp, order is undefined.
```spl
# Previous event's src_ip
| autoregress src_ip AS prev_ip

# 3 events ago
| autoregress bytes p=3 AS bytes_3_ago

# Range: 1 to 3 events ago
| autoregress user p=1-3 AS user_1 user_2 user_3
```

---

#### `delta` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Numeric difference from previous event  
**Why**: Compute time gaps or value changes between consecutive events — useful for detecting rapid successive actions or unusual byte deltas.  
**Skepticism**: Requires sorted events (`sort 0 _time`) for meaningful results. Negative deltas indicate events arrived out of order or counter resets.
```spl
# Time difference between events
| sort 0 _time
| delta _time AS time_gap

# Bytes change
| delta bytes AS byte_delta

# Compare with event 2 back
| delta _time p=2 AS gap_2_events
```

---

#### `accum` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Running sum  
**Why**: Track cumulative totals (bytes, event counts) as events flow — useful for threshold detection on running totals.  
**Skepticism**: Requires sorted events for meaningful totals. Running sums reset on new search jobs — not persistent across searches.
```spl
| accum bytes AS total_bytes
| accum count AS event_number

### `makemv` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Convert a delimited string into a multivalue field  
**Why**: Convert comma-separated or delimiter-separated values into a multivalue field for further processing with `mvexpand`, `mvfilter`, etc.  
**Skepticism**: Creates multivalue fields which can explode event count when followed by `mvexpand`. Use with care.
```spl
| eval tags = "web,prod,critical"
| makemv delim="," tags
```

---

#### `multikv` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Extract key-value pairs from tabular data  
**Why**: Extract structured key-value pairs from unstructured tabular data (e.g., CSV-like output, command output)  
**Skepticism**: Can be expensive on large datasets. Use targeted field extraction when possible.
```spl
| multikv
```

---

#### `multisearch` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Run multiple searches in parallel and combine results  
**Why**: Run multiple independent searches against the same data and combine results into a single output  
**Skepticism**: Resource-intensive — runs multiple searches concurrently. Can overwhelm search head on complex subsearches.
```spl
| multisearch
  [ search index=windows EventCode=4625 | stats count AS fails BY user ]
  [ search index=windows EventCode=4624 | stats count AS successes BY user ]
```

---

#### `timewrap` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Compare values across time periods  
**Why**: Compare current period metrics with previous period (e.g., this week vs last week) for anomaly detection  
**Skepticism**: Requires aligned time buckets. Works best with `timechart` output.
```spl
| timechart span=1h count BY user
| timewrap 1h
```


### `makemv` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Convert a delimited string into a multivalue field  
**Why**: Convert comma-separated or delimiter-separated values into a multivalue field for further processing with `mvexpand`, `mvfilter`, etc.  
**Skepticism**: Creates multivalue fields which can explode event count when followed by `mvexpand`. Use with care.
```spl
| eval tags = "web,prod,critical"
| makemv delim="," tags
```

---

#### `multikv` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Extract key-value pairs from tabular data  
**Why**: Extract structured key-value pairs from unstructured tabular data (e.g., CSV-like output, command output)  
**Skepticism**: Can be expensive on large datasets. Use targeted field extraction when possible.
```spl
| multikv
```

---

#### `multisearch` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Run multiple searches in parallel and combine results  
**Why**: Run multiple independent searches against the same data and combine results into a single output  
**Skepticism**: Resource-intensive — runs multiple searches concurrently. Can overwhelm search head on complex subsearches.
```spl
| multisearch
  [ search index=windows EventCode=4625 | stats count AS fails BY user ]
  [ search index=windows EventCode=4624 | stats count AS successes BY user ]
```

---

#### `timewrap` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Compare values across time periods  
**Why**: Compare current period metrics with previous period (e.g., this week vs last week) for anomaly detection  
**Skepticism**: Requires aligned time buckets. Works best with `timechart` output.
```spl
| timechart span=1h count BY user
| timewrap 1h
```


### `makemv` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Convert a delimited string into a multivalue field  
**Why**: Convert comma-separated or delimiter-separated values into a multivalue field for further processing with `mvexpand`, `mvfilter`, etc.  
**Skepticism**: Creates multivalue fields which can explode event count when followed by `mvexpand`. Use with care.
```spl
| eval tags = "web,prod,critical"
| makemv delim="," tags
```

---

#### `multikv` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Extract key-value pairs from tabular data  
**Why**: Extract structured key-value pairs from unstructured tabular data (e.g., CSV-like output, command output)  
**Skepticism**: Can be expensive on large datasets. Use targeted field extraction when possible.
```spl
| multikv
```

---

#### `multisearch` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Run multiple searches in parallel and combine results  
**Why**: Run multiple independent searches against the same data and combine results into a single output  
**Skepticism**: Resource-intensive — runs multiple searches concurrently. Can overwhelm search head on complex subsearches.
```spl
| multisearch
  [ search index=windows EventCode=4625 | stats count AS fails BY user ]
  [ search index=windows EventCode=4624 | stats count AS successes BY user ]
```

---

#### `timewrap` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Compare values across time periods  
**Why**: Compare current period metrics with previous period (e.g., this week vs last week) for anomaly detection  
**Skepticism**: Requires aligned time buckets. Works best with `timechart` output.
```spl
| timechart span=1h count BY user
| timewrap 1h
```

```

---

### 4.2.5 Centralized Streaming Commands 🟡

#### `sort` 🟡
```
🟡 CENT-STREAM
```
**Purpose**: Order events by field value  
**Why**: Establish deterministic event order before sequence analysis (`streamstats`, `delta`, `transaction`).  
**Skepticism**: Centralized only — all events go to search head. `sort` without `0` limits results (default 10,000), which can truncate your dataset. `sort 0` is expensive on large result sets.
```spl
| sort -count
| sort +_time
| sort 0 -_time          # 0 = no limit
| sort -count, +host
```
**SPL2**: `ORDER BY count DESC, host ASC`

---

#### `head` / `tail` 🟡
```
🟡 CENT-STREAM
```
**Purpose**: Return first or last N results  
**Why**: Quick inspection of recent events or top results after sorting.  
**Skepticism**: `head`/`tail` without prior `sort` returns arbitrary rows. Centralized only — doesn't reduce indexer workload.
```spl
| head 10
| tail 5
```
**SPL2**: `LIMIT 10`, `OFFSET 20 LIMIT 10`

---

#### `reverse` 🟡
```
🟡 CENT-STREAM
```
**Purpose**: Reverse event order  
**Why**: Show most recent events first without computing a sort key.  
**Skepticism**: Centralized only. Equivalent to `sort - _time` but less flexible — can't sort by other fields.
```spl
| reverse
```

---

#### `dedup` 🟡
```
🟡 CENT-STREAM
```
**Purpose**: Remove duplicate events by key  
**Why**: Keep one representative result per key value — useful when the same event appears in multiple sources.  
**Skepticism**: Keeps the first-seen result per key — not necessarily the newest or most complete. Centralized only. Using `dedup` after a join cannot repair inflated sums from many-to-many joins.
```spl
| dedup host
| dedup host, user
| dedup 2 host           # Keep 2 per host
```

---

#### `sample` / `sampleratio` 🟡
```
🟡 CENT-STREAM
```
**Purpose**: Return a random sample of events  
**Why**: Quickly explore data characteristics without processing the full dataset.  
**Skepticism**: Random sampling is not suitable for detection — you can miss the events that matter. Centralized only.
```spl
| sampleratio 0.1        # 10% random sample
| sample 100             # Exact count
```

---

#### `transaction` 🟡
```
🟡 CENT-STREAM
```
**Purpose**: Group events into transactions  
**Why**: Correlate related events into a single transaction with duration, event count, and start/end times — useful for session analysis.  
**Skepticism**: Memory intensive — one of the most expensive commands. Prefer `streamstats` for sequence detection. `maxspan`/`maxpause` misconfiguration can merge unrelated events or split related ones.
```spl
| transaction user maxspan=1h maxpause=5m startswith=eval(action="login") endswith=eval(action="logout")
```
**Warning**: Memory intensive. Prefer `streamstats` for sequence detection.

---

### 4.2.6 Reporting / Non-Streaming Commands 🔴

#### `stats` 🔴
```
🔴 REPORTING
```
**Purpose**: Aggregate events into summary statistics  
**Why**: Compute counts, sums, averages, and distinct counts grouped by fields — the foundation of dashboards and reports.  
**Skepticism**: Centralized only — all events go to search head. `values()`/`list()` on high-cardinality fields can explode memory. Reporting commands cannot be followed by streaming commands.
```spl
| stats count BY user, host
| stats sum(bytes) AS total, avg(bytes) AS avg, dc(src_ip) AS uniq_ips BY host
| stats values(CommandLine) AS cmds BY user   # High cardinality risk!
```

---

#### `chart` 🔴
```
🔴 REPORTING
```
**Purpose**: Pivot table aggregation  
**Why**: Create cross-tabulated summaries (e.g., count by user × host) for table visualizations.  
**Skepticism**: Centralized only. Two-dimensional `BY` clauses with high cardinality on both fields can produce very large result sets.
```spl
| chart count BY user, host      # Pivot table
| chart sum(bytes) BY host, _time span=1h
```

---

#### `timechart` 🔴
```
🔴 REPORTING
```
**Purpose**: Time-series aggregation for charts  
**Why**: Produce evenly-spaced time buckets with counts or sums — the standard for line/area charts.  
**Skepticism**: Centralized only. `span` buckets with no data produce gaps; use `useother=f` and `limit` to control result size on high-cardinality `BY` fields.
```spl
| timechart span=1h count BY user
| timechart span=5m avg(bytes) BY host
| timechart span=1h limit=10 useother=f count BY action
```

---

#### `top` / `rare` 🔴
```
🔴 REPORTING
```
**Purpose**: Show most or least common field values  
**Why**: Quickly identify top talkers, rare user agents, or infrequent processes.  
**Skepticism**: Centralized only. `top`/`rare` on high-cardinality fields can be slow; `rare` is especially expensive as it must scan all values.
```spl
| top limit=10 user
| rare limit=5 host
```

---

#### `sistats` / `sichart` / `sitimechart` 🔴
```
🔴 REPORTING (Summary Index format)
```
**Purpose**: Produce summary-index-compatible output  
**Why**: Generate pre-aggregated statistics for summary indexing — faster re-querying of historical data.  
**Skepticism**: Centralized only. Summary index data loses individual event detail — you can only query what was pre-aggregated.
```spl
| sistats count BY user, host
| collect index=summary
```

---

#### `geom` / `geostats` / `cluster` 🔴
```
🔴 REPORTING
```
**Purpose**: Geospatial and clustering visualizations  
**Why**: Map events by location (`geostats`) or group similar events (`cluster`) for visual analysis.  
**Skepticism**: Centralized only. `cluster` is computationally expensive and not suitable for large datasets or real-time detection.
```spl
| geostats latfield=lat longfield=lon count BY city
| cluster t=0.9
```

---

### 4.2.7 Orchestrating Commands 🟠

#### `join` / `selfjoin` 🟠
```
🟠 ORCHESTRATING | 🟡 CENT-STREAM
```
**Purpose**: Correlate events from two searches  
**Why**: Combine results from a subsearch with the main pipeline on a common field.  
**Skepticism**: Centralized only — subsearch results limited (typically 50k rows, 60 seconds). `join` is one of the slowest commands; prefer `lookup` or `eventstats` when possible.
```spl
| join user [ search index=auth | stats count BY user ]
| selfjoin user
```

---

#### `append` / `appendpipe` / `appendcols` 🟠
```
🟠 ORCHESTRATING | 🟡 CENT-STREAM
```
**Purpose**: Combine results from multiple searches  
**Why**: Append results from a second search, pipeline-computed summaries, or side-by-side columns.  
**Skepticism**: Centralized only. `append` with subsearches is subject to subsearch limits (50k rows, 60 seconds). `appendpipe` runs aggregations on the main results — can be expensive on large result sets.
```spl
| append [ search index=windows EventCode=4624 ]
| appendpipe [ stats count ]
| appendcols [ search index=perf | stats avg(cpu) ]
```

---

#### `map` 🟠
```
🟠 ORCHESTRATING | 🟡 CENT-STREAM
```
**Purpose**: Run a search for each input event  
**Why**: Perform per-event lookups or secondary searches driven by values from the main pipeline.  
**Skepticism**: Extremely expensive — runs one subsearch per input event. `maxsearches` limits the number of subsearches. Avoid on high-cardinality inputs.
```spl
| map search="search index=windows user=$user$ | head 1"
```

---

#### `foreach` 🟠
```
🟠 ORCHESTRATING | SPL2
```
**Purpose**: Apply an expression to each field matching a pattern  
**Why**: Transform multiple fields with the same expression without writing each one individually.  
**Skepticism**: SPL2 only. Can be slow on events with many matching fields. Not available in classic SPL pipeline.
```spl2
| foreach * [ eval <<FIELD>>=upper(<<FIELD>>) ]
```

---

### 4.2.8 Dataset Processing Commands (SPL2)

#### `union` / `diff` / `intersect`
```
🟠 ORCHESTRATING | SPL2
```
**Purpose**: Combine, compare, or find common events across datasets  
**Why**: Set operations on multiple dataset results — useful for finding events present in one source but not another.  
**Skepticism**: SPL2 only. Centralized orchestrating — all inputs must complete before the operation runs. Large datasets can consume significant memory.
```spl2
| union [ FROM windows ], [ FROM linux ]
| diff [ FROM windows ], [ FROM linux ]
| intersect [ FROM windows ], [ FROM linux ]
```

---

### 4.2.9 Structure Commands 🟢

#### `mvexpand` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Expand multivalue fields into separate events  
**Why**: Turn one event with multiple values into one event per value — useful for analyzing each element of a list individually.  
**Skepticism**: Increases event count — one event with 100 values becomes 100 events. Can explode result size on high-cardinality multivalue fields.
```spl
| mvexpand user
| mvexpand mvfield limit=100
```

---

#### `expand` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Expand array fields into separate events  
**Why**: Similar to `mvexpand` but for array-type fields — one event per array element.  
**Skepticism**: Increases event count proportionally to array size. Can explode on large arrays.
```spl
| expand array_field
```

---

#### `flatten` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Flatten nested objects into individual fields  
**Why**: Convert nested JSON-like objects into flat top-level fields for easier filtering and grouping.  
**Skepticism**: Can create many fields from deeply nested objects. Field names may collide if nested objects have same-named keys at different levels.
```spl
| flatten object_field
```

---

#### `mvcombine` / `mvfilter` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Combine or filter multivalue fields  
**Why**: Merge separate events back into multivalue fields, or filter which values remain in a multivalue field.  
**Skepticism**: `mvfilter` with complex regex on multivalue fields can be slow. `mvcombine` requires events to share the same grouping fields.
```spl
| mvcombine delim="," user
| mvfilter match(user, "admin.*")
```

---

### 4.2.10 Lookup & Enrichment Commands

#### `lookup` (see 4.2.3) 🟢/🟡

#### `outputlookup` 🟡
```
🟡 CENT-STREAM
```
**Purpose**: Write results to a lookup table  
**Why**: Persist query results (e.g., asset inventories, IP allowlists) for reuse in future `lookup` operations.  
**Skepticism**: Centralized only. Overwrites the lookup unless `append=true`. Not suitable for high-frequency writes — lookups aren't databases.
```spl
| outputlookup my_lookup
| outputlookup my_lookup append=true
```

---

#### `lookup_editor` / `inputlookup` (see 4.2.1)

---

### 4.2.11 Geospatial Commands 🔴

#### `iplocation` 🟢
```
🟢 DIST-STREAM
```
**Purpose**: Add geographic location to IP fields  
**Why**: Enrich IP addresses with country, city, latitude/longitude for geospatial analysis.  
**Skepticism**: Runs on every event with an IP field. GeoIP database lookups add latency — filter to relevant IPs first.
```spl
| iplocation src_ip
| iplocation dest_ip prefix=dest_
```

---

#### `geom` / `geostats` 🔴
```
🔴 REPORTING
```
**Purpose**: Geospatial aggregation for maps  
**Why**: Aggregate events by geographic location for map visualizations.  
**Skepticism**: Centralized only. `geostats` requires latitude/longitude fields — `iplocation` must run first if starting from IPs.
```spl
| geom geo_countries featureIdField=country
| geostats latfield=lat longfield=lon count BY city
```

---

### 4.2.12 Machine Learning Commands 🔴

#### `fit` / `apply` 🔴
```
🔴 REPORTING
```
**Purpose**: Train and apply machine learning models  
**Why**: Train models on historical data (`fit`) and apply them to new events (`apply`) for anomaly detection or classification.  
**Skepticism**: Centralized only. Model training is resource-intensive; `apply` requires a trained model to exist. Not for real-time detection.
```spl
| fit LogisticRegression target from feature1 feature2 INTO model_v1
| apply model_v1
```

---

#### `kmeans` / `anomalydetection` 🔴
```
🔴 REPORTING
```
**Purpose**: Clustering and anomaly detection  
**Why**: Group similar events (`kmeans`) or flag statistical outliers (`anomalydetection`) for investigation.  
**Skepticism**: Centralized only. Both are computationally expensive and not suitable for large datasets or real-time detection pipelines.
```spl
| kmeans k=3 feature1 feature2
| anomalydetection _time, bytes
```

---

### 4.2.13 Pipeline-Only Commands (Edge/Ingest Processor) 🔵

| Command | Purpose | Why | Skepticism |
|---------|---------|-----|------------|
| `route` | Divert subset to another path | Send matching events to a different destination pipeline. | Only available in Edge/Ingest Processor pipelines — not in search. |
| `thru` | Copy + continue main path | Send a copy to a side path while continuing the main pipeline. | Copies consume additional processing resources. |
| `branch` | Split into independent paths | Send events down multiple independent paths simultaneously. | Each branch runs independently — events in one branch don't affect others. |
| `if` | Conditional processing | Apply different processing based on conditions. | Complex nested `if`/`elseif` chains can be hard to debug. |

```spl2
$pipeline = | from $source
    | where profile != "debug"
    | route profile="linux" [ | into $linux_dest ]
    | thru [ | into $archive_dest ]
    | branch
        [ | into $prod_dest ]
        [ | into $dev_dest ]
    ;
```

---

### 4.2.14 Custom Command Types ⚪

| Type | Generating | Streaming | Reporting |
|------|------------|-----------|-----------|
| **Input** | None | Events | Events |
| **Output** | Events | Events | Summary |
| **Runs on** | Search head | Indexers (if distributed) | Search head |
| **Memory** | O(1) | O(1) per event | O(groups) |
| **Use case** | Data connectors | Enrichment, parsing, filter | Custom agg, ML |

**Why**: Extend Splunk with custom logic when built-in commands aren't enough — for proprietary parsers, enrichment, or custom aggregations.  
**Skepticism**: Custom commands require Python SDK development and `commands.conf` deployment. Reporting custom commands are centralized — they don't distribute to indexers. Distributable streaming commands require careful state management.

```ini
[my_streaming_cmd]
type = streaming
distributed = true
local = false
streaming = true
supports_multivalues = true

[my_reporting_cmd]
type = reporting
distributed = false
local = true
```

---

## 4.3 Quick Lookup Table

| Command | Class | SPL | SPL2 Pipeline | SPL2 Structured | Pipeline (EP/IP) |
|---------|-------|-----|---------------|-----------------|------------------|
| `search` | 🟣 | ✅ | ✅ | ❌ | ✅ |
| `from` | 🟣 | ❌ | ✅ | ✅ | ✅ ($source) |
| `where` | 🟢 | ✅ | ✅ | ✅ (WHERE) | ✅ |
| `eval` | 🟢 | ✅ | ✅ | ✅ (EVAL) | ✅ |
| `rex` | 🟢 | ✅ | ✅ | ❌ | ✅ |
| `fields` | 🟢 | ✅ | ✅ (comma) | ✅ (SELECT) | ✅ |
| `rename` | 🟢 | ✅ | ✅ | ✅ (AS in SELECT) | ✅ |
| `lookup` | 🟢/🟡 | ✅ | ✅ | ❌ | ✅ |
| `streamstats` | 🟢/🟡 | ✅ | ✅ | ❌ | ✅ |
| `eventstats` | 🟡 | ✅ | ✅ | ❌ | ✅ |
| `autoregress` | 🟢 | ✅ | ✅ | ❌ | ✅ |
| `delta` | 🟢 | ✅ | ✅ | ❌ | ✅ |
| `sort` | 🟡 | ✅ | ✅ | ✅ (ORDER BY) | ❌ |
| `head` | 🟡 | ✅ | ✅ | ✅ (LIMIT) | ❌ |
| `dedup` | 🟡 | ✅ | ✅ | ❌ | ✅ |
| `stats` | 🔴 | ✅ | ✅ | ✅ (GROUP BY/SELECT) | ✅ |
| `chart` | 🔴 | ✅ | ✅ | ❌ | ❌ |
| `timechart` | 🔴 | ✅ | ✅ | ❌ | ❌ |
| `join` | 🟠 | ✅ | ✅ | ✅ (JOIN clause) | ❌ |
| `append` | 🟠 | ✅ | ✅ | ❌ | ❌ |
| `route` | 🔵 | ❌ | ❌ | ❌ | ✅ |
| `thru` | 🔵 | ❌ | ❌ | ❌ | ✅ |
| `branch` | 🔵 | ❌ | ❌ | ❌ | ✅ |
| `if` | 🔵 | ❌ | ✅ | ❌ | ✅ |

---

## 4.4 Time-Based Analysis & Streaming Commands

> **Goal**: Master time as a first-class dimension. Understand `streamstats`, `eventstats`, `autoregress`, `delta` for sequence detection.

---

### 4.5 Time as a First-Class Dimension

Time isn't just a filter — it's an analytical dimension.

```
Three time operations:
━━━━━━━━━━━━━━━━━━━━━━━
1. LIMIT time range        → earliest/latest, WHERE earliest=...
2. BUCKET time             → bin/span, timechart
3. COMPUTE over time       → streamstats, eventstats, autoregress, delta
```

---

### 4.6 Search Time Range: `earliest`/`latest` vs `WHERE`

#### Traditional SPL
```spl
index=windows earliest=-1h latest=now
index=windows earliest=-24h@h latest=@h
```

#### SPL2 Pipeline
```spl2
search index=windows earliest=-1h latest=now
```

#### SPL2 Structured
```spl2
FROM windows WHERE earliest=-1h AND latest=now
```

#### Relative Time Syntax
| Specifier | Meaning |
|-----------|---------|
| `-15m` | Last 15 minutes |
| `-1h` | Last hour |
| `-24h` | Last 24 hours |
| `-7d` | Last 7 days |
| `-1h@h` | Last hour, snapped to hour boundary |
| `-1d@d` | Last day, snapped to day boundary |
| `now` | Search start time |

---

### 4.7 Time Bucketing: `bin`/`bucket` vs `span`

#### Traditional SPL
```spl
index=windows
| bin _time span=10m
| stats count BY _time

# bucket is alias
| bucket _time span=1h
```

#### SPL2 Pipeline
```spl2
search index=windows
| bin _time span=10m
| stats count() BY _time

# SPL2 exclusive: span in stats
search index=windows
| stats count() BY _time span=10m
```

#### SPL2 Structured
```spl2
FROM windows
GROUP BY span(_time, 10m)
SELECT _time, count() AS count
```

#### Span Options
| Span | Use Case |
|------|----------|
| `1m` / `5m` / `10m` | High-resolution alerting |
| `1h` | Hourly trending |
| `1d` | Daily reporting |
| `1w` | Weekly patterns |

---

### 4.8 `timechart` Deep Dive

#### Traditional SPL
```spl
index=windows EventCode=4625
| timechart span=1h count BY user

# With options
| timechart span=1h limit=10 useother=f count BY user
| timechart span=1h avg(bytes) BY host
| timechart span=5m dc(src_ip) AS uniq_ips
```

#### SPL2 Pipeline
```spl2
search index=windows EventCode=4625
| timechart span=1h count() BY user
| timechart span=1h limit=10 useother=false count() BY user
```

#### Key Options
| Option | Description |
|--------|-------------|
| `span` | Bucket size (required or auto) |
| `limit` | Top N series (default 10) |
| `useother` | Aggregate rest into `OTHER` (default true) |
| `usenull` | Include null series (default true) |

#### `timechart` vs `stats` + `span`

| Aspect | `timechart` | `stats` + `span` |
|--------|-------------|------------------|
| Output | Time-series (guaranteed `_time` column) | Generic table |
| Visualization | Native chart support | Requires manual chart config |
| Fill gaps | ✅ Fills empty buckets with 0/null | ❌ Only buckets with data |
| Split-by | One field | Multiple fields |

---

### 4.9 `stats` with Time Span (SPL2 Exclusive)

```spl2
# No bin needed!
search index=windows
| stats count() BY _time span=10m

# Multiple aggregations
search index=network
| stats sum(bytes) AS total, dc(src_ip) AS uniq_ips BY _time span=1h, host
```

This is cleaner than `bin` + `stats` and avoids the extra pipeline step.

---

### 4.10 `streamstats`: Running Calculations

**Classification**: 🟢 DIST-STREAM (windowed) | 🟡 CENT-STREAM (global)

#### Core Concept
```
stats:        Events → [AGGREGATE] → Summary (fewer rows)
streamstats:  Events → [RUNNING]   → Events + running state (same rows)
```

#### Basic Syntax
```spl
# Running count per user
| streamstats count AS seq BY user

# Running sum
| streamstats sum(bytes) AS running_total BY host

# Multiple aggregations
| streamstats count AS events, sum(bytes) AS total, avg(bytes) AS avg BY user
```

#### Window Options

| Option | Description | Example |
|--------|-------------|---------|
| `window=N` | Last N events | `window=10` |
| `current=t/f` | Include current event | `current=false` |
| `time_window=X` | Time-based window | `time_window=5m` |
| `global=t/f` | Shared vs per-BY window | `global=false` |
| `reset_before` | Reset before matching event | `reset_before="(action=\"success\")"` |
| `reset_after` | Reset after matching event | `reset_after="(action=\"success\")"` |
| `reset_on_change` | Reset when BY field changes | `reset_on_change=t` |

#### Window vs Time Window Decision

| Need | Use |
|------|-----|
| "Last 5 events" | `window=5` |
| "Last 5 minutes" | `time_window=5m` |
| "Last 5 events within 5 minutes" | `window=5 time_window=5m` |

#### SPL2 Syntax Differences

```spl2
# SPL: reset_before="(action=\"success\")"
# SPL2: reset before (action="success")

| streamstats count() AS failures
    reset after (action="success")
    window=10
    current=false
    BY user
```

### Classic SPL Options Not in SPL2
- `allnum` — numeric safety
- `global` — merged into `reset` logic
- `time_window` — not yet in SPL2 `streamstats`

---

### 4.11 `eventstats`: Aggregate Without Losing Events

**Classification**: 🟡 CENT-STREAM

#### Purpose
Add aggregate columns to **every event** without collapsing.

```spl
# Per-host average bytes
| eventstats avg(bytes) AS host_avg BY host
| where bytes > host_avg          # Events above host average

# Per-user unique IP count
| eventstats dc(src_ip) AS user_uniq_ips BY user
| where user_uniq_ips > 50        # Users with many source IPs
```

#### `stats` vs `eventstats` vs `streamstats`

| Command | Output Rows | Use For |
|---------|-------------|---------|
| `stats` | 1 per group | Final summaries |
| `eventstats` | Same as input | Compare event to group aggregate |
| `streamstats` | Same as input | Running/sequential calculations |

---

### 4.12 `autoregress`: Previous Event Values

**Classification**: 🟢 DIST-STREAM

#### Purpose
Copy field value from previous event(s) into current event.

```spl
# Previous event's src_ip
| autoregress src_ip AS prev_ip

# 3 events ago
| autoregress bytes p=3 AS bytes_3_ago

# Range: 1 to 3 events ago
| autoregress user p=1-3 AS user_1 user_2 user_3
```

#### Common Pattern: Detect Changes
```spl
| sort 0 _time
| autoregress src_ip AS prev_ip
| eval ip_changed=if(src_ip!=prev_ip, 1, 0)
| where ip_changed=1
```

---

### 4.13 `delta`: Change Between Events

**Classification**: 🟢 DIST-STREAM

#### Purpose
Numeric difference between current and previous event.

```spl
# Time difference between events
| sort 0 _time
| delta _time AS time_gap

# Bytes change
| delta bytes AS byte_delta

# Compare with event 2 back
| delta _time p=2 AS gap_2_events
```

#### Sign Convention
```
delta = current_value - previous_value (in search order)
```
- Ascending `_time`: positive = increasing
- Descending `_time`: positive = decreasing

---

### 4.14 `accum`: Simple Running Sum

**Classification**: 🟢 DIST-STREAM

```spl
| accum bytes AS total_bytes
| accum count AS event_number
```
Simpler than `streamstats sum()` for single-field running totals.

---

### 4.15 Time Windows: `time_window` vs `window`

#### Event Count Window (`window`)
```spl
| streamstats window=10 count AS events_last_10
```
**Use when**: "N events" is the rule (e.g., "5 failed logons")

#### Time Window (`time_window`) — Classic SPL Only
```spl
| streamstats time_window=5m count AS events_last_5min
```
**Use when**: "N minutes" is the rule (e.g., "5 failures in 5 minutes")

#### Combined
```spl
| streamstats window=100 time_window=5m count AS events
# At most 100 events, within 5 minutes
```

#### Ordering Requirement for `time_window`
```spl
# MUST sort by _time first!
| sort 0 _time
| streamstats time_window=5m count AS recent_failures
```

---

### 4.16 Reset Logic: `reset_before`, `reset_after`, `reset_on_change`

#### `reset_before` — Reset BEFORE Current Event
```spl
# Count failures, reset when success occurs
# Success event starts fresh count
| streamstats count(eval(action="failure")) AS failures
    reset_before="(action=\"success\")"
    BY user
```
Result: Success event has `failures=0`.

#### `reset_after` — Reset AFTER Current Event
```spl
# Count failures, reset after success
# Success event carries the failure count
| streamstats count(eval(action="failure")) AS failures
    reset_after="(action=\"success\")"
    BY user
```
Result: Success event has `failures=N` (the count that led to success).

#### `reset_on_change` — Reset When BY Field Changes
```spl
# Separate counter per shift, reset when shift changes
| streamstats count BY shift reset_on_change=true
```

---

### 4.17 Rolling Statistics After `timechart`

Powerful pattern: aggregate to time buckets, then run rolling stats.

```spl
index=windows EventCode=4625
| timechart span=10m count AS failures
| streamstats window=6 current=f avg(failures) AS baseline
| eval anomaly_score=failures/baseline
| where anomaly_score > 3
```

Flow:
1. `timechart` → 1 row per 10-min bucket
2. `streamstats` → 6-bucket moving average (excludes current)
3. Compare current bucket to baseline

---

### 4.18 Time Zone Handling

#### Key Principles
1. `_time` is **always UTC** (UNIX epoch) internally
2. Display timezone = UI/user setting
3. Search `earliest`/`latest` = UTC unless specified

#### Explicit Timezone in Search
```spl
# Search in specific timezone
index=windows earliest=-1d@d latest=@d timezone=UTC
index=windows earliest=-1d@d latest=@d timezone=America/New_York
```

#### Timezone in `eval`
```spl
| eval local_time=strftime(_time, "%Y-%m-%d %H:%M:%S", "America/New_York")
| eval utc_time=strftime(_time, "%Y-%m-%d %H:%M:%S", "UTC")
```

#### Common Mistake
```spl
# WRONG: Adding hours to _time
| eval wrong_time=_time+3600

# RIGHT: Use timezone-aware formatting
| eval correct_display=strftime(_time, "%H:%M", "America/New_York")
```

---

### 4.19 Complete Time Analysis Patterns

#### Pattern 1: Spike Detection
```spl
index=auth action=failure
| timechart span=5m count AS failures
| streamstats window=12 current=f avg(failures) AS baseline, stdev(failures) AS sigma
| eval z_score=(failures-baseline)/sigma
| where z_score > 3
```

#### Pattern 2: Beaconing (Regular Intervals)
```spl
index=proxy
| sort 0 _time
| streamstats current=f delta(_time) AS interval BY src_ip,dest_ip
| eval interval_rounded=round(interval/10)*10
| stats count AS connections, values(interval_rounded) AS intervals BY src_ip,dest_ip
| where mvcount(intervals)=1 AND connections > 20
```

#### Pattern 3: Session Duration
```spl
index=web
| transaction session_id maxpause=30m
| eval duration=duration
| stats avg(duration) AS avg_session, max(duration) AS max_session BY user
```

#### Pattern 4: First/Last Activity
```spl
index=auth
| stats earliest(_time) AS first_seen, latest(_time) AS last_seen BY user
| eval tenure=last_seen-first_seen
```

---

### 4.20 What's Next

- **Chapter 5**: Sequence & Correlation Analysis — detection patterns using streaming commands
- **Chapter 6**: Edge/Ingest Processor Pipeline Design — custom commands
- **Chapter 7**: Performance, Reference & Cheat Sheets
---

# Chapter 5 — Sequence & Correlation Analysis + SOC Detection Patterns

**Part:** IV — Detection Patterns & Hunting  
**Type:** Worked Example

> **Goal**: Detect patterns across ordered events — brute force, beaconing, lateral movement, exfiltration. Production-ready detection logic mapped to MITRE ATT&CK.

---

```
Aggregation answers:     "How many?"
Sequence answers:        "In what order?"

Example: 6 events for user "admin"
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Aggregation (stats):
  user=admin, failures=4, successes=2

Sequence (streamstats):
  failure → failure → failure → SUCCESS → failure → failure
              ↑                    ↑
         3 failures          success after
         before success      only 2 failures
```

**The sequence IS the signal.**

---

## 5.2 The Golden Rule: Order Must Be Defined

```spl
# WRONG: No guaranteed order
index=auth | streamstats count BY user

# RIGHT: Explicit chronological order
index=auth | sort 0 _time | streamstats count BY user
```

**Always `sort 0 _time` before sequence analysis.** The `0` means no limit — sort all results.

---

## 5.3 Failure → Success Patterns (Brute Force)

### Pattern: N Failures Followed by Success

```spl
index=windows EventCode IN (4624, 4625)
| sort 0 _time
| streamstats count(eval(EventCode=4625)) AS failures
    reset_after="(EventCode=4624)"
    BY user, src_ip
| where EventCode=4624 AND failures >= 5
| eval technique="T1110.001"
| table _time user src_ip failures technique
```

**Logic**:
1. Sort chronologically
2. Count failures per user/src_ip
3. Reset counter **after** each success (`reset_after`)
4. Keep success events that had ≥5 preceding failures

### Why `reset_after` not `reset_before`?

| Reset Type | Success Event Carries | Use When |
|------------|----------------------|----------|
| `reset_before` | `failures=0` | Success starts new attack |
| `reset_after` | `failures=N` | Success **ends** attack (captures count) |

### With Enrichment
```spl
index=windows EventCode=4625
| stats count AS failures, values(src_ip) AS src_ips BY user
| lookup assets user OUTPUT department, manager
| lookup threat_intel src_ips OUTPUT reputation, country
| where failures >= 10 AND (reputation="malicious" OR country IN ("CN","RU","KP","IR"))
```

---

## 5.4 Password Spray: Distributed Failed Logons

```spl
index=windows EventCode=4625 earliest=-1h
| stats dc(user) AS unique_users, values(user) AS users BY src_ip
| where unique_users >= 10
| eval technique="T1110.003"
| eval severity=case(unique_users>=50,"critical",unique_users>=20,"high",1=1,"medium")
| table _time src_ip unique_users users severity technique
```

---

## 5.5 Consecutive Event Detection

### Pattern: N Consecutive Failures (No Success Between)

```spl
index=windows EventCode=4625
| sort 0 _time
| streamstats count AS consecutive_failures
    reset_before="(EventCode!=4625)"
    BY user
| where consecutive_failures >= 5
```

**How it works**: Counter increments on each 4625. Any non-4625 event resets to 0 before processing.

### Detecting "5 Failures in 5 Minutes" (Time-Window)

```spl
index=windows EventCode=4625
| sort 0 _time
| streamstats time_window=5m count AS failures_5min BY user
| where failures_5min >= 5
| dedup user
| table _time user failures_5min src_ip
```

---

## 5.6 Process Tree Analysis (Parent-Child)

### Pattern: Suspicious Process Chain

```spl
index=windows EventCode=4688
| sort 0 _time
| streamstats current=f last(process_name) AS parent_process BY user, host
| where process_name IN ("cmd.exe","powershell.exe","pwsh.exe")
  AND parent_process IN ("winword.exe","excel.exe","outlook.exe","acrord32.exe")
| table _time host user parent_process process_name CommandLine
```

**Logic**: Office app → shell = macro/script execution.

### Multi-Step Chain

```spl
index=windows EventCode=4688
| sort 0 _time
| autoregress process_name AS parent_process p=1
| autoregress process_name AS grandparent_process p=2
| where process_name="powershell.exe"
  AND parent_process="cmd.exe"
  AND grandparent_process="winword.exe"
| table _time host user grandparent_process parent_process process_name CommandLine
```

---

## 5.7 Beaconing Detection (Regular Intervals)

### Pattern: Fixed Interval Communication

```spl
index=proxy dest_ip=1.2.3.4
| sort 0 _time
| streamstats current=f delta(_time) AS interval BY src_ip,dest_ip
| eval interval_rounded=round(interval/10)*10
| stats count AS connections, values(interval_rounded) AS intervals BY src_ip,dest_ip
| where mvcount(intervals)=1 AND connections > 20
```

**Logic**: All intervals round to same value → regular beacon.

### Advanced: Jitter-Tolerant Beaconing

```spl
index=proxy
| sort 0 _time
| streamstats current=f delta(_time) AS interval BY src_ip,dest_ip
| where interval > 270 AND interval < 330    # 5 min ± 30s
| streamstats count AS beacon_count BY src_ip,dest_ip
| where beacon_count > 10
| stats max(beacon_count) AS count, values(interval) AS intervals BY src_ip,dest_ip
```

---

## 5.8 Lateral Movement Patterns

### Pattern: SMB/PSExec (Port 445 + Service Creation)

```spl
# SMB authentication + service creation within 1 minute
(index=windows EventCode=4624 LogonType=3) OR (index=windows EventCode=4697)
| sort 0 _time
| streamstats current=f last(_time) AS prev_time, last(EventCode) AS prev_event BY src_ip,dest_ip
| eval time_diff=_time-prev_time
| where EventCode=4697 AND prev_event=4624 AND time_diff < 60
| eval technique="T1021.002"
| table _time src_ip dest_ip user time_diff technique
```

### Pattern: PSExec (Service Creation + Named Pipe)

```spl
index=windows EventCode=4697
| where match(ServiceName, "(?i)psexec|paexec|remcom")
| eval technique="T1021.002"
| table _time host user ServiceName CommandLine technique
```

---

## 5.9 Data Exfiltration: Cumulative Volume

### Pattern: Cumulative Bytes Exceed Threshold

```spl
index=network src_ip=10.0.0.0/8 dest_ip!=10.0.0.0/8
| sort 0 _time
| streamstats sum(bytes_out) AS cumulative_bytes BY src_ip
| where cumulative_bytes > 100000000    # 100 MB
| head 1
| table _time src_ip dest_ip cumulative_bytes
```

### Pattern: Entropy + Volume (Compressed/Encrypted Exfil)

```spl
index=network
| eval entropy=...  # Calculate Shannon entropy of payload
| where entropy > 7.5
| streamstats sum(bytes_out) AS total_encrypted BY src_ip
| where total_encrypted > 50000000
```

---

## 5.10 Privilege Escalation: Token Manipulation

```spl
index=windows (EventCode=4672 OR EventCode=4673 OR EventCode=4688)
| sort 0 _time
| streamstats current=f last(EventCode) AS prev_event BY host, pid
| eval esc_sequence=case(
    EventCode=4672 AND prev_event=4688, "privilege_assigned_after_process",
    EventCode=4673 AND prev_event=4672, "token_used_after_assign",
    1=1, null()
)
| where isnotnull(esc_sequence)
| eval technique="T1134"
| table _time host user EventCode prev_event esc_sequence CommandLine technique
```

---

## 5.11 Persistence: Scheduled Tasks

```spl
index=windows EventCode=4698
| where match(TaskName, "(?i)update|sync|backup|microsoft|windows")
| eval technique="T1053.005"
| table _time host user TaskName CommandLine technique
```

---

## 5.12 Defense Evasion: Clear Logs

```spl
index=windows (EventCode=1102 OR EventCode=4688)
| sort 0 _time
| streamstats current=f last(EventCode) AS prev_event BY host
| where EventCode=4688 AND prev_event=1102
| eval technique="T1070.001"
| table _time host user process_name CommandLine technique
```

---

## 5.13 Credential Access: LSASS Dump

```spl
index=windows
| where match(Image, "(?i)procdump|comsvcs|rundll32.*comsvcs|sqldumper|werfault")
   OR match(CommandLine, "(?i)lsass.*dump|minidump|full.*dump")
| eval technique="T1003.001"
| table _time host user Image CommandLine technique
```

---

## 5.14 Discovery: System Info

```spl
index=windows
| where match(CommandLine, "(?i)systeminfo|whoami|net\s+(user|group|localgroup|view)|wmic\s+(computersystem|os|cpu|memory)")
| stats count, values(CommandLine) AS cmds BY host, user
| where count >= 3
| eval technique="T1082,T1083"
| table _time host user count cmds technique
```

---

## 5.15 Collection: Archive Files

```spl
index=windows
| where match(Image, "(?i)7z|winrar|tar|gzip|zip|compress")
   AND match(CommandLine, "(?i)-r|-a|create|archive")
| eval technique="T1560"
| table _time host user Image CommandLine technique
```

---

## 5.16 Command & Control: DNS Tunneling

```spl
index=dns query_type IN (TXT, NULL, CNAME)
| stats count, dc(query) AS unique_queries, sum(query_length) AS total_len BY src_ip, dest_ip
| where unique_queries > 50 AND total_len > 10000
| eval technique="T1071.004"
| table src_ip dest_ip count unique_queries total_len technique
```

---

## 5.17 Exfiltration Over Web Service

```spl
index=network dest_port IN (80,443,8080,8443)
| stats sum(bytes_out) AS total_out, dc(dest_ip) AS unique_dests BY src_ip, user
| where total_out > 50000000 AND unique_dests < 5
| eval technique="T1567"
| table src_ip user total_out unique_dests technique
```

---

## 5.18 MITRE ATT&CK Mapping Table

| Detection | Technique | Tactic | Data Source |
|-----------|-----------|--------|-------------|
| Brute Force | T1110.001 | Credential Access | Windows Security |
| Password Spray | T1110.003 | Credential Access | Windows Security |
| PowerShell Encoded | T1059.001 | Execution | Windows Process |
| SMB/PSExec Lateral | T1021.002 | Lateral Movement | Windows Security |
| Beaconing | T1071.001 | C2 | Proxy/Firewall |
| Data Exfiltration | T1041 | Exfiltration | Network/Firewall |
| Token Manipulation | T1134 | Privilege Escalation | Windows Process |
| Scheduled Task | T1053.005 | Persistence | Windows Security |
| Clear Logs | T1070.001 | Defense Evasion | Windows Security |
| LSASS Dump | T1003.001 | Credential Access | Windows Process |
| System Discovery | T1082,T1083 | Discovery | Windows Process |
| Archive Collection | T1560 | Collection | Windows Process |
| DNS Tunneling | T1071.004 | C2 | DNS |
| Web Service Exfil | T1567 | Exfiltration | Proxy/Firewall |

---

## 5.19 Detection Engineering Best Practices

### 1. Modular Macros
```spl
# macros.conf
[auth_failed]
definition = index=windows EventCode=4625

[auth_success]
definition = index=windows EventCode=4624

[process_creation]
definition = index=windows EventCode=4688

[network_conn]
definition = index=firewall action=allow
```

**Usage**:
```spl
`auth_failed` earliest=-1h
| `enrich_user`
| `detect_bruteforce`
```

### 2. Enrichment Lookups
```spl
# assets.csv: ip,hostname,owner,department,criticality
# threat_intel.csv: ip,reputation,country,actor

| lookup assets ip AS src_ip OUTPUT hostname AS src_host, criticality
| lookup threat_intel ip AS dest_ip OUTPUT reputation, country
```

### 3. Alert Suppression
```spl
# Suppress known admin activity
| where NOT (user IN ("svc_backup","svc_monitoring") AND src_ip="10.0.0.5")

# Suppress already alerted (requires notable index)
| where NOT [ search index=notable rule="bruteforce" earliest=-24h | fields user, src_ip | format ]
```

### 4. Risk-Based Scoring
```spl
| eval risk_score=case(
    technique="T1003.001", 90,
    technique="T1134", 80,
    technique="T1059.001", 70,
    technique="T1110.001", 60,
    1=1, 30
)
| eval risk_object=user, risk_object_type="user"
```

### 5. Notable Event Creation
```spl
| sendalert notable, param.rule_name="Brute Force - $user$", param.severity=$severity$
```
*Note: `sendalert notable` is Splunk Enterprise Security (ES) version-dependent. Not available in core Splunk without ES installed.*

---

## 5.20 Performance-Aware Detection

| Pattern | Optimization |
|---------|--------------|
| Brute force | `tstats` on `Authentication` datamodel |
| Beaconing | `tstats` on `Network_Traffic` + `streamstats` |
| Process chain | `tstats` on `Endpoint_Processes` + `autoregress` |
| Volume exfil | `tstats` on `Network_Traffic` + `streamstats sum` |

---

## 5.21 Tool Decision Guide

| Detection Need | Primary Tool | Why |
|----------------|--------------|-----|
| N failures then success | `streamstats` + `reset_after` | Captures count on success event |
| N consecutive failures | `streamstats` + `reset_before` | Resets on any non-failure |
| N events in time window | `streamstats time_window` | Time-based, not count-based |
| Previous event field | `autoregress` | Simple, no window needed |
| Time between events | `delta` | Numeric difference |
| Event to group comparison | `eventstats` | Attach aggregate to each event |
| Session reconstruction | `transaction` OR `streamstats` | transaction=simple, streamstats=scalable |
| Parent-child process | `autoregress` + `streamstats` | Multi-step chains |

---

## 5.22 Complete Detection Examples

### Example 1: Brute Force Alert
```spl
index=windows (EventCode=4624 OR EventCode=4625)
| sort 0 _time
| streamstats count(eval(EventCode=4625)) AS failures
    reset_after="(EventCode=4624)"
    BY user, src_ip
| where EventCode=4624 AND failures >= 5
| eval severity=case(failures>=20,"critical",failures>=10,"high",1=1,"medium")
| table _time user src_ip failures severity
| sendalert email, subject="Brute Force: $user$ from $src_ip$"
```

### Example 2: Beaconing Alert
```spl
index=proxy
| sort 0 _time
| streamstats current=f delta(_time) AS interval BY src_ip,dest_ip
| where interval > 270 AND interval < 330
| streamstats count AS beacon_count BY src_ip,dest_ip
| where beacon_count >= 10
| stats max(beacon_count) AS count, values(interval) AS intervals BY src_ip,dest_ip
| eval severity=case(count>=50,"critical",count>=20,"high",1=1,"medium")
| table src_ip dest_ip count intervals severity
```

### Example 3: Lateral Movement Alert
```spl
(index=windows EventCode=4624 LogonType=3) OR (index=windows EventCode=4697)
| sort 0 _time
| streamstats current=f last(_time) AS prev_time, last(EventCode) AS prev_event BY src_ip,dest_ip
| eval time_diff=_time-prev_time
| where EventCode=4697 AND prev_event=4624 AND time_diff < 60
| eval severity="high"
| table _time src_ip dest_ip user time_diff severity
```

---

## 5.23 Performance Considerations

| Technique | Memory Impact | Optimization |
|-----------|---------------|--------------|
| `sort 0 _time` | High (all events) | Filter first: `index=auth EventCode=4625 \| sort 0 _time` |
| `streamstats` global | Medium | Use `BY` to partition |
| `streamstats time_window` | Medium | Requires sorted `_time` |
| `transaction` | Very High | Avoid >100k events; use `streamstats` alternative |
| `autoregress` | Low | Preferred for simple prev-event |

---

## 5.24 What's Next

- **Chapter 6**: Edge/Ingest Processor Pipeline Design + Custom Commands
- **Chapter 7**: Performance, Reference & Cheat Sheets
---

# Common Detection Patterns (Cross-Platform)

This section documents detection patterns that appear across **SPL**, **CQL** and **YARA-L**. Each pattern shows the SPL form first, then notes how the same logic translates to CQL and YARA-L. Use these as starting points — replace field names, values and thresholds with your own environment's data.

---

### Pattern 1 · Allowlist / Denylist Filtering

Use a lookup file to drop known-good events or flag known-bad ones.

```spl
# Denylist: known-bad IPs (inline for small sets)
# Allowlist: lookup drops known-good service accounts
| lookup svc_accounts.csv account OUTPUT found
| where isnull(found)
```

**CQL**: `not(src_ip in [...])` or `match(file="svc_accounts.csv", ...)`  
**YARA-L**: `%svc_accounts` reference list with `in %list` / `not($field in %list)`

**When to use**: Small denylists inline; large or frequently-changing lists in a lookup file.

---

### Pattern 2 · IOC Matching (Threat Intelligence)

Match event fields against threat-intel indicators (IPs, domains, file hashes).

```spl
| lookup ioc_feed.csv indicator AS dest_ip OUTPUT threat_type, confidence, source
| where isnull(threat_type) == false
```

**CQL**: `match(file="ioc_feed.csv", column="indicator", field=RemoteAddressIP4, ...)`  
**YARA-L**: `$e.target.ip in %threat_intel_ips` reference list

**When to use**: When you have an external threat-feed file to match against.

---

### Pattern 3 · Time Series Graphs & Charts

Plot event counts over time buckets.

```spl
index=auth EventCode=4625
| bin _time span=5m
| stats count() AS failures BY _time, user
| sort 0 _time
```

*SPL2 equivalent:*

```spl2
FROM auth
WHERE EventCode=4625
| bin _time span=5m
| stats count() AS failures BY _time, user
| ORDER BY _time
```

**CQL**: `timeChart(span=5m, function=count(), series=User, timezone=UTC)`  
**YARA-L**: `match: $user by 5m` with `outcome: $failures = count_distinct(metadata.id)`, chart by `window_start`

**When to use**: Dashboards, trend analysis, spotting spikes over time.

---

### Pattern 4 · Threshold / Burst Detection

Fire when N or more events occur within a time window, grouped by a key.

```spl
index=auth EventCode=4625
| stats count() AS failures BY user
| where failures >= 5
```

*Time-bounded:*

```spl
index=auth EventCode=4625
| bin _time span=10m
| stats count() AS failures BY _time, user
| where failures >= 5
```

**CQL**: `groupBy([User], function=[count(as=failures)]) | failures >= 5`  
**YARA-L**: `match: $user over 10m` + `condition: #fail >= 5`

**When to use**: Brute force, password spray, rapid repeated actions.

---

### Pattern 5 · Sequence / Correlation (A then B)

Detect event A followed by event B, linked by a shared key within a time window.

```spl
(index="gcaudit" "storage.objects.create")
OR (index="gcaudit" "storage.buckets.setIamPolicy" (member=allUsers OR member=allAuthenticatedUsers))
| transaction bucket_path maxspan=30m startswith="storage.objects.create" endswith="storage.buckets.setIamPolicy"
| where duration > 0
```

**CQL**: `defineTable()` + `match(table=...)` with timestamp comparison  
**YARA-L**: Separate event roles (`$write`, `$grant`) + `match: $bucket_path over 30m after $write`

**When to use**: Process chains, write-then-grant, login-then-escalation.

---

### Pattern 6 · Baseline / Anomaly Detection

Compare current activity to a historical baseline.

```spl
index=auth EventCode=4625
| bin _time span=1h
| stats count() AS hourly_count BY _time, user
| eventstats avg(hourly_count) AS baseline_avg BY user
| where hourly_count > (baseline_avg * 2)
```

**CQL**: `timeChart()` + `streamstats window=7 avg(count) AS baseline_avg`  
**YARA-L**: `metrics.*` functions (e.g., `metrics.auth_attempts_success`) in Search

**When to use**: Unusual volume, off-hours activity, deviation from a user's normal baseline.

---

### Pattern 7 · Geolocation & IP Intelligence

Enrich IP fields with geo/ASN context and flag unexpected origins.

```spl
index=network
| lookup geo_ips.csv ip AS dest_ip OUTPUT country, asn
| where NOT cidrmatch("10.0.0.0/8,172.16.0.0/12,192.168.0.0/16", dest_ip)
| where NOT country IN ("US", "CA")
```

**CQL**: `ipLocation(RemoteAddressIP4)` + `not(cidr(...))`  
**YARA-L**: `net.ip_in_range_cidr($e.principal.ip, "10.0.0.0/8")` + reference list

**When to use**: Impossible travel, connections from unexpected countries, unknown ASNs.

---

### Pattern 8 · Process Lineage (Parent-Child Tree)

Trace a process tree: parent launched child.

```spl
index=endpoint EventCode=1 OR EventCode=3
| autoregress process_name AS parent_name, parent_pid AS parent_pid
| where parent_pid = ProcessId
| stats values(child_process) BY parent_process
```

**CQL**: `selfJoinFilter(field=ProcessId, where=[...])`  
**YARA-L**: Separate event roles (`$parent`, `$child`) linked by PID over a time window

**When to use**: Living-off-the-land, process injection, suspicious parent-child pairs.

---

### Pattern 9 · Lateral Movement

Detect an account authenticating to an unusual host.

```spl
index=auth EventCode=4624
| stats values(dest) AS hosts BY user
| lookup user_host_baseline.csv user OUTPUT baseline_hosts
| where mvcount(mvfilter(isnull(match(baseline_hosts, dest)))) > 0
```

**CQL**: `defineTable(name="user_host_baseline", ...)` + `match()`  
**YARA-L**: `not($host in %user_baseline_hosts[$user])` per-user reference list

**When to use**: Pass-the-hash, RDP to new server, SSH jump hosts, unusual remote logon.

---

### Pattern 10 · Data Exfiltration

Detect large outbound data transfers.

```spl
index=network (action=allow OR action=success)
| stats sum(bytes_out) AS total_out, values(dest) AS dests BY user, _time
| where total_out > 10000000
| sort 0 -total_out
```

**CQL**: `timeChart(span=1h, function=sum(BytesOut), series=User) | sum > (baseline_avg * 5)`  
**YARA-L**: `outcome: $outbound_bytes = sum($e.network.sent_bytes)` + threshold condition

**When to use**: Large uploads, unusual external destinations, data staging before exfil.

---

### Pattern Selection Guide

| What you want to detect | Best pattern | SPL tool | CQL tool | YARA-L tool |
|---|---|---|---|---|
| Block known-bad / allow known-good | Pattern 1 (List) | `lookup`, `inputlookup` | `match(file=...)` | `%list`, `in %list` |
| Match threat-intel indicators | Pattern 2 (IOC) | `lookup` | `match()` | `%list`, `in %list` |
| Chart counts over time | Pattern 3 (Graph) | `bin` + `stats` + `timechart` | `timeChart()` | `match: $k by 5m` |
| N events in window | Pattern 4 (Threshold) | `stats count() BY key` | `groupBy()` + count | `match: $k over 10m` + `#e >= N` |
| A then B sequence | Pattern 5 (Sequence) | `transaction` | `defineTable()` + `match()` | `match: $k over Xm after $a` |
| Deviate from baseline | Pattern 6 (Baseline) | `eventstats` + `where` | `streamstats` + `eventstats` | `metrics.*` / `window.*` |
| Geo / IP reputation | Pattern 7 (Geo) | `lookup` + `cidrmatch` | `ipLocation()` | `net.ip_in_range_cidr` |
| Process parent-child | Pattern 8 (Lineage) | `autoregress` + `streamstats` | `selfJoinFilter()` | Separate roles + keys |
| Unusual host for user | Pattern 9 (Lateral) | `lookup` + `stats values()` | `defineTable()` + `match()` | Reference list per user |
| Large outbound transfer | Pattern 10 (Exfil) | `stats sum()` + `where` | `timeChart(sum(...))` | `sum()` outcome / `metrics.*` |

**Cross-platform note**: All three platforms support the same detection logic; the syntax differs. Start from the investigation question (what key, what time window, what threshold), then pick the pattern and translate to your platform's syntax.

# Chapter 6 — Edge/Ingest Processor Pipeline Design + Custom Commands

**Part:** V — Pipeline & Ingest Processing  
**Type:** Procedure

> **Goal**: Build ingestion pipelines that filter, mask, route, and enrich data BEFORE it hits the index. Extend SPL with custom logic when built-in commands aren't enough.

---

## 6.1 Two-Layer Configuration: Partition + Pipeline

```
┌─────────────────────────────────────────────────────────────────┐
│                    EDGE/INGEST PROCESSOR                        │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  LAYER 1: PARTITION (Builder UI)                               │
│  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━                                │
│  "Which subset of incoming data enters THIS pipeline?"         │
│                                                                 │
│  Example:                                                        │
│    sourcetype = cisco:asa                                       │
│    host = firewall-*                                            │
│                                                                 │
│  Configured in UI, NOT in SPL2.                                │
│                                                                 │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  LAYER 2: PIPELINE (SPL2)                                      │
│  ━━━━━━━━━━━━━━━━━━━━━━                                        │
│  "What happens to each event inside this pipeline?"            │
│                                                                 │
│  import route from /splunk/ingest/commands                      │
│                                                                 │
│  $pipeline = | from $source                                     │
│      | where profile != "debug"                                 │
│      | eval _raw=replace(_raw, /pwd=\w+/, "pwd=****")           │
│      | route profile="linux" [ | into $linux_dest ]             │
│      | into $default_dest;                                      │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

**Critical**: Partition ≠ `where`. Partition defines pipeline scope. `where` filters inside pipeline.

---

## 6.2 Pipeline Syntax

```spl2
import route from /splunk/ingest/commands

$pipeline = | from $source
    | <processing commands>
    | into $destination;
```

| Component | Purpose |
|-----------|---------|
| `import` | Load commands (route, thru, branch, etc.) |
| `$pipeline` | Pipeline variable (required) |
| `from $source` | Input: events matching partition |
| Processing | Filter, transform, enrich, route |
| `into $destination` | Output: where events go |

---

## 6.3 Event Flow Model: 8 Stages

```
SOURCE (Partition)
    │
    ▼
EARLY FILTER (where on _raw)
    │  └─ Drop noise BEFORE parsing (save CPU)
    ▼
EXTRACTION (rex, spath)
    │  └─ Parse fields needed for routing/masking
    ▼
REDUCTION (dedup, stats)
    │  └─ Reduce volume if needed
    ▼
TRANSFORMATION (eval, replace)
    │  └─ Mask, normalize, enrich
    ▼
ENRICHMENT (lookup)
    │  └─ Add context (asset, geo, threat intel)
    ▼
ROUTING/COPYING (route, thru, branch)
    │  └─ Send to correct destination(s)
    ▼
DESTINATION (into)
```

**Not every pipeline needs every stage.**

---

## 6.4 Command Classification for Pipelines

| Category | Commands | Pipeline Use |
|----------|----------|--------------|
| **Input/Output** | `from`, `into` | Required |
| **Filter/Reduce** | `where`, `dedup`, `stats` | Drop/reduce events |
| **Parse/Extract** | `rex`, `spath` | Create fields |
| **Transform** | `eval`, `replace`, `rename`, `fields`, `if` | Modify events |
| **Enrich** | `lookup` | Add context |
| **Route/Copy** | `route`, `thru`, `branch` | Control flow |
| **Structure** | `expand`, `flatten`, `mvexpand` | Handle structured data |
| **Specialized** | `decrypt`, `ocsf` | Crypto, normalization |

---

## 6.5 `where`: Filtering in Pipelines

```spl2
$pipeline = | from $source
    # Early filter on raw (cheap)
    | where NOT match(_raw, /"action"\s*:\s*"debug"/i)
    | where NOT match(_raw, /"profile"\s*:\s*"test"/i)
    
    # Later filter on extracted fields
    | rex field=_raw /"profile":"(?P<profile>[^"]+)"/
    | where profile IN ("linux","dns","firewall")
    | into $dest;
```

### Pipeline `where` vs Search `where`

| Aspect | Search `where` | Pipeline `where` |
|--------|----------------|------------------|
| Dropped events | Hidden from results | **Never indexed** (save license) |
| Performance | Search-time | Ingestion-time |
| `_raw` access | Yes | Yes (before extraction) |

---

## 6.6 `rex`/`spath`: Extraction

```spl2
# Regex extraction (unstructured)
| rex field=_raw /"profile":"(?P<profile>[^"]+)"/
| rex field=_raw /"user":"(?P<user>[^"]+)"/

# Structured extraction (JSON/XML)
| spath input=_raw path=user.name
| spath input=_raw output=geo country_code
```

**Rule**: Use `spath` for JSON/XML. Use `rex` for unstructured or partial parsing.

---

## 6.7 `eval`/`replace`: Transformation & Masking

### Masking Patterns
```spl2
# Credit card
| eval _raw=replace(_raw, /CreditCard=\d+/, "CreditCard=XXXX")

# JSON password
| eval _raw=replace(_raw, /"password":"[^"]*"/, "\"password\":\"xxxx\"")

# Multiple patterns
| eval _raw=replace(_raw, /password=\w+/, "password=****")
| eval _raw=replace(_raw, /api_key=\w+/, "api_key=****")
| eval _raw=replace(_raw, /token=\w+/, "token=****")
```

### Field Creation
```spl2
| eval severity=case(
    match(_raw, /ERROR/), "critical",
    match(_raw, /WARN/), "high",
    1=1, "info"
)
| eval index=lower(profile)
```

---

## 6.8 `route`: Divert Subset to Another Destination

```spl2
import route from /splunk/ingest/commands

$pipeline = | from $source
    | rex field=_raw /"profile":"(?P<profile>[^"]+)"/
    
    # Linux → dedicated index
    | route profile="linux" [
        | eval index="linux"
        | into $linux_destination
    ]
    
    # DNS → dedicated index
    | route profile="dns" [
        | eval index="dns"
        | into $dns_destination
    ]
    
    # Remaining → default
    | into $default_destination;
```

### Flow Diagram
```
ALL EVENTS
    │
    ├─ route profile="linux" ───→ Linux events ───→ $linux_destination
    │
    ├─ route profile="dns" ─────→ DNS events ─────→ $dns_destination
    │
    └─ (remaining) ─────────────→ Other events ───→ $default_destination
```

---

## 6.9 `thru`: Copy + Continue Main Path

```spl2
$pipeline = | from $source
    | eval _raw=replace(_raw, /password=\w+/, "password=****")
    
    # Archive masked copy
    | thru [
        | into $archive_destination
    ]
    
    # Continue routing on main path
    | route profile="linux" [ | into $linux_dest ]
    | into $default_destination;
```

### Flow Diagram
```
EVENT
    │
    ▼
MASK
    │
    ├─ thru ───→ COPY ───→ $archive_destination
    │
    └─ (original) ──→ route ───→ $linux_dest / $default_destination
```

---

## 6.10 `branch`: Multiple Independent Paths

```spl2
$pipeline = | from $source
    | eval _raw=replace(_raw, /password=\w+/, "password=****")
    | rex field=_raw /"profile":"(?P<profile>[^"]+)"/
    
    | branch
        # Path 1: Full routing logic
        [
            | route profile="linux" [ | into $linux_dest ]
            | route profile="dns" [ | into $dns_dest ]
            | into $default_dest
        ],
        # Path 2: Raw archive (before masking? after? your choice)
        [
            | into $raw_archive_dest
        ];
```

### Flow Diagram
```
MASKED EVENT
    │
    ▼
BRANCH
   /     \
  ▼       ▼
PATH 1   PATH 2
  │         │
  ▼         ▼
route...  archive
```

---

## 6.11 `route` vs `thru` vs `branch` vs `if`: Decision Guide

| Need | Command | Example |
|------|---------|---------|
| "Send subset elsewhere, rest continues" | `route` | Linux logs → security index |
| "Keep copy for archive, continue processing" | `thru` | Audit trail + normal routing |
| "Same event → multiple independent pipelines" | `branch` | Prod + Dev + Archive simultaneously |
| "Transform differently per condition, same dest" | `if` | Set index per profile, single destination |

### `if` Example (Conditional Transform)
```spl2
$pipeline = | from $source
    | rex field=_raw /"profile":"(?P<profile>[^"]+)"/
    | if (profile="linux") [
        | eval index="linux", sourcetype="linux_syslog"
    ]
    elseif (profile="dns") [
        | eval index="dns", sourcetype="dns_logs"
    ]
    else [
        | eval index="default", sourcetype="generic"
    ]
    | into $destination;
```

---

## 6.12 `dedup`: Deduplication

```spl2
# Dedupe on event ID (good)
| dedup event_id

# Dedupe on host (probably bad - loses events)
| dedup host

# Dedupe on composite key
| dedup host, user, EventCode
```

**Pipeline dedupe**: Removes events from pipeline → saves downstream processing.

---

## 6.13 `stats`: Aggregation in Pipelines

```spl2
# Reduce volume: per-host byte summary every 5 min
| stats sum(bytes) AS total_bytes BY host span=5m
| into $metrics_destination;
```

**Use case**: Send metrics instead of raw events to reduce license.

---

## 6.14 `lookup`: Enrichment

```spl2
$pipeline = | from $source
    | rex field=_raw /"src_ip":"(?P<src_ip>[^"]+)"/
    | lookup ip_assets ip AS src_ip OUTPUT asset_type, owner, criticality
    | route criticality="high" [ | into $high_priority_dest ]
    | into $default_dest;
```

**Requirement**: Lookup must be configured in Edge Processor.

---

## 6.15 `decrypt` / `ocsf`

```spl2
# Decrypt encrypted field
| decrypt field=encrypted_payload algorithm=AES256 key=$key$

# Normalize to OCSF
| ocsf
```

---

## 6.16 `expand` / `flatten` / `mvexpand`

```spl2
# JSON array → multiple events
| expand events_array

# Nested object → flat fields
| flatten user_object

# Multivalue field → multiple events
| mvexpand tags
```

---

## 6.17 Complete Pipeline Design Patterns

### Pattern 1: Filter → Mask → Route
```spl2
import route from /splunk/ingest/commands

$pipeline = | from $source
    # 1. Drop noise early
    | where NOT match(_raw, /"action":"debug"/i)
    
    # 2. Extract routing field
    | rex field=_raw /"profile":"(?P<profile>[^"]+)"/
    
    # 3. Global masking
    | eval _raw=replace(_raw, /"password":"[^"]*"/, "\"password\":\"xxxx\"")
    | eval _raw=replace(_raw, /CreditCard=\d+/, "CreditCard=XXXX")
    
    # 4. Route by profile
    | route profile="linux" [ | eval index="linux" | into $linux_dest ]
    | route profile="dns" [ | eval index="dns" | into $dns_dest ]
    | route profile="firewall" [ | eval index="firewall" | into $fw_dest ]
    
    # 5. Default
    | into $default_dest;
```

### Pattern 2: Archive Raw → Process → Route
```spl2
import route from /splunk/ingest/commands

$pipeline = | from $source
    # Archive RAW (before masking)
    | thru [ | into $raw_archive_dest ]
    
    # Process
    | eval _raw=replace(_raw, /password=\w+/, "password=****")
    | rex field=_raw /"profile":"(?P<profile>[^"]+)"/
    
    # Route
    | route profile="linux" [ | into $linux_dest ]
    | into $default_dest;
```

### Pattern 3: Branch for Multiple Teams
```spl2
import route from /splunk/ingest/commands

$pipeline = | from $source
    | eval _raw=replace(_raw, /password=\w+/, "password=****")
    | rex field=_raw /"profile":"(?P<profile>[^"]+)"/
    
    | branch
        # Security team: full routing
        [
            | route profile="linux" [ | into $sec_linux ]
            | route profile="firewall" [ | into $sec_fw ]
            | into $sec_default
        ],
        # Infra team: just Linux/DNS
        [
            | route profile="linux" [ | into $infra_linux ]
            | route profile="dns" [ | into $infra_dns ]
            | into $infra_default
        ],
        # Compliance: raw archive
        [
            | into $compliance_archive
        ];
```

---

## 6.18 Partition vs `where`: Critical Distinction

```
┌────────────────────────────────────────────────────────────────┐
│ PARTITION (Builder UI)                                         │
│ ━━━━━━━━━━━━━━━━━━━━                                           │
│ Question: "What data enters THIS pipeline?"                    │
│                                                                 │
│ Example: sourcetype=cisco:asa                                   │
│                                                                 │
│ Effect: Data NOT matching partition NEVER reaches pipeline.    │
│         Other pipelines (or default) handle it.                │
└────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌────────────────────────────────────────────────────────────────┐
│ WHERE (Pipeline SPL2)                                          │
│ ━━━━━━━━━━━━━━━━                                               │
│ Question: "Which events INSIDE THIS PIPELINE continue?"        │
│                                                                 │
│ Example: | where action != "debug"                             │
│                                                                 │
│ Effect: Events dropped here are GONE (not indexed, not routed) │
└────────────────────────────────────────────────────────────────┘
```

**Rule**: Put broad filters in Partition. Put fine-grained filters in `where`.

---

## 6.19 Pipeline Debugging & Testing

### Sample Data in Builder
1. Paste sample events in "Sample Data" tab
2. Run pipeline
3. Inspect output at each stage (click command)

### Common Debug Patterns
```spl2
# Debug: see what fields exist
| fields *

# Debug: count events at this stage
| stats count

# Debug: sample first 10
| head 10
```

### Testing Partition
- If events not appearing: check partition config
- If wrong events appearing: partition too broad

---

## 6.20 Pipeline Performance Optimization

**Why this exists:** Pipeline performance directly impacts search speed and search head load. Understanding where bottlenecks occur helps optimize complex pipelines.

**What it is:** Techniques for identifying and resolving performance bottlenecks in SPL pipelines.

**How to use it:**
1. Use Job Inspector to identify slow commands
2. Use `stats count BY _time` to identify time-based spikes
3. Use `streamstats` with `dc()` to identify high-cardinality fields
4. Reduce data early with `fields` and `where`

**Skepticism:** Premature optimization can make searches harder to maintain. Profile first, then optimize.

---

## 6.21 Pipeline Testing Best Practices

**Why this exists:** Pipeline changes can silently break downstream searches. Testing ensures changes don't break existing dashboards and alerts.

**What it is:** Best practices for testing pipeline changes before deployment.

**How to use it:**
1. Test with a subset of data first
2. Compare output before and after changes
3. Test with edge cases (empty results, null values, extreme values)
4. Test dashboards that depend on the changed pipeline

**Skepticism:** Even well-tested pipelines can break with new data patterns. Monitor after deployment.

---

## 6.22 Custom Commands & Python SDK

> **Goal**: Extend SPL with custom logic when built-in commands aren't enough.

---

## 6.23 Custom Command Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                    CUSTOM COMMAND TYPES                          │
├──────────────────┬────────────────┬───────────────┬─────────────┤
│                  │ GENERATING     │ STREAMING     │ REPORTING   │
├──────────────────┼────────────────┼───────────────┼─────────────┤
│ Input            │ None           │ Events        │ Events      │
│ Output           │ Events         │ Events        │ Summary     │
│ Runs on          │ Search Head    │ Indexers*     │ Search Head │
│ Memory model     │ O(1)           │ O(1)/event    │ O(groups)   │
│ Use cases        │ Data connectors│ Enrich, parse │ Custom agg, │
│                  │ Synthetic data │ Filter, mask  │ ML, stats   │
└──────────────────┴────────────────┴───────────────┴─────────────┘
* If distributed=true in commands.conf
```

---

## 6.24 Generating Commands (No Input)

**Purpose**: Create events from external sources.

```python
# generating_command.py
from splunklib.searchcommands import GeneratingCommand, Configuration, Option, validators

@Configuration(type='reporting')
class MyDataSourceCommand(GeneratingCommand):
    api_url = Option(require=True)
    limit = Option(default=100, validate=validators.Integer())
    
    def generate(self):
        import requests
        response = requests.get(self.api_url)
        for item in response.json()[:self.limit]:
            yield {
                '_time': time.time(),
                '_raw': json.dumps(item),
                **item
            }
```

**commands.conf**:
```ini
[my_datasource]
type = generating
python.version = python3
filename = generating_command.py
```

**Usage**:
```spl
| my_datasource api_url="https://api.example.com/alerts" limit=50
```

---

## 6.25 Streaming Commands (Event → Event)

**Purpose**: Transform each event independently. Can run on indexers.

```python
# streaming_command.py
from splunklib.searchcommands import StreamingCommand, Configuration, Option, validators

@Configuration(distributed=True, streaming=True)
class EnrichIPCommand(StreamingCommand):
    lookup_file = Option(require=True)
    
    def __init__(self):
        super().__init__()
        self.lookup = {}
    
    def prepare(self):
        # Load lookup once
        with open(self.lookup_file) as f:
            for line in f:
                ip, owner = line.strip().split(',')
                self.lookup[ip] = owner
    
    def stream(self, records):
        for record in records:
            ip = record.get('src_ip')
            if ip in self.lookup:
                record['ip_owner'] = self.lookup[ip]
            yield record
```

**commands.conf**:
```ini
[enrich_ip]
type = streaming
distributed = true
local = false
streaming = true
python.version = python3
filename = streaming_command.py
```

**Usage**:
```spl
index=firewall | enrich_ip lookup_file="/opt/splunk/etc/apps/myapp/lookups/ip_owners.csv"
```

---

## 6.26 Reporting Commands (Events → Summary)

**Purpose**: Aggregate events into custom summaries. Always on search head.

```python
# reporting_command.py
from splunklib.searchcommands import ReportingCommand, Configuration, Option, validators

@Configuration(type='reporting')
class SessionizeCommand(ReportingCommand):
    timeout = Option(default=1800, validate=validators.Integer())
    
    def map(self, records):
        # Process on indexers (if distributed)
        for record in records:
            yield record
    
    def reduce(self, records):
        # Aggregate on search head
        sessions = []
        current_session = []
        last_time = None
        
        for record in sorted(records, key=lambda r: r['_time']):
            if last_time and (record['_time'] - last_time) > self.timeout:
                sessions.append(current_session)
                current_session = []
            current_session.append(record)
            last_time = record['_time']
        
        if current_session:
            sessions.append(current_session)
        
        for i, session in enumerate(sessions):
            yield {
                'session_id': i,
                'start': session[0]['_time'],
                'end': session[-1]['_time'],
                'duration': session[-1]['_time'] - session[0]['_time'],
                'event_count': len(session),
                'user': session[0].get('user')
            }
```

---

## 6.27 Distributable vs Centralized

### Configuration (`commands.conf`)

```ini
# DISTRIBUTED STREAMING (runs on indexers)
[my_streaming_cmd]
type = streaming
distributed = true
local = false
streaming = true
supports_multivalues = true
required_fields = src_ip,dest_ip

# CENTRALIZED STREAMING (search head only)
[my_centralized_cmd]
type = streaming
distributed = false
local = true
streaming = true

# REPORTING (always centralized)
[my_reporting_cmd]
type = reporting
distributed = false
local = true
```

### When to Use Which

| Scenario | Type |
|----------|------|
| Per-event transform, no global state | Distributed Streaming |
| Need global seen-set (dedup) | Centralized Streaming |
| Custom aggregation | Reporting |
| Data source connector | Generating |

---

## 6.28 Python SDK: `splunk-sdk` vs `splunk-internal`

| SDK | Purpose | Install |
|-----|---------|---------|
| `splunk-sdk` | External apps, REST API, search jobs | `pip install splunk-sdk` |
| `splunklib.searchcommands` | Custom search commands (internal) | Built into Splunk |

**For custom commands**: Use `splunklib.searchcommands` (bundled with Splunk).

---

## 6.29 Intersplunk vs Streaming Command Protocol

### Legacy: Intersplunk (Deprecated)
```python
import splunk.Intersplunk

results, dummy, settings = splunk.Intersplunk.getOrganizedResults()
for result in results:
    result['new_field'] = 'value'
splunk.Intersplunk.outputResults(results)
```

### Modern: Streaming Command Protocol (Use This)
```python
from splunklib.searchcommands import StreamingCommand, Configuration

@Configuration()
class MyCommand(StreamingCommand):
    def stream(self, records):
        for record in records:
            record['new_field'] = 'value'
            yield record
```

**Benefits**: Chunked processing, distributed execution, better memory, type hints.

---

## 6.30 Checkpointing & State

For commands that need persistent state across runs (e.g., incremental API pulls):

```python
import os
import json
from splunklib.searchcommands import GeneratingCommand, Configuration, Option

@Configuration(type='generating')
class IncrementalAPICommand(GeneratingCommand):
    checkpoint_dir = Option(default='/opt/splunk/var/lib/splunk/modinputs/checkpoints')
    
    def get_checkpoint(self, name):
        path = os.path.join(self.checkpoint_dir, f"{name}.json")
        if os.path.exists(path):
            with open(path) as f:
                return json.load(f)
        return {}
    
    def save_checkpoint(self, name, data):
        path = os.path.join(self.checkpoint_dir, f"{name}.json")
        with open(path, 'w') as f:
            json.dump(data, f)
    
    def generate(self):
        checkpoint = self.get_checkpoint('my_api')
        last_id = checkpoint.get('last_id', 0)
        
        # Fetch new data
        new_data = fetch_from_api(since_id=last_id)
        
        if new_data:
            max_id = max(item['id'] for item in new_data)
            self.save_checkpoint('my_api', {'last_id': max_id})
            
            for item in new_data:
                yield item
```

---

## 6.31 Configuration: `commands.conf` Reference

```ini
[my_command]
# Required
type = streaming | reporting | generating
python.version = python3
filename = my_command.py

# Streaming options
distributed = true | false
local = true | false
streaming = true | false
supports_multivalues = true | false
required_fields = field1,field2
maxinputs = 50000

# Reporting options
enableheader = true | false
retainsevents = true | false
generating = true | false

# Generating options
generating = true
```

---

## 6.32 Testing & Debugging Custom Commands

### Unit Test Pattern
```python
# test_my_command.py
import unittest
from my_command import MyCommand

class TestMyCommand(unittest.TestCase):
    def test_streaming(self):
        cmd = MyCommand()
        records = [{'src_ip': '1.2.3.4', 'bytes': 100}]
        results = list(cmd.stream(records))
        self.assertIn('new_field', results[0])
```

### Debug in Splunk
```spl
# See command output
| my_command | head 5

# Debug: see all fields
| my_command | fields *

# Check errors
index=_internal sourcetype=splunkd component=ScriptRunner
```

### Common Issues
| Issue | Cause | Fix |
|-------|-------|-----|
| Command not found | `commands.conf` not deployed | Deploy to all search heads/indexers |
| `distributed=true` but runs on SH | Missing `streaming=true` | Add `streaming=true` |
| OOM on reporting | High cardinality | Add `maxinputs` or pre-aggregate |
| Checkpoint not persisting | Wrong path | Use `$SPLUNK_HOME/var/lib/splunk/modinputs/checkpoints` |

---

## 6.33 What's Next

- **Chapter 7**: Performance, Reference & Cheat Sheets
---

# Chapter 7 — Performance, Reference & Cheat Sheets

**Part:** VII — Performance & Optimization  
**Type:** Reference

> **Goal**: Make searches fast. Quick lookup for decisions, syntax differences, and anti-patterns.

---

## 7.1 How Splunk Stores Data: tsidx Files

```
Index Structure:
━━━━━━━━━━━━━━━━━
Index (e.g., windows)
    ├── cold/         (older, compressed)
    └── frozen/       (archived/deleted)

Each Bucket:
━━━━━━━━━━━━━━━━━
bucket_123/
    ├── journal.gz      # Raw events (_raw)
    ├── tsidx/          # Inverted index (time-series index)
    │   ├── _time.tsidx
    │   ├── host.tsidx
    │   ├── source.tsidx
    │   ├── sourcetype.tsidx
    │   └── <indexed_field>.tsidx
    └── metadata/       # Bucket info
```

### tsidx = Time Series Index
- **Inverted index**: term → list of event IDs
- One tsidx per **indexed field**
- Enables O(1) term lookup → event retrieval

---

## 7.2 Indexed Fields vs Search-Time Fields: Performance Impact

| Aspect | Indexed Field | Search-Time Field |
|--------|---------------|-------------------|
| **Storage** | In tsidx | Not in tsidx |
| **tstats** | ✅ Supported | ❌ Not supported |
| **walklex** | ✅ Visible | ❌ Not visible |
| **Filter speed** | Sub-second (tsidx lookup) | Slower (scan _raw) |
| **Index size** | Increases | No impact |
| **Schema change** | Re-index required | Config reload |
| **Use case** | High-cardinality, frequent filter | Everything else |

### How to Check If Field Is Indexed
```spl
# If this works → indexed
| tstats count WHERE index=windows BY src_ip

# If error → search-time only
| tstats count WHERE index=windows BY CommandLine
```

---

## 7.3 `tstats`: TSIDX-Based Statistics

**Classification**: 🔴 REPORTING (but uses tsidx, not raw events)

### Syntax
```spl
# Basic count by indexed field
| tstats count WHERE index=windows BY host

# Multiple aggregations
| tstats count, sum(bytes) AS total_bytes WHERE index=network BY src_ip, dest_ip

# Time-series (SPL2 exclusive: span in tstats)
| tstats count WHERE index=windows BY _time span=1h

# With WHERE clause (indexed fields only!)
| tstats count WHERE index=windows host=DC01 BY user
```

### tstats vs stats

| Aspect | `tstats` | `stats` |
|--------|----------|---------|
| Data source | tsidx (indexed fields only) | Raw events + search-time fields |
| Speed | 10-1000x faster | Baseline |
| Field support | Indexed only | All fields |
| `WHERE` clause | Indexed fields only | Any field |
| `BY` clause | Indexed fields only | Any field |
| Time range | `WHERE earliest=...` | `earliest=...` |

### When to Use `tstats`
- High-volume indexes (billions of events)
- Indexed fields only (`host`, `source`, `sourcetype`, custom indexed)
- Count/sum/avg/dc on indexed fields
- Time-series on `_time`

### When NOT to Use `tstats`
- Need search-time fields (`user`, `CommandLine`, `EventCode`)
- Need `rex`/`eval`/`lookup` before aggregation
- Low-volume ad-hoc searches

---

## 7.4 `walklex`: Exploring the Lexicon

```spl
# List all terms in a field's tsidx
| walklex index=windows type=field host

# Count unique terms
| walklex index=windows type=field host | stats count

# Find terms matching pattern
| walklex index=windows type=field host prefix="DC"
```

**Output**:
```
term    count
DC01    1250000
DC02    980000
WEB01   450000
```

**Use cases**:
- Discover indexed field values without scanning events
- Cardinality estimation
- Validate index-time extraction

---

## 7.5 Search Modes: Fast, Smart, Verbose

| Mode | Behavior | Use For |
|------|----------|---------|
| **Fast** | No field extraction, no lookups | `tstats`, `stats`, counting |
| **Smart** | Extract fields only when referenced | Default for most searches |
| **Verbose** | Extract ALL fields, all lookups | Debugging, field discovery |

### Setting Mode
```spl
# In search bar: dropdown
# In savedsearches.conf:
dispatch.search_mode = fast

# In REST API:
POST /services/search/jobs { search_mode: "fast" }
```

### Performance Impact
```
Verbose > Smart > Fast
    │        │        │
    ▼        ▼        ▼
Most      Selective Least
extraction extraction extraction
```

---

## 7.6 Filtering Early: The Cardinality Principle

### Golden Rule
```
Filter as early as possible with the most selective criteria.
```

### Cardinality Hierarchy (Most → Least Selective)
```
1. _time (earliest/latest)           → Bucket elimination
2. index                              → Index elimination
3. sourcetype                         → Bucket elimination (often)
4. source                             → Bucket elimination
5. host                               → Bucket elimination
6. Custom indexed fields              → tsidx lookup
7. Search-time fields (user, EventCode) → _raw scan
8. Keywords in _raw                   → Full _raw scan
```

### Example: Good vs Bad

```spl
# BAD: Filter late, broad first
index=* 
| search user=admin
| search EventCode=4625

# GOOD: Filter early, selective first
index=windows earliest=-1h sourcetype=WinEventLog:Security
| search EventCode=4625 user=admin
```

---

## 7.7 `stats` vs `eventstats` vs `streamstats` Memory

| Command | Memory Pattern | Risk |
|---------|----------------|------|
| `stats` | O(groups) | High if high cardinality `BY` |
| `eventstats` | O(groups) + O(events) | Very high |
| `streamstats` | O(window) or O(events) | Low (windowed) / Medium (global) |

### High-Cardinality Danger
```spl
# DANGEROUS: CommandLine has millions of unique values
| stats values(CommandLine) BY user

# SAFER: Limit cardinality
| stats dc(CommandLine) AS unique_cmds BY user
| where unique_cmds < 1000
```

---

## 7.8 High-Cardinality Fields: `values`, `list`, `dc`

| Function | Memory | Use When |
|----------|--------|----------|
| `count()` | O(1) | Always safe |
| `sum()` / `avg()` | O(1) | Always safe |
| `dc()` | O(unique) | Moderate cardinality |
| `estdc()` | O(1) | High cardinality (approximate) |
| `values()` | O(unique) | Low cardinality only |
| `list()` | O(events) | Avoid in production |

### Safe Patterns
```spl
# Instead of values(CommandLine)
| stats dc(CommandLine) AS unique_cmds BY user
| where unique_cmds > 100

# Sample instead of list
| stats count, first(CommandLine) AS sample_cmd BY user
```

---

## 7.9 Summary Indexing & `sistats`

```spl
# Hourly summary
| tstats count WHERE index=windows BY host, user _time span=1h
| sistats count BY host, user
| collect index=summary addtime=t marker="report=hourly_auth"

# Query summary (fast!)
| stats count BY host, user
```

**Benefit**: Pre-aggregated data → instant dashboards.

---

## 7.10 Data Model Acceleration

```spl
# Accelerate datamodel
| datamodel Authentication Authentication search
| where earliest=-24h
| stats count BY user, action

# Requires: Datamodel acceleration enabled in UI
# Stores tsidx for datamodel fields
```

---

## 7.11 Search Job Inspector: Reading the Metrics

```spl
# In search bar: Job ▸ Inspect Job
# Or: | rest /services/search/jobs | fields sid, scanCount, eventCount, resultCount, runDuration
```

### Key Metrics

| Metric | Meaning | Target |
|--------|---------|--------|
| `scanCount` | Events read from disk | Minimize |
| `eventCount` | Events after filtering | Minimize |
| `resultCount` | Final output rows | As needed |
| `runDuration` | Total search time | < 30s interactive |
| `command.search.kv` | KV extraction time | Low |
| `command.search.typer` | Event typing time | Low |

### Optimization Checklist from Inspector
- [ ] `scanCount` ≈ `eventCount` (not 1000x)
- [ ] No `command.search.rawdata` dominating time
- [ ] `dispatch.stream.local` not excessive (centralized commands)
- [ ] `resultCount` reasonable for use case

---

## 7.12 Optimization Checklist

### Query Design
- [ ] Use `earliest`/`latest` (not `where _time>`)
- [ ] Specify `index=` (not `index=*`)
- [ ] Filter on indexed fields first (`host`, `sourcetype`, `source`)
- [ ] Use `tstats` for indexed-field aggregations
- [ ] Avoid `join`/`append` (use `stats` + `eval`)
- [ ] Limit `values()`/`list()`/`dc()` on high-cardinality fields

### Pipeline Order
- [ ] Generating → Distributed Streaming → Centralized Streaming → Reporting
- [ ] `sort`/`dedup`/`head` as late as possible
- [ ] `eval`/`rex` after filtering (not before)

### Search Mode
- [ ] Fast mode for `tstats`/`stats`/`chart`
- [ ] Smart mode for field-heavy searches
- [ ] Verbose only for debugging

### Infrastructure
- [ ] Index-time extraction for high-value filter fields
- [ ] Data model acceleration for common dashboards
- [ ] Summary indexing for recurring reports
- [ ] Partition indexes by data source/retention

---

## 7.13 Reference: Decision Tables & Cheat Sheets

### 7.13.1 `search` vs `where` vs `WHERE` Decision Table

| Question | Answer | Use |
|----------|--------|-----|
| Simple field=value? | Yes | `search field=value` (or implicit) |
| Keyword in `_raw`? | Yes | `search "keyword"` |
| Wildcard in field? | Yes | `search field="prefix*"` |
| Field A = Field B? | Yes | `where fieldA=fieldB` |
| Arithmetic/comparison? | Yes | `where bytes > 1000000` |
| Complex boolean? | Yes | `where (A AND B) OR C` |
| Regex match? | Yes | `where match(field, "regex")` |
| SQL-style pattern? | Yes | `WHERE field LIKE "prefix%"` |
| Need `IN` list? | Yes | Both support `field IN (...)` |
| Field might not exist? | `NOT field=value` | Matches missing field |
| Field must exist? | `field!=value` | Only matches existing field |

---

### 7.13.2 Wildcard & Pattern Matching Cheat Sheet

#### `search` Command (Glob-style)
| Pattern | Matches | Example |
|---------|---------|---------|
| `*` | Any chars | `host="DC*"` |
| `?` | Single char | `host="DC0?"` |
| `[abc]` | Char class | `host="DC[012]"` |

#### `WHERE` / `where` / `LIKE` (SQL-style)
| Pattern | Matches | Example |
|---------|---------|---------|
| `%` | Any chars | `WHERE host LIKE "DC%"` |
| `_` | Single char | `WHERE host LIKE "DC0_"` |
| `[abc]` | Char class | `WHERE host LIKE "DC[012]"` |
| `ESCAPE '\'` | Literal `%`/`_` | `WHERE field LIKE "100\%" ESCAPE '\'` |

#### `match()` Function (Regex)
| Pattern | Meaning |
|---------|---------|
| `(?i)` | Case-insensitive |
| `^` | Start of string |
| `$` | End of string |
| `\b` | Word boundary |
| `\d` | Digit |
| `\w` | Word char |
| `\s` | Whitespace |

---

### 7.13.3 Regex Syntax: SPL vs SPL2

| Feature | SPL `regex` | SPL2 `match()` |
|---------|-------------|----------------|
| Command | `\| regex field="pattern"` | `where match(field, "pattern")` |
| Delimiter | Quotes | Quotes |
| Case-insensitive | `(?i)` in pattern | `(?i)` in pattern |
| Anchored | No (unanchored) | No (unanchored) |
| Anchored explicitly | `^pattern$` | `^pattern$` |
| Default field | `_raw` | Must specify field |

**Migration**:
```spl
# SPL
| regex CommandLine="(?i)powershell"

# SPL2
| where match(CommandLine, "(?i)powershell")
# OR
WHERE match(CommandLine, "(?i)powershell")
```

---

### 7.13.4 Aggregation Function Quick Reference

| Function | Alias | Input | Output | Memory |
|----------|-------|-------|--------|--------|
| `count()` | `count` | Events | Number | O(1) |
| `count(X)` | — | Field | Non-null count | O(1) |
| `sum(X)` | — | Numeric | Number | O(1) |
| `avg(X)` | — | Numeric | Number | O(1) |
| `min(X)` | — | Any | Min value | O(1) |
| `max(X)` | — | Any | Max value | O(1) |
| `dc(X)` | `distinct_count(X)` | Field | Unique count | O(unique) |
| `estdc(X)` | — | Field | Est. unique | O(1) |
| `values(X)` | — | Field | Multivalue (distinct) | O(unique) |
| `list(X)` | — | Field | Multivalue (ordered) | O(events) |
| `first(X)` | — | Field | First value | O(1) |
| `last(X)` | — | Field | Last value | O(1) |
| `earliest(X)` | — | Time field | Earliest time | O(1) |
| `latest(X)` | — | Time field | Latest time | O(1) |
| `range(X)` | — | Numeric | Max-min | O(1) |
| `stdev(X)` | — | Numeric | Std dev | O(1) |
| `perc<N>(X)` | — | Numeric | Nth percentile | O(1) |

**SPL2**: All functions require `()` — e.g., `count()`, `sum(bytes)`.

---

### 7.13.5 Streaming Command Options Quick Reference

#### `streamstats`
```spl
| streamstats
    [current=true|false]           # Include current event
    [window=5]                     # Event count window
    [time_window=5m]               # Time window (SPL only)
    [global=true|false]            # Shared window across BY
    [reset_before="(cond)"]        # Reset before event
    [reset_after="(cond)"]         # Reset after event
    [reset_on_change=true|false]   # Reset on BY change
    [allnum=true|false]            # Numeric safety (SPL only)
    <stats-func> [BY field-list]
```

#### `eventstats`
```spl
| eventstats <stats-func> [BY field-list]
```

#### `autoregress`
```spl
| autoregress <field> [AS <newfield>] [p=1|2|3...|1-3]
```

#### `delta`
```spl
| delta <field> [AS <newfield>] [p=1]
```

---

### 7.13.6 Time Window Cheat Sheet

| Need | SPL | SPL2 |
|------|-----|------|
| Search time range | `earliest=-1h latest=now` | `WHERE earliest=-1h AND latest=now` |
| Bucket by time | `bin _time span=10m` | `span=10m` in `stats`/`GROUP BY` |
| Time series | `timechart span=1h count` | `timechart span=1h count()` |
| Running window (events) | `streamstats window=10` | `streamstats window=10` |
| Running window (time) | `streamstats time_window=5m` | Not yet in SPL2 |
| Rolling avg after timechart | `streamstats window=6 current=f avg()` | Same |

#### Relative Time Specifiers
| Spec | Meaning |
|------|---------|
| `-15m` | 15 minutes ago |
| `-1h` | 1 hour ago |
| `-24h` | 24 hours ago |
| `-7d` | 7 days ago |
| `-1h@h` | Hour boundary |
| `-1d@d` | Day boundary |
| `now` | Search start time |

---

### 7.13.7 Command Classification Quick Lookup

| Command | Class | Distributed? | Memory | Pipeline OK? |
|---------|-------|--------------|--------|--------------|
| `search` | 🟣 | ✅ | — | ✅ |
| `from` | 🟣 | ✅ | — | ✅ (EP/IP) |
| `where` | 🟢 | ✅ | O(1) | ✅ |
| `eval` | 🟢 | ✅ | O(1) | ✅ |
| `rex` | 🟢 | ✅ | O(1) | ✅ |
| `fields` | 🟢 | ✅ | O(1) | ✅ |
| `rename` | 🟢 | ✅ | O(1) | ✅ |
| `lookup` | 🟢/🟡 | ✅* | O(lookup) | ✅ |
| `streamstats` | 🟢/🟡 | ✅ | O(window) | ✅ |
| `eventstats` | 🟡 | ❌ | O(groups) | ✅ |
| `autoregress` | 🟢 | ✅ | O(1) | ✅ |
| `delta` | 🟢 | ✅ | O(1) | ✅ |
| `sort` | 🟡 | ❌ | O(n) | ⚠️ |
| `head` | 🟡 | ❌ | O(n) | ⚠️ |
| `dedup` | 🟡 | ❌ | O(unique) | ⚠️ |
| `stats` | 🔴 | ❌ | O(groups) | ❌ |
| `chart` | 🔴 | ❌ | O(groups) | ❌ |
| `timechart` | 🔴 | ❌ | O(groups) | ❌ |
| `join` | 🟠 | ❌ | O(subsearch) | ❌ |
| `route` | 🔵 | N/A | — | ✅ (EP/IP) |
| `thru` | 🔵 | N/A | — | ✅ (EP/IP) |
| `branch` | 🔵 | N/A | — | ✅ (EP/IP) |

---

### 7.13.8 SPL → SPL2 Migration Cheat Sheet

| SPL | SPL2 Pipeline | SPL2 Structured |
|-----|---------------|-----------------|
| `index=foo` | `search index=foo` | `FROM foo` |
| `field=value` | `search field=value` | `WHERE field=value` |
| `field!=value` | `search field!=value` | `WHERE field!=value` |
| `field=*` | `search field="*"` | `WHERE field LIKE "%"` |
| `field="prefix*"` | `search field="prefix*"` | `WHERE field LIKE "prefix%"` |
| `regex field="..."` | `\| where match(field, "...")` | `WHERE match(field, "...")` |
| `\| stats count BY f` | `\| stats count() BY f` | `GROUP BY f SELECT count()` |
| `\| stats sum(x) AS s` | `\| stats sum(x) AS s` | `SELECT sum(x) AS s` |
| `\| sort -count` | `\| sort -count` | `ORDER BY count DESC` |
| `\| head 10` | `\| head 10` | `LIMIT 10` |
| `\| fields a b` | `\| fields a, b` | `SELECT a, b` |
| `\| rename a AS b` | `\| rename a AS b` | `SELECT a AS b` |
| `\| bin _time span=1h` | `\| bin _time span=1h` | `GROUP BY span(_time, 1h)` |
| `\| timechart span=1h c` | `\| timechart span=1h c()` | `GROUP BY span(_time, 1h)` |

---

### 7.13.9 Pipeline vs Search Context Behavior

| Command | Search Context | Pipeline (EP/IP) Context |
|---------|----------------|--------------------------|
| `where` | Filters results | **Drops event** (not indexed) |
| `eval _raw=...` | Modifies result | **Modifies stored event** |
| `fields - x` | Hides field | **Removes field** from event |
| `dedup` | Removes from results | **Removes from pipeline** |
| `stats` | Summarizes results | **Summarizes** (can reduce volume) |
| `route` | ❌ Not available | Diverts subset to another path |
| `thru` | ❌ Not available | Copies + continues |
| `branch` | ❌ Not available | Splits into independent paths |

---

### 7.13.10 Performance Decision Tree

```
START: Need to search data?
    │
    ├─ YES → What fields to filter?
    │         │
    │         ├─ _time, index, host, sourcetype, source
    │         │     → Use in search/WHERE clause (INDEXED)
    │         │
    │         └─ Custom fields (user, EventCode, etc.)
    │               → Search-time extraction
    │               → Filter AFTER indexed fields
    │
    ├─ Need aggregation?
    │         │
    │         ├─ Indexed fields only?
    │         │     → Use tstats (FASTEST)
    │         │
    │         └─ Search-time fields needed?
    │               → stats (after filtering)
    │
    ├─ Need sequence detection?
    │         │
    │         ├─ Per-event state?
    │         │     → streamstats (windowed)
    │         │
    │         ├─ Compare to group aggregate?
    │         │     → eventstats
    │         │
    │         └─ Previous event value?
    │               → autoregress / delta
    │
    └─ Need ingestion processing?
              │
              ├─ Filter/drop? → where in pipeline
              ├─ Mask? → eval _raw=replace in pipeline
              ├─ Route? → route/thru/branch in pipeline
              └─ Enrich? → lookup in pipeline
```

---

### 7.13.11 Common Mistakes & Anti-Patterns

| Mistake | Why Wrong | Fix |
|---------|-----------|-----|
| `index=* \| search foo` | Scans all indexes | `index=specific \| search foo` |
| `where field=*` | `where` doesn't support `*` | `search field="*"` or `WHERE field LIKE "%"` |
| `search field1=field2` | Can't compare fields | `where field1=field2` |
| `NOT field=value` for "not equal" | Also matches missing field | Use `field!=value` if field must exist |
| `head 10 \| sort -count` | Sorts only 10 events | `sort -count \| head 10` |
| `stats count BY field \| where field=value` | `field` not in stats output | Filter BEFORE stats |
| `values(high_card_field)` | OOM risk | Use `dc()` or `estdc()` |
| `join` for enrichment | Slow, subsearch limits | Use `lookup` |
| `transaction` on high volume | OOM, slow | Use `streamstats` alternative |
| `eval` before filter | Wasted computation | Filter FIRST, then eval |
| `sort` without `0` | Default limit 10000 | Use `sort 0 _time` for full sort |

---

### 7.13.12 Glossary

| Term | Definition |
|------|------------|
| **Event** | Single record with `_raw` + metadata fields |
| **Index** | Physical storage bucket for events |
| **tsidx** | Time-series index (inverted index per field) |
| **Indexed field** | Field in tsidx (fast filter, `tstats` compatible) |
| **Search-time field** | Extracted at search from `_raw` (flexible) |
| **Pipeline** | Commands connected by `\|` |
| **Generating command** | Creates event stream (`search`, `from`, `inputlookup`) |
| **Streaming command** | Event → event, O(1) memory (`eval`, `rex`, `where`) |
| **Centralized streaming** | Event → event, needs global view (`sort`, `dedup`) |
| **Reporting command** | Events → summary (`stats`, `chart`, `timechart`) |
| **Orchestrating command** | Controls flow (`join`, `route`, `branch`) |
| **Partition** | EP/IP: subset of data entering pipeline (UI config) |
| **Cardinality** | Number of unique values in a field |
| **High cardinality** | Many unique values (e.g., `CommandLine`, `session_id`) |
| **Low cardinality** | Few unique values (e.g., `host`, `action`, `LogonType`) |
| **SPL** | Search Processing Language (traditional) |
| **SPL2** | SPL version 2 (pipeline + structured syntax) |
| **EP** | Edge Processor (ingestion at edge) |
| **IP** | Ingest Processor (ingestion in cloud) |

---

### 7.13.13 File Inventory

```
Spl/
├── README.md                      # Overview & navigation
├── INDEX.md                       # Complete table of contents
└── spl.md                         # THE reference: all 7 chapters + EP/IP appendix (this file)
    └── labs/
        ├── data/auth_events.csv
        ├── 01-search-vs-where/
        ├── 02-command-execution/
        ├── 03-statistical-commands/
        └── 04-spl2-and-pipelines/
```

---

### 7.13.14 Version History

| Version | Date | Changes |
|---------|------|---------|
| 2.0 | 2026 | Complete restructure with classification taxonomy, SPL2, EP/IP, SOC patterns |
| 1.0 | 2024 | Original chapter-based format |

---

### 7.13.15 Contributing

Found an error? Missing command? Want to add a detection pattern?

1. Fork the repo
2. Edit the relevant `Chapter*.md` file
3. Submit PR with description of change

**Style guide**:
- Use classification badges (🟢🟡🔴🟣🟠🔵⚪)
- Include both SPL and SPL2 syntax
- Explain WHY, not just syntax
- Map to MITRE ATT&CK for detections
- Performance implications noted
---

# Appendix A — SPL2 Edge Processor Deep Dive

> Detailed pipeline-design reference with official Splunk documentation links. Expands Chapter 6.


## Purpose

This note explains how to design SPL2 pipelines for Splunk Edge Processor in a systematic way.

The focus is not on memorizing commands. The focus is understanding:

1. What happens to an event at each stage.
2. Which commands keep an event, remove it, change it, copy it, or redirect it.
3. Where filtering should happen.
4. How to choose between `where`, `route`, `thru`, `branch`, `dedup`, `stats`, and `if`.
5. How partitioning in the Edge Processor builder relates to `from $source`.
6. How to design a pipeline that is correct, understandable, and avoids unnecessary processing.

Splunk's current documentation describes an Edge Processor pipeline as an SPL2 module containing a `$pipeline` statement. A pipeline uses `from $source`, optional processing commands, and `into $destination`. The subset processed by `from $source` is determined by the **partition configured in the pipeline builder**. The builder also configures destinations used by `into`. [Official documentation](https://help.splunk.com/en/splunk-cloud-platform/process-data-at-the-edge/use-edge-processors-for-splunk-cloud-platform/working-with-pipelines/edge-processor-pipeline-syntax)

---

# 1. The first thing to understand: a pipeline has two configuration layers

An Edge Processor pipeline has configuration outside the SPL2 body and processing inside the SPL2 body.

## Layer 1 — Pipeline configuration in the builder

The Edge Processor UI asks you to configure things such as:

- Partition
- Sample data
- Destination

The **partition** defines the subset of incoming data that this particular pipeline receives.

The **destination** defines where `into $destination` sends the processed data.

For example:

```text
Incoming data
      |
      v
+------------------+
| Pipeline         |
| partition        |
| host = server01  |
| sourcetype=firewall
+------------------+
      |
      v
Only selected data enters this pipeline
```

Current Splunk documentation says that when creating an Edge Processor pipeline, you must specify the subset of received data to process by defining a partition in the pipeline builder. [Official documentation](https://help.splunk.com/en/splunk-cloud-platform/process-data-at-the-edge/use-edge-processors-for-splunk-cloud-platform/process-data-using-pipelines/filter-and-mask-data-using-an-edge-processor)

## Layer 2 — SPL2 pipeline body

The SPL2 then looks like:

```spl
import route from /splunk/ingest/commands

$pipeline = | from $source
    | <processing commands>
    | into $destination;
```

The partition is not normally written into the `$pipeline` statement itself. `$source` represents the subset selected by the partition configured in the pipeline builder. [Official documentation](https://help.splunk.com/en/data-management/process-data-at-the-edge/use-edge-processors-for-splunk-enterprise/10.4/working-with-pipelines/edge-processor-pipeline-syntax)

---

# 2. Why the builder asks for a partition

Suppose you enter:

```spl
import route from /splunk/ingest/commands

$pipeline = | from $source
    | eval _raw=replace(_raw, /CreditCard=[0-9]+/, "CreditCard=XXXXXXXXXXX")
    | into $destination;
```

and the Edge Processor builder says something like:

> Configure the pipeline to specify a subset of data to process.

That message is referring to the **pipeline partition**, not to the `route` statement.

You need to configure the partition in the UI.

For example:

```text
Pipeline builder
    |
    +-- Partition
    |      |
    |      +-- Field: sourcetype
    |      +-- Action: Keep
    |      +-- Operator: =
    |      +-- Value: syslog
    |
    +-- Destination
           |
           +-- Splunk platform
```

Then the SPL2 can use:

```spl
$pipeline = | from $source
    | eval ...
    | into $destination;
```

The `from $source` command is the reference to the partition-selected subset. Splunk's current syntax documentation explicitly states that the subset for `from $source` is determined by the pipeline partition configured in the builder. [Official documentation](https://help.splunk.com/en/data-management/process-data-at-the-edge/use-edge-processors-for-splunk-enterprise/10.4/working-with-pipelines/edge-processor-pipeline-syntax)

---

# 3. Pipeline statement requirements: `import`, `$pipeline`, `from $source`, `into $destination`

You currently have:

```spl
/*
A valid SPL2 statement for a pipeline must start with "$pipeline", and include "from $source"
and "into $destination".
*/
```

That comment is too strict.

The **pipeline statement** contains:

```spl
$pipeline = ...
```

but the complete SPL2 module can have an `import` statement before it.

Your own route pipeline correctly starts with:

```spl
import route from /splunk/ingest/commands
```

and then:

```spl
$pipeline = ...
```

Splunk's current route documentation uses exactly this pattern:

```spl
import route from /splunk/ingest/commands
$pipeline = | from $source
...
```

So a better comment is:

```spl
/*
An Edge Processor pipeline contains a $pipeline statement
with from $source and into $destination.
Additional import statements may appear before the $pipeline statement.
*/
```

---

# 4. The complete event-flow model

Think about the pipeline as a series of decisions.

```text
SOURCE
  |
  v
PARTITION
  |
  v
EARLY FILTER
  |
  v
EXTRACTION
  |
  v
REDUCTION
  |
  v
TRANSFORMATION
  |
  v
ENRICHMENT
  |
  v
ROUTING / COPYING
  |
  v
DESTINATION
```

Not every pipeline needs every stage.

The correct question is:

> What does this event need to become before it is sent to the destination?

---

# 5. The most important command classification

## Input and output

```text
from
into
```

## Filter or reduce event count

```text
where
dedup
stats
```

## Parse or extract

```text
rex
spath
```

## Transform an event

```text
eval
replace
rename
fields
if
ocsf
decrypt
```

## Enrich

```text
lookup
```

## Split or copy data flow

```text
route
thru
branch
```

## Expand structured data

```text
expand
flatten
mvexpand
```

This classification is more useful than memorizing syntax without understanding the event flow.

---

# 6. `where` — remove events from the pipeline

## Concept

Use `where` when your question is:

> Should this event continue?

The expression must evaluate to TRUE for the event to continue.

Example:

```spl
| where profile == "linux"
```

means:

```text
profile=linux      -> KEEP
profile=dns        -> DROP
profile=firewall   -> DROP
```

Splunk's current SPL2 documentation states that `where` removes results that do not satisfy the predicate. In Edge Processor pipelines, data that does not match the predicate is not sent to the `into` destination; depending on the partition/default-destination behavior, the data may be dropped or sent to the default destination. [Official documentation](https://help.splunk.com/en/splunk-cloud-platform/search/spl2-search-reference/where-command/where-command-overview-syntax-and-usage)

## Example

```spl
$pipeline = | from $source
    | rex field=_raw /"profile":"(?P<profile>[^"]+)"/
    | where profile == "linux"
    | into $destination;
```

Input:

```text
{"profile":"linux","action":"login"}
{"profile":"dns","action":"query"}
{"profile":"firewall","action":"allow"}
```

Output:

```text
{"profile":"linux","action":"login"}
```

The other two events do not continue.

---

# 7. `where` for a deny rule

If you want:

> Keep everything except debug.

Use:

```spl
| where action != "debug"
```

Example:

```text
login    -> KEEP
logout   -> KEEP
query    -> KEEP
debug    -> DROP
```

This is usually clearer than routing the debug events to a destination that you do not actually need.

---

# 8. `where` for an allow list

Suppose only these event types are useful:

```text
linux
dns
firewall
```

Then:

```spl
| where profile IN ("linux", "dns", "firewall")
```

Data flow:

```text
linux       -> KEEP
dns         -> KEEP
firewall    -> KEEP
windows     -> DROP
test        -> DROP
unknown     -> DROP
```

This is a good pattern when you know exactly what you want to retain.

---

# 9. `where` before expensive processing

Consider this:

```spl
| rex ...
| rex ...
| spath ...
| eval ...
| eval ...
| where action != "debug"
```

A debug event receives all that processing before being removed.

If the debug condition can be identified reliably from the raw event, a better design can be:

```spl
| where NOT match(_raw, /"action"\s*:\s*"debug"/i)
| rex ...
| spath ...
| eval ...
```

Now the unwanted event is removed before the later processing.

The principle is:

```text
cheap high-value filtering
        |
        v
more expensive processing
```

But do not force every filter into a complicated regex. If a field is already available, use the field.

---

# 10. Partition versus `where`

These are different.

## Partition

Configured in the Edge Processor builder.

Question:

> What subset should this pipeline process?

Example:

```text
host = server01
sourcetype = firewall
```

This defines the pipeline's input scope.

## `where`

Written in the pipeline.

Question:

> Which events inside this pipeline should continue?

Example:

```spl
| where action != "debug"
```

So:

```text
PARTITION
"Which data enters this pipeline?"

WHERE
"Which events continue inside this pipeline?"
```

Current Splunk documentation explicitly separates partition configuration from pipeline filtering. [Official documentation](https://help.splunk.com/en/splunk-cloud-platform/process-data-at-the-edge/use-edge-processors-for-splunk-cloud-platform/process-data-using-pipelines/filter-and-mask-data-using-an-edge-processor)

---

# 11. Important current behavior of `where`

Splunk changed how `where` clauses immediately following `from $source` are interpreted.

Before the January 22, 2024 update, some such clauses were treated as partition conditions.

Current Edge Processor behavior treats these as filters in the pipeline body, so excluded data is dropped rather than being automatically sent to the default destination. Splunk recommends moving intended partition conditions into the partition configuration. [Official troubleshooting documentation](https://help.splunk.com/en/splunk-cloud-platform/process-data-at-the-edge/use-edge-processors-for-splunk-cloud-platform/troubleshooting/troubleshoot-the-edge-processor-solution)

Therefore, do not rely on:

```spl
$pipeline = | from $source
    | where host="server01"
```

as a substitute for configuring the pipeline partition.

Configure:

```text
Partition:
host = server01
```

in the builder.

Then use pipeline-level `where` for actual event filtering.

---

# 12. `rex` — extract values from `_raw`

Suppose:

```text
_raw = {"profile":"linux","action":"login"}
```

Use:

```spl
| rex field=_raw /"profile":"(?P<profile>[^"]+)"/
```

Now conceptually:

```text
_raw
profile = linux
```

The field can be used later:

```spl
| where profile == "linux"
```

or:

```spl
| route profile == "linux", [
    | into $linux_destination
]
```

Splunk's Edge Processor documentation uses this workflow: extract the value into a field and then use the extracted field for filtering/routing. [Official documentation](https://help.splunk.com/en/data-management/process-data-at-the-edge/use-edge-processors-for-splunk-cloud-platform/process-data-using-pipelines/filter-and-mask-data-using-an-edge-processor)

---

# 13. `spath` — structured extraction

If the event is structured JSON/XML, consider `spath`.

Example:

```json
{
  "profile": "linux",
  "user": {
    "name": "teja",
    "role": "admin"
  }
}
```

The purpose of `spath` is to work with structured data rather than manually writing regular expressions for every field.

Use:

```text
rex
    for regex-oriented extraction

spath
    for structured JSON/XML extraction
```

Do not use regex for structured parsing just because regex can technically parse it.

---

# 14. `eval` — create or change fields

Examples:

```spl
| eval severity="high"
```

```spl
| eval total_bytes = bytes_in + bytes_out
```

```spl
| eval category = if(status >= 500, "server_error", "normal")
```

Your masking pattern is also `eval`:

```spl
| eval _raw=replace(
    _raw,
    /CreditCard=[0-9]+/,
    "CreditCard=XXXXXXXXXXX"
)
```

---

# 15. `replace()` — mask or rewrite text

The `replace()` function is used inside `eval`.

Example:

```spl
| eval _raw=replace(
    _raw,
    /CreditCard=[0-9]+/,
    "CreditCard=XXXXXXXXXXX"
)
```

Input:

```text
user=teja CreditCard=4111111111111111
```

Output:

```text
user=teja CreditCard=XXXXXXXXXXX
```

For JSON:

```spl
| eval _raw=replace(
    _raw,
    /"password":"[^"]*"/,
    "\"password\":\"xxxxxxxx\""
)
```

Input:

```json
{"user":"teja","password":"Secret123"}
```

Output:

```json
{"user":"teja","password":"xxxxxxxx"}
```

Keep the field name unchanged when the goal is masking only.

---

# 16. Your current masking rule has a correction

You currently have:

```spl
| eval _raw=replace(
    _raw,
    /"credit_card":"[0-9]+"/,
    "card_number=XXXXXXXXXXX"
)
```

This changes:

```text
"credit_card":"123456789"
```

into:

```text
card_number=XXXXXXXXXXX
```

That changes the structure as well as the value.

If you only want masking:

```spl
| eval _raw=replace(
    _raw,
    /"credit_card":"[0-9]+"/,
    "\"credit_card\":\"XXXXXXXXXXX\""
)
```

Now:

```text
"credit_card":"123456789"
```

becomes:

```text
"credit_card":"XXXXXXXXXXX"
```

---

# 17. `route` — send a subset down another path

Use `route` when your question is:

> Does this subset need a different path or destination?

Syntax:

```spl
| route <predicate>, [
    | into $destination2
]
```

Splunk's current documentation gives the syntax:

```spl
| route <predicate>, [ | into $destination2 ]
```

and explains that `route` creates an additional path, selects a subset, and diverts that subset to the new path. [Official documentation](https://help.splunk.com/en/splunk-cloud-platform/process-data-at-the-edge/use-edge-processors-for-splunk-cloud-platform/route-data-using-pipelines/process-a-subset-of-data-using-an-edge-processor)

---

# 18. Example: Linux to another destination

```spl
| route profile == "linux", [
    | into $linux_destination
]
| into $default_destination;
```

Data flow:

```text
              events
                |
              route
             /     \
         linux     other
           |         |
           v         v
        linux      default
      destination destination
```

The Linux subset is diverted.

The other events continue through the main path.

---

# 19. Multiple `route` commands

For your use case:

```spl
| route profile == "linux", [
    | into $linux_destination
]

| route profile == "dns", [
    | into $dns_destination
]

| route profile == "firewall", [
    | into $firewall_destination
]

| into $default_destination;
```

Flow:

```text
ALL
 |
 +--> linux --> linux_destination
 |
 +--> remaining
        |
        +--> dns --> dns_destination
        |
        +--> remaining
               |
               +--> firewall --> firewall_destination
               |
               +--> remaining --> default_destination
```

Splunk explicitly documents that `route`, `thru`, and `branch` can be used multiple times and can be nested or sequential. [Official documentation](https://help.splunk.com/en/splunk-cloud-platform/process-data-at-the-edge/use-edge-processors-for-splunk-cloud-platform/route-data-using-pipelines/routing-data-in-the-same-edge-processor-pipeline-to-different-actions-and-destinations)

---

# 20. `index=` assignment: quote literal string values

You wrote:

```spl
| eval index=linux
```

Use:

```spl
| eval index="linux"
```

because `linux` here is intended to be a literal string value.

For example:

```spl
| route profileTest == "linux", [
    | eval index="linux"
    | into $destination2
]
```

This is the clearer and correct form for assigning a literal index name.

---

# 21. `thru` — make an additional copy and continue

Use `thru` when you want:

> An extra copy goes somewhere, but the original event continues through the main path.

Example:

```spl
| thru [
    | into $archive_destination
]
| into $main_destination;
```

Flow:

```text
                 event
                   |
                  thru
                /     \
             COPY     ORIGINAL
               |          |
               v          v
            archive     continue
                           |
                           v
                         main
```

Splunk describes `thru` as creating an additional path, sending a complete copy there, and allowing the original data to continue downstream. [Official documentation](https://help.splunk.com/en/data-management/process-data-at-the-edge/use-edge-processors-for-splunk-enterprise/10.4/route-data-using-pipelines/process-a-copy-of-data-using-an-edge-processor)

---

# 22. The position of `thru` is important

Consider:

```spl
| mask
| thru [
    | into $archive
]
| route profile == "linux", [...]
```

The archive receives the events after masking and before routing.

Conceptually:

```text
mask
 |
 +--> archive
 |
 +--> routes
```

Now compare:

```spl
| mask
| route profile == "linux", [...]
| thru [
    | into $archive
]
| into $default;
```

Now Linux events have already been diverted.

The `thru` only sees the remaining main-path data.

Therefore:

> A `thru` copies whatever reaches the point where `thru` is placed.

---

# 23. `branch` — create multiple complete paths

Use `branch` when you want:

> Every event entering the branch should be copied into multiple independent paths.

Example:

```spl
$pipeline = | from $source
    | branch
        [
            | into $destination1
        ],
        [
            | into $destination2
        ];
```

Flow:

```text
              ALL EVENTS
                   |
                branch
               /      \
              /        \
             v          v
         destination1 destination2
```

Splunk documents that `branch` creates two or more paths and sends a complete copy of the data to each path. [Official documentation](https://help.splunk.com/en/splunk-enterprise/process-data-at-the-edge/use-edge-processors-for-splunk-enterprise/10.2/route-data-using-pipelines/process-multiple-copies-of-data-using-an-edge-processor)

---

# 24. `route` vs `thru` vs `branch`

| Command | Event flow | Use it when |
|---|---|---|
| `route` | Diverts matching subset | A subset belongs on another path |
| `thru` | Copies the current stream and original continues | You need an extra copy |
| `branch` | Copies the whole input into multiple paths | You need multiple independent full paths |

Remember:

```text
route
    subset -> another path

thru
    copy + original continues

branch
    every event -> multiple paths
```

---

# 25. Example: route + thru

Suppose:

> Linux events go to the Linux destination. Other events stay on the main path. Also archive the remaining main-path data.

```spl
| route profile == "linux", [
    | into $linux_destination
]

| thru [
    | into $archive_destination
]

| into $default_destination;
```

Flow:

```text
ALL
 |
route linux
 |\
 | \ 
 |  +---- remaining
 |
 +---- Linux -> linux_destination

remaining
    |
   thru
  /    \
copy   original
 |         |
 v         v
archive   default
```

This example is useful because it shows that `thru` acts on the data that reaches it.

---

# 26. `branch` + `route`

A common advanced pattern is:

> Create a sanitized copy for the archive, while another copy is independently routed.

Example:

```spl
import route from /splunk/ingest/commands

$pipeline = | from $source

    | eval _raw=replace(
        _raw,
        /"password":"[^"]*"/,
        "\"password\":\"xxxxxxxx\""
    )

    | rex field=_raw /"profile":"(?P<profile>[^"]+)"/

    | branch
        [
            | route profile == "linux", [
                | into $linux_destination
            ]
            | route profile == "dns", [
                | into $dns_destination
            ]
            | into $default_destination
        ],
        [
            | into $archive_destination
        ];
```

Flow:

```text
                 MASKED DATA
                     |
                  branch
                 /      \
                /        \
               v          v
          MAIN COPY    ARCHIVE COPY
             |
           route
          /   |   \
       linux dns  other
```

Because masking happens before the branch, both copies contain the masked version.

---

# 27. `dedup` — remove duplicate events

`dedup` answers a different question:

> Have I already seen an event with this same field-value combination?

Example:

```spl
| dedup event_id
```

Input:

```text
event_id=1001
event_id=1001
event_id=1002
event_id=1003
event_id=1003
```

Result:

```text
event_id=1001
event_id=1002
event_id=1003
```

The current SPL2 `dedup` documentation defines duplicate identity from the specified fields.

---

# 28. Multiple-field `dedup`

```spl
| dedup host, action
```

Uniqueness is based on:

```text
host + action
```

Example:

```text
server1 + login
server1 + login
server1 + logout
server2 + login
server2 + login
```

becomes:

```text
server1 + login
server1 + logout
server2 + login
```

---

# 29. Choose the dedup key carefully

Good candidates include identifiers such as:

```text
event_id
request_id
transaction_id
message_id
```

Bad generic choice:

```spl
| dedup host
```

unless your actual requirement is:

> Keep only one event for every host.

Otherwise you could discard legitimate events.

Also be cautious with:

```spl
| dedup _raw
```

on large streams. The event text itself may need to be retained for duplicate detection, which can increase memory use.

---

# 30. Do not dedup after masking if `_raw` defines uniqueness

Suppose:

```text
request_id=1001 password=ABC
request_id=1001 password=XYZ
```

After masking:

```text
request_id=1001 password=XXXX
request_id=1001 password=XXXX
```

The events become even more similar.

Therefore, if you have a real identifier:

```spl
| dedup request_id
```

is normally better than:

```spl
| dedup _raw
```

---

# 31. `stats` — summarize events

`stats` is not ordinary filtering.

It combines many events into aggregate results.

Example:

```spl
| stats count() BY profile
```

Input:

```text
linux
linux
linux
dns
dns
firewall
```

Result:

```text
profile      count
linux          3
dns            2
firewall       1
```

You no longer have the original six events.

You have summary results.

Current Edge Processor documentation specifically describes aggregation as a way to reduce event volume. [Official documentation](https://help.splunk.com/en/data-management/process-data-at-the-edge/use-edge-processors-for-splunk-cloud-platform/process-data-using-pipelines/aggregate-event-data-using-edge-processor)

---

# 32. `dedup` vs `stats`

```text
dedup
    remove duplicate events

stats
    combine many events into summaries
```

Example:

```spl
| dedup request_id
```

keeps a representative event for each duplicate key.

Example:

```spl
| stats count() BY host
```

creates a new summary result for each host.

---

# 33. When to use `stats`

Use it when the downstream system needs a summary rather than every raw event.

Example:

```text
Need:
"bytes sent by host"

Do:
stats sum(bytes) BY host
```

Do not use it when the SOC needs individual evidence such as:

```text
authentication event
process creation event
network connection event
file creation event
```

unless you intentionally want only aggregated information.

---

# 34. `if` — conditional processing

`if` is useful when you want different processing but do not necessarily need separate destinations.

Example:

```spl
| if (profile == "linux") [
    | eval index="linux"
]
elseif (profile == "dns") [
    | eval index="dns"
]
elseif (profile == "firewall") [
    | eval index="firewall"
]
else [
    | eval index="other"
]
| into $destination;
```

Conceptually:

```text
               all events
                   |
                   v
                  if
              /    |    \
           linux  dns  firewall
             |     |      |
             +-----+------+
                    |
                    v
              same destination
```

The event is being processed differently, not necessarily sent through a different destination.

Splunk documents the current SPL2 `if` command as conditional processing with `if`, `elseif`, and `else` paths. [Official documentation](https://help.splunk.com/en/splunk-cloud-platform/search/spl2-search-reference/if-command/if-command-overview-syntax-and-usage)

---

# 35. `if` vs `route`

Use `if` when you want:

```text
"How should this event be changed?"
```

Use `route` when you want:

```text
"Where should this subset go?"
```

Example:

```spl
if profile == "linux"
    -> eval index="linux"
```

versus:

```spl
route profile == "linux"
    -> into $linux_destination
```

---

# 36. `fields` — remove fields, not events

Example:

```spl
| fields - profile, action
```

This does not remove the event.

Before:

```text
_raw
profile
action
host
```

After:

```text
_raw
host
```

So:

```text
where
    removes unwanted EVENTS from the continuing pipeline

fields
    removes unwanted FIELDS from an event
```

---

# 37. Temporary field cleanup

You might extract a field only for routing:

```spl
| rex field=_raw /"profile":"(?P<profile>[^"]+)"/
```

and then use:

```spl
| route profile == "linux", [
    | ...
]
```

If the field is not useful downstream, you can remove it on the appropriate path with `fields`.

Do not remove it if the destination needs it.

---

# 38. `rename` — change field names

Example:

```spl
| rename profileTest AS profile
```

Multiple renames:

```spl
| rename profileTest AS profile, action2 AS action
```

Use this when the field name should change without changing the underlying event meaning.

---

# 39. `lookup` — enrich data

Suppose:

```text
src_ip=10.10.10.20
```

A lookup dataset contains:

```text
ip            asset_type
10.10.10.20   server
10.10.10.30   firewall
```

A lookup can enrich the event:

```text
src_ip=10.10.10.20
asset_type=server
```

Then:

```text
src_ip
  |
lookup
  |
asset_type
  |
route
```

This is useful when the classification needed for routing is not present in the original event.

The lookup dataset has to be imported/configured for the pipeline. [Official documentation](https://help.splunk.com/en/splunk-cloud-platform/process-data-at-the-edge/use-edge-processors-for-splunk-cloud-platform/working-with-pipelines/edge-processor-pipeline-syntax)

---

# 40. `decrypt`

Conceptually:

```text
encrypted field
      |
      v
   decrypt
      |
      v
decrypted field
      |
      v
mask / transform / route
```

This is a specialized command for data that is already encrypted.

It is not a general-purpose encryption command.

---

# 41. `ocsf`

`ocsf` is for converting supported event data into the Open Cybersecurity Schema Framework structure.

Conceptually:

```text
vendor-specific event
        |
        v
      ocsf
        |
        v
normalized security event
```

Use it when you have a real need for schema normalization [using a common field structure].

---

# 42. `expand`, `flatten`, `mvexpand`

These are structural commands and should not be confused.

## `expand`

Used for arrays of objects.

Concept:

```json
[
  {"name":"A","ip":"10.0.0.1"},
  {"name":"B","ip":"10.0.0.2"}
]
```

## `flatten`

Used to promote first-level object values into fields.

Concept:

```text
{
  "name":"server01",
  "ip":"10.0.0.1"
}
```

becomes conceptually:

```text
name=server01
ip=10.0.0.1
```

## `mvexpand`

Works on multivalue fields.

Concept:

```text
iplist = 10.0.0.1, 10.0.0.2, 10.0.0.3
```

can become separate results.

Mental model:

```text
expand
    array/object structure -> expanded results

flatten
    object -> fields

mvexpand
    multivalue field -> multiple results
```

---

# 43. Complete pipeline design pattern

Requirement:

> 1. Select the correct broad data set for the pipeline.
> 2. Drop unwanted events early.
> 3. Extract routing fields.
> 4. Deduplicate only when a real duplicate key exists.
> 5. Mask sensitive values.
> 6. Route Linux, DNS, and Firewall separately.
> 7. Send everything else to a default destination.

### Step 1 — configure the partition in the builder

Example:

```text
Partition:
sourcetype = my_security_logs
```

That is configured in the Edge Processor UI.

### Step 2 — pipeline

```spl
import route from /splunk/ingest/commands

$pipeline = | from $source

    /* 1. Early filtering */
    | where NOT match(_raw, /"action"\s*:\s*"debug"/i)
    | where NOT match(_raw, /"profile"\s*:\s*"test"/i)

    /* 2. Extract only what is needed */
    | rex field=_raw /"profile"\s*:\s*"(?P<profile>[^"]+)"/
    | rex field=_raw /"action"\s*:\s*"(?P<action>[^"]+)"/

    /* 3. Dedup only if the event has a real duplicate key */
    /* | dedup request_id */

    /* 4. Global masking */
    | eval _raw=replace(
        _raw,
        /CreditCard=[0-9]+/,
        "CreditCard=XXXXXXXXXXX"
    )

    | eval _raw=replace(
        _raw,
        /credit_card=[0-9]+/,
        "credit_card=XXXXXXXXXXX"
    )

    | eval _raw=replace(
        _raw,
        /card_number=[0-9]+/,
        "card_number=XXXXXXXXXXX"
    )

    | eval _raw=replace(
        _raw,
        /"credit_card":"[0-9]+"/,
        "\"credit_card\":\"XXXXXXXXXXX\""
    )

    | eval _raw=replace(
        _raw,
        /"password":"[^"]*"/,
        "\"password\":\"xxxxxxxx\""
    )

    | eval _raw=replace(
        _raw,
        /Password=[A-Za-z0-9_@!-]+/,
        "Password=XXXXXXX"
    )

    | eval _raw=replace(
        _raw,
        /password=[A-Za-z0-9_@!-]+/,
        "password=XXXXXXX"
    )

    /* 5. Linux */
    | route profile == "linux", [
        | eval index="linux"
        | into $destination2
    ]

    /* 6. DNS */
    | route profile == "dns", [
        | eval index="dns"
        | into $destination3
    ]

    /* 7. Firewall */
    | route profile == "firewall", [
        | eval index="firewall"
        | into $destination4
    ]

    /* 8. Remaining events */
    | into $destination;
```

---

# 44. What happens to one event?

Suppose the input is:

```json
{
  "profile":"linux",
  "action":"login",
  "password":"Secret123",
  "credit_card":"4111111111111111"
}
```

### Stage 1 — partition

The event must belong to the pipeline's configured partition.

### Stage 2 — early filtering

It is not:

```text
action=debug
```

so it survives.

### Stage 3 — extraction

The pipeline creates:

```text
profile=linux
action=login
```

### Stage 4 — masking

The event becomes:

```json
{
  "profile":"linux",
  "action":"login",
  "password":"xxxxxxxx",
  "credit_card":"XXXXXXXXXXX"
}
```

### Stage 5 — routing

```text
profile == linux
```

is TRUE.

Therefore the event is diverted to:

```text
$destination2
```

and does not continue down the later main-path routes.

---

# 45. What happens to a DNS event?

Input:

```json
{
  "profile":"dns",
  "action":"query",
  "password":"Secret123"
}
```

After extraction:

```text
profile=dns
```

After masking:

```text
password=xxxxxxxx
```

First route:

```text
profile == linux
```

FALSE, so it remains on the main path.

Second route:

```text
profile == dns
```

TRUE.

Therefore:

```text
destination3
```

It is diverted there and does not reach the remaining main-path destination.

---

# 46. What happens to an unknown event?

Input:

```json
{
  "profile":"application",
  "action":"login"
}
```

Linux route:

```text
FALSE
```

DNS route:

```text
FALSE
```

Firewall route:

```text
FALSE
```

It reaches:

```spl
| into $destination
```

Therefore:

```text
unknown -> default destination
```

This is why you should normally have a clear default path.

---

# 47. Dropping a selected event class

Suppose you want to drop:

```text
profile=test
```

and you can identify it from raw data.

Use:

```spl
| where NOT match(_raw, /"profile"\s*:\s*"test"/i)
```

Then:

```text
test     -> DROP
linux    -> continue
dns      -> continue
firewall -> continue
```

This is usually better than sending `test` to a destination you do not need.

---

# 48. Keeping only one class

If you want:

```text
Linux -> keep
Everything else -> drop
```

use:

```spl
| rex field=_raw /"profile"\s*:\s*"(?P<profile>[^"]+)"/
| where profile == "linux"
| into $destination;
```

Do not use `route` unless you actually need another path.

---

# 49. Sending one class somewhere else

If you want:

```text
Linux -> destination2
Everything else -> destination
```

use:

```spl
| route profile == "linux", [
    | into $destination2
]
| into $destination;
```

---

# 50. Dropping one class but keeping another class on a separate destination

Example:

```text
debug   -> DROP
linux   -> destination2
other   -> destination
```

A good design is:

```spl
| where NOT match(_raw, /"action"\s*:\s*"debug"/i)

| rex field=_raw /"profile"\s*:\s*"(?P<profile>[^"]+)"/

| route profile == "linux", [
    | into $destination2
]

| into $destination;
```

Flow:

```text
                 ALL EVENTS
                     |
                     v
               drop debug
                /       \
             debug     remaining
              |            |
             DROP          route
                         /       \
                     linux       other
                       |           |
                       v           v
                    dest2       dest
```

This is a very clean example of **filter first, route second**.

---

# 51. Global masking and routing

Your original goal was:

> Mask the data globally, then route by profile.

A good design is:

```text
             partition
                 |
                 v
          early filtering
                 |
                 v
             extraction
                 |
                 v
            global mask
                 |
                 v
              routing
```

Why?

Because the same sanitized [sensitive values replaced or removed] version is then used by every later path.

---

# 52. If an archive copy is required

Use `thru`:

```spl
| eval _raw=replace(...)
| thru [
    | into $archive_destination
]
| route profile == "linux", [
    | into $linux_destination
]
| into $default_destination;
```

Now the archive receives the masked event before routing changes which path receives it.

---

# 53. If multiple complete copies are required

Use `branch`.

Example:

```spl
| eval _raw=replace(...)
| branch
    [
        | route profile == "linux", [
            | into $linux_destination
        ]
        | into $default_destination
    ],
    [
        | into $archive_destination
    ];
```

Now:

```text
sanitized event
      |
   branch
   /    \
  /      \
main    archive
 |
route
```

---

# 54. Choosing the best command

Use this decision table.

| Requirement | Use |
|---|---|
| "Should this event remain?" | `where` |
| "Remove duplicates?" | `dedup` |
| "Turn many events into a summary?" | `stats` |
| "Send this subset somewhere else?" | `route` |
| "Make an extra copy and continue?" | `thru` |
| "Create multiple complete paths?" | `branch` |
| "Change a field/value?" | `eval` |
| "Mask text in `_raw`?" | `eval` + `replace()` |
| "Extract from raw text?" | `rex` |
| "Parse structured JSON/XML?" | `spath` |
| "Remove fields?" | `fields` |
| "Rename fields?" | `rename` |
| "Change processing based on condition?" | `if` |
| "Add external information?" | `lookup` |
| "Normalize supported data?" | `ocsf` |
| "Decrypt supported data?" | `decrypt` |

---

# 55. Event-count thinking

Another useful mental model is asking:

> Does this command remove events, preserve them, or create copies?

## Usually reduces the number of events

```text
where
dedup
stats
```

## Can create additional output/copies

```text
branch
thru
expand
mvexpand
```

## Normally transforms the existing events

```text
eval
replace
rename
fields
rex
spath
if
decrypt
ocsf
```

## Changes path rather than intentionally making a second copy

```text
route
```

This helps explain why command placement matters.

---

# 56. The "early reduction" design rule

When designing a high-volume pipeline, ask:

1. Can I discard something now?
2. Can I avoid extracting a field I do not need?
3. Can I avoid processing events that will later be discarded?
4. Do I really need duplicate copies?
5. Do I really need every raw event downstream?

A strong general pattern is:

```text
PARTITION
    ↓
EARLY FILTER
    ↓
MINIMAL EXTRACTION
    ↓
DEDUP (only when justified)
    ↓
MASK
    ↓
TRANSFORM / ENRICH
    ↓
AGGREGATE (only when raw detail is not required)
    ↓
ROUTE / COPY
    ↓
DESTINATION
```

This is a design guide, not a strict command order.

Security and correctness requirements can require an earlier transformation.

---

# 57. Why masking can belong before `branch` or `thru`

Suppose the original event contains:

```text
password=Secret123
```

If you branch first:

```spl
| branch
    [
        | eval _raw=replace(...)
        | into $destination1
    ],
    [
        | into $destination2
    ];
```

the second path receives the unmasked copy.

That is not what you want when both destinations must receive sanitized data.

Prefer:

```spl
| eval _raw=replace(...)
| branch
    [
        | into $destination1
    ],
    [
        | into $destination2
    ];
```

Now both paths receive the masked event.

---

# 58. Why `dedup` and `stats` should not be used automatically

Both can reduce downstream volume, but they can also remove information.

Use:

```spl
| dedup request_id
```

only when duplicate identity is clearly defined.

Use:

```spl
| stats count() BY host
```

only when a summary is sufficient.

Do not optimize by destroying data that the SOC or downstream application needs.

---

# 59. Destination design

A destination is the place where processed data is sent.

Do not automatically create one destination per index.

For example, if multiple streams are going to the same Splunk platform deployment, the design may be:

```text
                one Splunk destination
                     |
         +-----------+-----------+
         |           |           |
      linux        dns       firewall
       index       index        index
```

You may instead need multiple destinations when the data truly goes to different external endpoints.

For example:

```text
Splunk deployment A
Splunk deployment B
Amazon S3
```

These are genuine destination differences.

---

# 60. `index` is not the same as `destination`

This is very important.

```text
destination
    = where the pipeline sends data

index
    = where the data is stored within a Splunk platform destination
```

Therefore:

```spl
| eval index="linux"
```

does not mean:

```text
"send the event to the Linux server"
```

It means:

```text
"set the event's index value to linux"
```

The actual destination is still controlled by:

```spl
| into $destination
```

or another destination variable.

---

# 61. Current index-routing caution

For Splunk platform destinations, the final index can depend on the destination protocol and the index precedence [the order of rules used to decide the final index].

Therefore, always check the current destination-specific documentation before assuming:

```spl
| eval index="linux"
```

is the only index-setting mechanism.

---

# 62. Default destination and accidental data loss

Splunk recommends configuring a default destination to prevent unintended data loss.

This matters because there are two different ideas:

```text
Intentional filtering
    |
    v
where
```

versus:

```text
Data not processed by an applicable pipeline / no default destination
    |
    v
may be dropped
```

These should never be confused.

Current Splunk documentation explicitly warns to configure a default destination to avoid unintended data loss. [Official documentation](https://help.splunk.com/en/data-management/process-data-at-the-edge/use-edge-processors-for-splunk-cloud-platform/process-data-using-pipelines/filter-and-mask-data-using-an-edge-processor)

---

# 63. Complete lab architecture pattern

Use this as your default design pattern:

```text
                        INPUT
                          |
                          v
                    PIPELINE PARTITION
                          |
                          v
                    SELECTED INPUT
                          |
                          v
                 EARLY WHERE FILTERS
                    /           \
              unwanted        wanted
                 |               |
                DROP             v
                            MINIMAL EXTRACTION
                                  |
                                  v
                              DEDUP?
                                  |
                                  v
                             GLOBAL MASK
                                  |
                                  v
                          TRANSFORM / ENRICH
                                  |
                                  v
                              ROUTING
                       /         |          \
                      /          |           \
                   Linux        DNS       Firewall
                     |            |           |
                     v            v           v
                   dest1        dest2       dest3
                      \            |          /
                       \           |         /
                            remaining
                                |
                                v
                         default destination
```

If you also need an archive:

```text
                             MASKED DATA
                                  |
                               branch
                              /      \
                             /        \
                         MAIN        ARCHIVE
                          |
                        route
                   /       |       \
                 Linux     DNS   Firewall
                   |        |       |
                   v        v       v
                 dest1    dest2    dest3
```

---

# 64. Recommended learning order

Learn the pipeline behavior in this order:

## Stage 1 — Pipeline basics

```text
$pipeline
from $source
into $destination
partition
destination
```

## Stage 2 — Basic event transformation

```text
eval
replace()
rex
spath
fields
rename
```

## Stage 3 — Filtering and reduction

```text
where
dedup
stats
```

## Stage 4 — Data flow

```text
route
thru
branch
```

## Stage 5 — Conditional processing

```text
if
```

## Stage 6 — Enrichment and specialized processing

```text
lookup
ocsf
decrypt
```

## Stage 7 — Structured expansion

```text
expand
flatten
mvexpand
```

This order builds the concepts in the same order that the data moves through a real pipeline.

---

# 65. The final decision framework

When writing a new pipeline, ask the following questions in order.

### Question 1

**What data should this pipeline receive?**

Configure:

```text
Partition
```

### Question 2

**Which events do I never want to process?**

Use:

```spl
where
```

as early as reliable information allows.

### Question 3

**What information do I need to make later decisions?**

Use:

```text
rex
spath
```

and extract only what you need.

### Question 4

**Are there real duplicate events?**

Use:

```text
dedup
```

with a meaningful duplicate key.

### Question 5

**Do I need every original event, or only a summary?**

If summary is enough:

```text
stats
```

Otherwise retain the original events.

### Question 6

**Does the event need to be changed?**

Use:

```text
eval
replace
rename
fields
if
```

### Question 7

**Does the event need outside information?**

Use:

```text
lookup
```

### Question 8

**Does one subset need a different destination?**

Use:

```text
route
```

### Question 9

**Do I need an additional copy?**

Use:

```text
thru
```

### Question 10

**Do I need several complete independent copies?**

Use:

```text
branch
```

### Question 11

**Where should the remaining events go?**

Use:

```spl
| into $destination;
```

as the main/default path where appropriate.

---

# 66. Your exact pipeline, cleaned up

```spl
import route from /splunk/ingest/commands

/*
The Edge Processor pipeline receives the subset defined by
the pipeline partition configured in the Edge Processor builder.
*/

$pipeline = | from $source

    /* =========================================
       1. EARLY FILTERING
       Remove events that should not be processed.
       ========================================= */

    | where NOT match(_raw, /"action"\s*:\s*"debug"/i)
    | where NOT match(_raw, /"profile"\s*:\s*"test"/i)


    /* =========================================
       2. FIELD EXTRACTION
       Extract only fields needed later.
       ========================================= */

    | rex field=_raw /"profile"\s*:\s*"(?P<profile>[^"]+)"/
    | rex field=_raw /"action"\s*:\s*"(?P<action>[^"]+)"/


    /* =========================================
       3. OPTIONAL DEDUP
       Enable only when a real duplicate key exists.
       ========================================= */

    /* | dedup request_id */


    /* =========================================
       4. GLOBAL MASKING
       ========================================= */

    | eval _raw=replace(
        _raw,
        /CreditCard=[0-9]+/,
        "CreditCard=XXXXXXXXXXX"
    )

    | eval _raw=replace(
        _raw,
        /credit_card=[0-9]+/,
        "credit_card=XXXXXXXXXXX"
    )

    | eval _raw=replace(
        _raw,
        /card_number=[0-9]+/,
        "card_number=XXXXXXXXXXX"
    )

    | eval _raw=replace(
        _raw,
        /"credit_card":"[0-9]+"/,
        "\"credit_card\":\"XXXXXXXXXXX\""
    )

    | eval _raw=replace(
        _raw,
        /"password":"[^"]*"/,
        "\"password\":\"xxxxxxxx\""
    )

    | eval _raw=replace(
        _raw,
        /Password=[A-Za-z0-9_@!-]+/,
        "Password=XXXXXXX"
    )

    | eval _raw=replace(
        _raw,
        /password=[A-Za-z0-9_@!-]+/,
        "password=XXXXXXX"
    )


    /* =========================================
       5. ROUTE LINUX
       ========================================= */

    | route profile == "linux", [
        | eval index="linux"
        | into $destination2
    ]


    /* =========================================
       6. ROUTE DNS
       ========================================= */

    | route profile == "dns", [
        | eval index="dns"
        | into $destination3
    ]


    /* =========================================
       7. ROUTE FIREWALL
       ========================================= */

    | route profile == "firewall", [
        | eval index="firewall"
        | into $destination4
    ]


    /* =========================================
       8. DEFAULT MAIN PATH
       Events not diverted by previous routes.
       ========================================= */

    | into $destination;
```

---

# 67. The complete mental model

```text
PARTITION
    |
    |  "What input belongs to this pipeline?"
    v
FROM $SOURCE
    |
    v
WHERE
    |
    |  "Should this event continue?"
    |
    +------ NO ------> DROP / not sent to this pipeline destination
    |
    v
REX / SPATH
    |
    |  "What fields do I need?"
    v
DEDUP
    |
    |  "Is this event a duplicate?"
    v
MASK / TRANSFORM
    |
    |  "How should I change it?"
    v
LOOKUP / OCSF / DECRYPT
    |
    |  "Do I need enrichment or special processing?"
    v
STATS
    |
    |  "Do I need a summary instead of every raw event?"
    v
ROUTE
    |
    |  "Where should subsets go?"
    |
    +---- Linux ------> destination2
    |
    +---- DNS --------> destination3
    |
    +---- Firewall ---> destination4
    |
    +---- Remaining --> main path
                          |
                          v
                        INTO
```

---

# 68. The five concepts that explain most Edge Processor pipelines

If you understand these five, most pipeline designs become straightforward:

```text
1. PARTITION
   Defines the pipeline's input scope.

2. WHERE
   Removes events that should not continue.

3. TRANSFORM
   Changes or extracts event information.

4. ROUTE
   Diverts a subset to another path.

5. INTO
   Sends each completed path to a destination.
```

Then add:

```text
dedup
    when duplicates must be removed

stats
    when many events should become summaries

thru
    when an extra copy is needed

branch
    when several complete copies are needed

if
    when different processing is needed without necessarily changing destination
```

---

# 69. Official Splunk documentation

Use these as the primary references for this chapter:

- Edge Processor pipeline syntax  
  https://help.splunk.com/en/data-management/process-data-at-the-edge/use-edge-processors-for-splunk-enterprise/10.4/working-with-pipelines/edge-processor-pipeline-syntax

- Filter and mask data using an Edge Processor  
  https://help.splunk.com/en/data-management/process-data-at-the-edge/use-edge-processors-for-splunk-cloud-platform/process-data-using-pipelines/filter-and-mask-data-using-an-edge-processor

- Process a subset of data using an Edge Processor (`route`)  
  https://help.splunk.com/en/splunk-cloud-platform/process-data-at-the-edge/use-edge-processors-for-splunk-cloud-platform/route-data-using-pipelines/process-a-subset-of-data-using-an-edge-processor

- Routing data in the same Edge Processor pipeline  
  https://help.splunk.com/en/splunk-cloud-platform/process-data-at-the-edge/use-edge-processors-for-splunk-cloud-platform/route-data-using-pipelines/routing-data-in-the-same-edge-processor-pipeline-to-different-actions-and-destinations

- Process a copy of data using an Edge Processor (`thru`)  
  https://help.splunk.com/en/data-management/process-data-at-the-edge/use-edge-processors-for-splunk-enterprise/10.4/route-data-using-pipelines/process-a-copy-of-data-using-an-edge-processor

- Process multiple copies of data using an Edge Processor (`branch`)  
  https://help.splunk.com/en/splunk-enterprise/process-data-at-the-edge/use-edge-processors-for-splunk-enterprise/10.2/route-data-using-pipelines/process-multiple-copies-of-data-using-an-edge-processor

- SPL2 `where` command  
  https://help.splunk.com/en/splunk-cloud-platform/search/spl2-search-reference/where-command/where-command-overview-syntax-and-usage

- SPL2 `dedup` command  
  https://help.splunk.com/en/splunk-cloud-platform/search/spl2-search-reference/dedup-command/dedup-command-overview-syntax-and-usage

- SPL2 `if` command  
  https://help.splunk.com/en/splunk-cloud-platform/search/spl2-search-reference/if-command/if-command-overview-syntax-and-usage

- Aggregate event data using Edge Processor  
  https://help.splunk.com/en/data-management/process-data-at-the-edge/use-edge-processors-for-splunk-cloud-platform/process-data-using-pipelines/aggregate-event-data-using-edge-processor

- Troubleshoot Edge Processor partition/filter behavior  
  https://help.splunk.com/en/splunk-cloud-platform/process-data-at-the-edge/use-edge-processors-for-splunk-cloud-platform/troubleshooting/troubleshoot-the-edge-processor-solution

---

# 70. Final rules to remember

```text
PARTITION
    configured in the builder
    -> defines what the pipeline processes

WHERE
    -> removes events from the continuing pipeline

REX / SPATH
    -> obtain fields needed for decisions

DEDUP
    -> removes duplicate events based on specified fields

STATS
    -> turns many events into aggregate results

EVAL / REPLACE
    -> changes event data

ROUTE
    -> diverts a subset to another path

THRU
    -> makes an additional copy while the original continues

BRANCH
    -> makes multiple complete paths

IF
    -> performs conditional processing

INTO
    -> sends the path to its configured destination
```

The strongest default design for a high-volume transformation pipeline is:

```text
PARTITION
    ↓
EARLY WHERE
    ↓
MINIMAL EXTRACTION
    ↓
DEDUP (only if justified)
    ↓
MASK / TRANSFORM
    ↓
ENRICH / NORMALIZE if required
    ↓
ROUTE / COPY
    ↓
INTO
```

The exact order should always follow the actual data and the required result. The goal is not to use every command; the goal is to use the smallest number of correct operations in the right places.

# Chapter 8 — Eval and Conversion Functions (Reference)

**Part:** III — Command Reference  
**Type:** Reference

**Why this exists:** `eval` is the workhorse of SPL transformations. Its functions let you calculate, convert, classify, and enrich field values without changing stored data. Knowing which function to use — and when — is the difference between a clean detection and a confusing one.

**What it is:** All `eval` functions grouped by category: conditional, string, time, conversion, multivalue, network, and JSON.

**How to use it:** Use `eval` in the pipeline to create or modify fields. Each function takes specific argument types and returns a specific type — mismatches produce `null`, not errors.

**What can go wrong:** Type mismatches silently produce `null`. `case()` without a catch-all returns `null` for unmatched cases. `coalesce()` skips null but NOT empty strings.

---

### 8.1 Conditional Functions

| Function | Signature | Purpose | Example |
|----------|-----------|---------|---------|
| `if` | `if(X, Y, Z)` | Return Y if X is true, else Z | `if(bytes > 1000000, "HIGH", "LOW")` |
| `case` | `case(X1, Y1, X2, Y2, ..., default)` | First matching condition wins | `case(bytes > 10M, "CRIT", bytes > 1M, "HIGH", 1=1, "LOW")` |
| `coalesce` | `coalesce(X, Y, ...)` | First non-null value | `coalesce(User, user_id, "unknown")` |
| `nullif` | `nullif(X, Y)` | Return null if X=Y, else X | `nullif(User, "unknown")` |
| `validate` | `validate(X, "error msg")` | Fail if X is null | `validate(User, "missing user")` |
| `isnull` | `isnull(X)` | Returns 1 if X is null | `where isnull(User)` |
| `isnotnull` | `isnotnull(X)` | Returns 1 if X is not null | `where isnotnull(User)` |
| `searchmatch` | `searchmatch("query")` | Returns 1 if event matches search | `where searchmatch("index=windows EventCode=4625")` |

**Skepticism:** `coalesce()` treats `""` as a value — it doesn't skip empty strings. `case()` without a final `1=1` catch-all returns `null` for unmatched cases.

---

### 8.2 String Functions

| Function | Signature | Purpose | Example |
|----------|-----------|---------|---------|
| `substr` | `substr(X, start, len)` | Extract substring | `substr(User, 1, 5)` |
| `len` | `len(X)` | String length | `eval pwd_len=len(password)` |
| `lower`/`upper` | `lower(X)` / `upper(X)` | Case conversion | `eval lower_user=lower(user)` |
| `trim` | `trim(X)` | Remove leading/trailing spaces | `eval clean=trim(user)` |
| `replace` | `replace(X, Y, Z)` | Regex replacement | `eval clean=replace(CommandLine, "-enc\s+\w+", "-enc ***")` |
| `split` | `split(X, delim)` | Split into multivalue | `eval parts=split(user, "\\")` |
| `urldecode` | `urldecode(X)` | Decode URL encoding | `eval clean=urldecode(url)` |

**Skepticism:** `substr()` uses 1-based indexing (position 1 = first character). `replace()` uses regex — special characters need escaping.

---

### 8.3 Time Functions

| Function | Signature | Purpose | Example |
|----------|-----------|---------|---------|
| `strftime` | `strftime(X, fmt)` | Format timestamp as string | `eval date=strftime(_time, "%Y-%m-%d")` |
| `strptime` | `strptime(X, fmt)` | Parse string to timestamp | `eval t=strptime(date, "%Y-%m-%d")` |
| `relative_time` | `relative_time(X, modifier)` | Shift time | `eval yesterday=relative_time(now(), "-1d")` |
| `now` | `now()` | Current time | `eval lag=now() - _time` |
| `time` | `time(X)` | Time portion of timestamp | `eval t=time(_time)` |

**Skepticism:** `strftime()` format strings use `%Y-%m-%d` syntax (not Splunk search time modifiers like `-1d@d`). `relative_time()` works with `@d`, `@h`, `@w` snapshots.

---

### 8.4 Conversion Functions

| Function | Signature | Purpose | Example |
|----------|-----------|---------|---------|
| `tonumber` | `tonumber(X)` | String to number | `eval bytes_num=tonumber(bytes_str)` |
| `tostring` | `tostring(X, fmt)` | Number to string | `eval bytes_str=tostring(bytes_num, "commas")` |
| `round` | `round(X, N)` | Round to N decimals | `eval avg_r=round(avg(bytes), 2)` |

**Skepticism:** `tonumber()` returns `null` if the string isn't a valid number — silently. `tostring()` on large numbers may produce scientific notation.

---

### 8.5 Multivalue Functions

| Function | Signature | Purpose | Example |
|----------|-----------|---------|---------|
| `mvcount` | `mvcount(X)` | Count values in MV field | `eval mv_count=mvcount(user)` |
| `mvindex` | `mvindex(X, N)` | Value at index | `eval first_ip=mvindex(src_ip, 0)` |
| `mvjoin` | `mvjoin(X, delim)` | Join MV into string | `eval user_list=mvjoin(user, ", ")` |
| `mvfilter` | `mvfilter(X)` | Filter MV values | `eval filtered_ips=mvfilter(match(src_ip, "^10\.0\."))` |
| `mvmap` | `mvmap(X, expr)` | Apply expr to each MV value | `eval upper_users=mvmap(user, upper(X))` |
| `mvappend` | `mvappend(X, Y, ...)` | Append MV fields | `eval all_ips=mvappend(src_ip, dest_ip)` |
| `mvdedup` | `mvdedup(X)` | Remove duplicate MV values | `eval unique_ips=mvdedup(src_ip)` |
| `mvzip` | `mvzip(X, Y, delim)` | Zip two MV fields | `eval pairs=mvzip(user, ip, ":")` |

**Skepticism:** `mvfilter()` returns a multivalue field, not boolean — use `mvcount(mvfilter(...)) > 0` to test. `mvindex()` assumes order — index 0 may not be first/most recent.

---

### 8.6 Network Functions

| Function | Signature | Purpose | Example |
|----------|-----------|---------|---------|
| `cidrmatch` | `cidrmatch("CIDR", field)` | Match IP against CIDR | `where cidrmatch("10.0.0.0/8", src_ip)` |
| `ipmask` | `ipmask(X, N)` | Mask IP to N bits | `eval masked=ipmask(src_ip, 24)` |

**Skepticism:** `cidrmatch()` returns boolean (0/1), not the matched network. `ipmask()` works on IPv4 only.

---

### 8.7 JSON Functions

| Function | Signature | Purpose | Example |
|----------|-----------|---------|---------|
| `json_extract` | `json_extract(X, path)` | Extract JSON field | `eval data=json_extract(_raw, "user.name")` |
| `json_array_to_mv` | `json_array_to_mv(X)` | JSON array to MV field | `eval tags=mv(json_array_to_mv(tags_json))` |

**Skepticism:** `json_extract()` returns `null` if the path doesn't exist. `json_array_to_mv()` requires valid JSON array syntax.

---

# Chapter 9 — Getting Data In (props, transforms, sourcetypes)

**Part:** V — Pipeline & Ingest Processing  
**Type:** Procedure

**Why this exists:** You can't write SPL against data that hasn't been ingested and parsed correctly. Understanding `props.conf`, `transforms.conf`, and `sourcetypes` lets you control how data becomes searchable.

**What it is:** Index-time field extraction, line breaking, timestamp configuration, and source type assignment.

**How to use it:** When a field is missing from search results, check `props.conf` and `transforms.conf` on the indexer/Heavy Forwarder.

**What can go wrong:** Fields not extracted at index time require search-time extraction (slower). Wrong timestamp parsing breaks time-based searches. Wrong `sourcetype` applies the wrong parser.

---

## 9.1 inputs.conf — Data Ingestion

```
[monitor:///var/log/messages]
sourcetype = syslog
index = linux

[monitor://C:\Program Files\Splunk\var\log\splunk\metrics.log]
sourcetype = splunkd
index = _introspection
```

**Why:** `inputs.conf` defines what files to monitor and what `sourcetype` to assign.

**Skepticism:** `sourcetype` assignment at ingest time determines which `props.conf` rules apply. Wrong `sourcetype` = wrong field extraction.

---

## 9.2 props.conf — Source Type Properties

```
[syslog]
SHOULD_LINEMERGE = false
LINE_BREAKER = ([\r\n]+)
TIME_PREFIX = ^\w{3}\s+\d{1,2}\s+
TIME_FORMAT = %b %d %H:%M:%S
MAX_TIMESTAMP_LOOKAHEAD = 30
TRUNCATE = 10000
REPORT-syslog_fields = syslog_kv
```

**Why:** `props.conf` controls how events are broken, timestamped, and field-extracted at index time.

**Skepticism:** Changes to `props.conf` only apply to new data. Historical events keep their original parsing.

---

## 9.3 transforms.conf — Index-Time Field Extraction

```
[syslog_kv]
REGEX = (\w+)=([^\s]+)
FORMAT = $1::$2
WRITE_META = true
```

**Why:** `transforms.conf` defines index-time field extractions that write to `tsidx`.

**Skepticism:** Index-time extraction increases index size and ingestion latency. Use sparingly — prefer search-time extraction for most fields.

---

## 9.4 Index-Time vs Search-Time Extraction

| Aspect | Index-Time | Search-Time |
|--------|-----------|-------------|
| When | During ingestion | During search |
| Where | Indexer/Heavy Forwarder | Search Head |
| Speed | Search is faster | Slower |
| Index size | Larger | No impact |
| Flexibility | Fixed at ingest | Schema-on-read |
| `tstats` support | Yes | No |

**Skepticism:** Index-time extraction is appropriate for high-cardinality fields used with `tstats`. Search-time extraction is appropriate for everything else.

---

## 9.5 Debug Walkthrough: "My Timestamps Are Wrong"

1. Check `TIME_PREFIX` — does it match the start of your timestamp?
2. Check `TIME_FORMAT` — does it match your timestamp format?
3. Check `MAX_TIMESTAMP_LOOKAHEAD` — is it long enough?
4. Check `TZ` — is the time zone correct?
5. Verify with `| eval _time_raw=_time | table _time, _time_raw`

---

# Chapter 10 — Normalization and Knowledge Objects

**Part:** IV — Detection Patterns & Hunting  
**Type:** Procedure

**Why this exists:** Raw events use inconsistent field names across sources. Knowledge objects normalize data so detections work consistently across products.

**What it is:** CIM, tags, eventtypes, field aliases, calculated fields, lookup definitions, automatic lookups, KV Store, macros, saved searches, permissions.

**How to use it:** Map your data sources to CIM. Create field aliases for inconsistent field names. Use lookup tables for reference data.

**What can go wrong:** Inconsistent field names break detections across sources. Stale lookups produce false positives/negatives. Overly broad macros hide complexity.

---

## 10.1 CIM (Common Information Model)

| CIM Data Model | Key Fields | Example Sources |
|---------------|-----------|-----------------|
| Authentication | `user`, `src`, `dest`, `action` | Windows, Linux, VPN |
| Endpoint | `process_name`, `process_path`, `parent_process` | Windows, Linux, macOS |
| Network_Traffic | `src_ip`, `dest_ip`, `src_port`, `dest_port`, `bytes` | Firewall, proxy, IDS |
| Change | `object`, `object_category`, `action`, `user` | File integrity, config changes |

**Why:** CIM provides a common schema so detections work across different data sources.

**Skepticism:** CIM requires field aliases or calculated fields to map your data. Not all data sources fit CIM cleanly.

---

## 10.2 Tags

```
[eventtype=windows_success_login]
search = index=windows EventCode=4624

[eventtype=windows_failed_login]
search = index=windows EventCode=4625
```

**Why:** Tags group related events under a common name for easy reference in searches.

**Skepticism:** Tags are search-time knowledge objects — they don't change the raw data.

---

## 10.3 Eventtypes

```
[successful_login]
search = index=windows EventCode=4624

[failed_login]
search = index=windows EventCode=4625
```

**Why:** Eventtypes label events for reuse in searches and dashboards.

**Skepticism:** Eventtypes are evaluated at search time — complex eventtypes slow down searches.

---

## 10.4 Field Aliases

```
[windows]
FIELDALIAS-process = ImageFileName AS process_name
FIELDALIAS-user = User AS user
```

**Why:** Map inconsistent field names across sources to a common name.

**Skepticism:** Field aliases add search-time overhead. Use sparingly for high-volume sources.

---

## 10.5 Calculated Fields

```
[windows]
EVAL-process_name_lower = lower(ImageFileName)
EVAL-is_admin = if(User="admin", 1, 0)
```

**Why:** Create calculated fields at search time without changing raw data.

**Skepticism:** Calculated fields are computed for every matching event — complex expressions slow down searches.

---

## 10.6 Lookup Definitions

```
[ip_reputation]
filename = ip_reputation.csv
external_type = lookup
```

**Why:** Lookup tables enrich events with external context (reputation, asset criticality, user risk).

**Skepticism:** Large lookups slow down searches. Keep lookups under 100k rows for good performance.

---

## 10.7 Automatic Lookups

```
[windows]
LOOKUP-ip_rep = ip_reputation src_ip OUTPUT reputation
```

**Why:** Automatic lookups enrich every matching event without explicit `lookup` command.

**Skepticism:** Automatic lookups run on every matching event — can significantly slow down searches on high-volume sources.

---

## 10.8 KV Store

```
| outputlookup asset_inventory
| inputlookup asset_inventory
```

**Why:** KV Store provides a searchable key-value store for reference data that updates frequently.

**Skepticism:** KV Store has size limits and isn't suitable for large reference datasets.

---

## 10.9 Macros

```
[brute_force_threshold(3)]
definition = count >= $threshold$
iseval = 0
```

**Why:** Macros encapsulate complex SPL for reuse across detections.

**Skepticism:** Macros hide complexity — make them hard to debug. Document macro arguments clearly.

---

## 10.10 Saved Searches

**Why:** Saved searches run on a schedule and can trigger alerts.

**Skepticism:** Saved searches consume search head resources. Schedule during off-peak hours.

---

## 10.11 CIM Mapping for Auth Data

| CIM Field | Windows Event | Linux Event | Mapping |
|-----------|-------------|-------------|---------|
| `user` | `User` | `user` | `FIELDALIAS-user = User AS user` |
| `src` | `src_ip` | `src_ip` | `FIELDALIAS-src = src_ip AS src` |
| `dest` | `dest` | `dest` | Direct mapping |
| `action` | `action` | `action` | Direct mapping |

---

# Chapter 11 — Alerting and Scheduling

**Part:** IV — Detection Patterns & Hunting  
**Type:** Procedure

**Why this exists:** A detection that doesn't alert is useless. Understanding scheduling, throttling, and alert actions ensures detections fire when they should.

**What it is:** Scheduled searches, cron syntax, schedule windows, throttling, suppression, alert actions, `sendemail`.

**How to use it:** Write your SPL query, test it, then schedule it with appropriate triggers and actions.

**What can go wrong:** Scheduled searches consume search head resources. Poorly scheduled searches compete with user searches. Throttling that's too aggressive hides real attacks.

---

## 11.1 Cron Syntax

| Field | Values | Special Characters |
|-------|--------|-------------------|
| Minute | 0-59 | `*/5`, `0,15,30,45` |
| Hour | 0-23 | `0,6,12,18` |
| Day of month | 1-31 | `1,15` |
| Month | 1-12 | `1,6,12` |
| Day of week | 0-7 (0=Sunday) | `0,6` (weekend) |

**Example:** `0 */4 * * *` = every 4 hours

**Skepticism:** Cron schedules are in the search head's time zone. Be aware of DST changes.

---

## 11.2 Schedule Windows and Skew

| Setting | Purpose | Example |
|---------|---------|---------|
| `earliest` | Start of search window | `-1h` |
| `latest` | End of search window | `now` |
| `cron_schedule` | When to run | `0 */5 * * *` |
| `sched_window` | Allowed delay | `5m` |

**Skepticism:** `sched_window` gives the scheduler flexibility but adds delay. Don't set it larger than your detection window.

---

## 11.3 Throttling and Suppression

| Setting | Purpose |
|---------|---------|
| `throttle` | Enable/disable throttling |
| `throttle_period` | Time between alerts |
| `throttle_key` | Fields to group related alerts |

**Skepticism:** Over-aggressive throttling hides real attacks. Under-aggressive throttling creates alert fatigue.

---

## 11.4 Alert Actions

| Action | Use Case |
|--------|----------|
| `sendemail` | Email notification |
| `sendalert` | Send to Splunk ES |
| `webhook` | Send to SOAR, Slack, PagerDuty |
| `run_script` | Execute custom script |
| `create_ticket` | Create ITSM ticket |

**Skepticism:** Alert actions require integration setup. Test delivery before relying on them.

---

## 11.5 Real-Time vs Scheduled

| Factor | Real-Time | Scheduled |
|--------|-----------|-----------|
| Latency | Near-instant | Up to schedule interval |
| Resource usage | Continuous | Periodic |
| Best for | Critical detections | Routine detections |

**Skepticism:** Real-time searches on high-volume indexes are expensive. Use scheduled searches unless near-real-time is required.

---

# Chapter 12 — Detection Operations (ES and Beyond)

**Part:** IV — Detection Patterns & Hunting  
**Type:** Procedure

**Why this exists:** Writing a detection is only the start. Running it in production requires tuning, versioning, and operational processes.

**What it is:** Correlation searches, notables, risk-based alerting, detection-as-code, tuning, testing.

**How to use it:** Deploy detections, monitor alert volume, tune false positives, version control detection content.

**What can go wrong:** Untuned detections create alert fatigue. Untested detections fail in production. Undocumented detections become orphaned.

---

## 12.1 Correlation Searches (ES)

```
[brute_force_correlation]
search = index=windows EventCode=4625 | stats count BY User, src_ip | where count >= 5
cron_schedule = 0 */5 * * *
disabled = 0
alert.track = 1
```

**Why:** Correlation searches run on a schedule and create notable events in ES.

**Skepticism:** Correlation searches are resource-intensive. Limit the time range and filter early.

---

## 12.2 Notable Events

Notables are alert records created by correlation searches. They include:
- `rule_name` — Which detection fired
- `security_domain` — Category (Access, Endpoint, Network)
- `severity` — Critical, High, Medium, Low, Informational
- `risk_score` — Calculated risk score
- `drilldown_name` — What to investigate next

**Skepticism:** Notables without context are noise. Include enough fields for an analyst to investigate without opening the raw search.

---

## 12.3 Risk-Based Alerting

| Component | Purpose |
|-----------|---------|
| Risk rules | Assign risk scores to events |
| Risk scores | Accumulated per entity (user, host, IP) |
| Risk incident rules | Aggregate scores into incidents |

**Why:** RBA prioritizes alerts by cumulative risk rather than individual event severity.

**Skepticism:** RBA requires tuning risk scores. Too low = missed attacks. Too high = everything is critical.

---

## 12.4 Detection-as-Code

```
detections/
├── brute_force.conf
├── powershell_encoded.conf
├── lateral_movement.conf
└── README.md
```

**Benefits:**
- Version control for all changes
- Peer review before deployment
- Rollback if detection causes issues
- Audit trail for compliance

**Skepticism:** Git storage doesn't automatically deploy to Splunk. You still need to import stanzas into `savedsearches.conf`.

---

## 12.5 Tuning: Baselining and Allowlists

| Technique | Purpose |
|-----------|---------|
| Baseline | Establish normal behavior before alerting |
| Allowlist | Exclude known-good entities |
| Threshold tuning | Adjust count thresholds to baseline |
| Time window tuning | Match detection window to attack pattern |

**Skepticism:** Baselining requires 2-4 weeks of data before it's reliable.

---

## 12.6 Testing with Atomic Red Team / Attack Range

| Technique | Atomic Red Team Test | Expected Detection |
|-----------|---------------------|-------------------|
| T1110 Brute Force | `invoke-bruteforce` | 5+ failures from one IP |
| T1059 PowerShell | `invoke-powershell` | Encoded command detected |
| T1071 Web Protocol | `invoke-webrequest` | External HTTPS connection |

**Skepticism:** Atomic Red Team tests are controlled. Real attacks may use different techniques.

---

# Chapter 13 — Performance, Reference & Cheat Sheets (Additions)

**Part:** VI — Performance & Optimization  
**Type:** Reference

## 13.1 limits.conf Basics

| Setting | Purpose | Default |
|---------|---------|---------|
| `maxresultrows` | Max search results | 50000 |
| `maxstreamrows` | Max streamed events | 10000 |
| `maxbuckets` | Max stats buckets | 100000 |
| `maxmemusage` | Max memory per search | varies |

**Skepticism:** Increasing limits improves completeness but increases resource usage.

---

## 13.2 Search Quotas and RBAC

| Role | Quota Type | Typical Limit |
|------|-----------|---------------|
| user | Concurrent searches | 3 |
| power | Concurrent searches | 6 |
| admin | Concurrent searches | 10 |

**Skepticism:** Quota exhaustion delays or rejects searches. Monitor search concurrency.

---

## 13.3 Dashboard Studio vs Simple XML

| Feature | Simple XML | Dashboard Studio |
|---------|-----------|-----------------|
| Creation | XML files | Visual editor |
| Flexibility | High (direct XML) | Moderate (visual) |
| Sharing | App-based | Workspace-based |
| Tokens | Standard | Enhanced |

**Skepticism:** Dashboard Studio is the future but Simple XML has more documentation and examples.

---

## 13.4 Token Basics

```
$token_name$ — Token reference
$form.token_name$ — Form input token
$row.field_name$ — Drilldown token
$click.name2$ — Click event token
```

**Why:** Tokens pass values between searches, inputs, and visualizations.

**Skepticism:** Undefined tokens display as literal `$token_name$` text. Always define or default tokens.

---

# Chapter 14 — SPL2 Deep Dive (Reference)

**Part:** II — Language & Command Taxonomy  
**Type:** Reference

**Why this exists:** SPL2 is Splunk's next-generation search language with structured syntax. Understanding SPL2 is essential for Edge/Ingest Processor and future-proofing detections.

**What it is:** SPL2 syntax, compatibility profiles, and migration from classic SPL.

**How to use it:** Use SPL2 for Edge/Ingest Processor pipelines and new development. Use classic SPL for existing searches.

**What can go wrong:** SPL2 syntax is not 100% compatible with classic SPL. Test before migrating.

---

## 14.1 SPL2 vs Classic SPL

| Feature | Classic SPL | SPL2 |
|---------|-------------|------|
| Syntax | Pipe-based `|` | Pipeline + structured clauses |
| Field assignment | `eval x=1` | `eval x=1` |
| Field selection | `fields`, `table` | `SELECT` |
| Aggregation | `stats` | `GROUP BY` |
| Filtering | `search`, `where` | `WHERE` |

**Skepticism:** SPL2 is not a drop-in replacement for classic SPL. Test migrations thoroughly.

---

## 14.2 SPL2 Compatibility Profiles

| Profile | Use Case | Available Commands |
|---------|-----------|-------------------|
| `splunkd` | Search head | Full SPL command set |
| `edgeProcessor` | Edge Processor | Subset (route, thru, branch, if, etc.) |
| `ingestProcessor` | Ingest Processor | Subset (dedup, stats, etc.) |
| `federatedSearch` | Federated search | Limited command set |

**Skepticism:** A command that works in `splunkd` may not work in `edgeProcessor`. Check compatibility before writing Edge/Ingest Processor pipelines.

---

# Chapter 15 — Cross-Platform Detection Scenarios (Appendix)

See [Common detection patterns](#common-detection-patterns-cross-platform) for the earlier comparisons.

### IP location and network checks

| Platform | Query |
|---|---|
| **CQL** | `ipLocation(RemoteAddressIP4)` + `not(cidr(...))` |
| **YARA-L** | `net.ip_in_range_cidr($e.principal.ip, "10.0.0.0/8")` + reference list |

---

### Pattern 8 — Process Lineage (Parent-Child)

**Question:** Trace a process tree: parent launched child.

| Platform | Query |
|----------|-------|
| **SPL** | `| autoregress process_name AS parent_name \| where parent_pid = ProcessId` |
| **CQL** | `selfJoinFilter(field=ProcessId, where=[...])` |
| **YARA-L** | Separate event roles (`$parent`, `$child`) linked by PID over time window |

---

### Pattern 9 — Lateral Movement

**Question:** Detect account authenticating to unusual host.

| Platform | Query |
|----------|-------|
| **SPL** | `| stats values(dest) AS hosts BY user \| lookup user_host_baseline.csv user OUTPUT baseline_hosts` |
| **CQL** | `defineTable(name="user_host_baseline", ...)` + `match()` |
| **YARA-L** | `not($host in %user_baseline_hosts[$user])` per-user reference list |

---

### Pattern 10 — Data Exfiltration

**Question:** Detect large outbound data transfers.

| Platform | Query |
|----------|-------|
| **SPL** | `| stats sum(bytes_out) AS total_out BY user \| where total_out > 10000000` |
| **CQL** | `timeChart(span=1h, function=sum(BytesOut), series=User) \| sum > (baseline_avg * 5)` |
| **YARA-L** | \`outcome: $outbound_bytes = sum($e.network.sent_bytes)\` + threshold condition |

---

# Chapter 16 — Practice Exercises

**Part:** VII — Practice  
**Type:** Practice

**Why this exists:** Reading SPL is not the same as writing SPL. Practice builds muscle memory and helps you recognize when a query is wrong.

**What it is:** Five hands-on exercises with synthetic data and answer keys.

**How to use it:** Try each exercise before checking the answer. Adapt examples to your environment.

**What can go wrong:** Examples use synthetic data; your environment may have different field names or event volumes.

---

### Exercise 1: Basic Filtering

**Task:** Find all failed Windows logons from the last hour.

```spl
index=windows EventCode=4625 earliest=-1h
| stats count BY user, src_ip
| where count >= 3
```

**Expected output:** Users with 3+ failed logons and their source IPs.

---

### Exercise 2: Multivalue Fields

**Task:** Expand multivalued `user` field and count events per user.

```spl
index=windows
| mvexpand user
| stats count BY user
```

**Expected output:** One row per user with event counts.

---

### Exercise 3: Time-Based Analysis

**Task:** Find failed logons per 5-minute bucket.

```spl
index=windows EventCode=4625
| bin _time span=5m
| stats count BY _time
| where count > 10
```

**Expected output:** Time buckets with more than 10 failures.

---

### Exercise 4: Lookup Enrichment

**Task:** Enrich authentication events with asset criticality.

```spl
index=windows EventCode=4624
| lookup asset_inventory host AS ComputerName OUTPUT criticality
| where criticality="critical"
| table _time, user, ComputerName, criticality
```

**Expected output:** Successful logons to critical assets.

---

### Exercise 5: Transaction Correlation

**Task:** Find logons without matching logoffs within 30 minutes.

```spl
index=windows (EventCode=4624 OR EventCode=4647)
| transaction user, src_ip maxspan=30m startswith=eval(EventCode=4624) endswith=eval(EventCode=4647)
| where eventcount=1
| table _time, user, src_ip
```

**Expected output:** Logons without corresponding logoffs within 30 minutes.

---

## Contributing

This is a living reference. Issues and pull requests are welcome for:

- New detection patterns with working examples
- Corrections to SPL syntax or command classifications
- Additional MITRE ATT&CK technique mappings
- Improved explanations or clearer examples
- Cross-platform translations (CQL / YARA-L → SPL)

**Contribution requirements:**

1. Provide a reproducible example (tested against Splunk where possible)
2. Identify the product and version (Splunk Enterprise/Cloud version, Edge Processor, Ingest Processor)
3. Show expected output or behavior
4. Cite the official Splunk documentation supporting the claim

**Official documentation is the authority.** Community examples are useful for learning patterns but must not override current product documentation.


