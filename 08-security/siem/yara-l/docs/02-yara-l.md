> **Status:** imported · **Source:** repo `ajettesla/yara-l-Guide` (`YARA-L.md`) · **Last tested:** — · **Applies to:** Google SecOps (Chronicle), YARA-L 2.0

# YARA-L 2.0 from scratch

**Google SecOps rule writing for YARA-L 2.0**  
34 chapters · 19 rule drafts · 22 searches · 20 practice questions  
**Version:** 1.2 · **Review date:** 13 December 2026 · **Target:** Google SecOps (Chronicle) YARA-L 2.0

---

## Quick Reference: Official Documentation Hub

| Area | Primary Documentation |
|------|----------------------|
| **Getting Started** | [Get started with YARA-L](https://docs.cloud.google.com/chronicle/docs/yara-l/getting-started) |
| **Language Syntax** | [Events](https://docs.cloud.google.com/chronicle/docs/yara-l/events-syntax) · [Match](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax) · [Outcome](https://docs.cloud.google.com/chronicle/docs/yara-l/outcome-syntax) · [Condition](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) · [Options](https://docs.cloud.google.com/chronicle/docs/yara-l/options-syntax) · [Meta](https://docs.cloud.google.com/chronicle/docs/yara-l/meta-syntax) |
| **Functions** | [All functions](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) · [re.*](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-regex) · [strings.*](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) · [arrays.*](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) · [window.*](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) · [metrics.*](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| **Windowing** | [Apply YARA-L 2.0 windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic) |
| **UDM Fields** | [Field list](https://docs.cloud.google.com/chronicle/docs/reference/udm-field-list) · [Usage guide](https://docs.cloud.google.com/chronicle/docs/unified-data-model/udm-usage) · [Timestamps](https://docs.cloud.google.com/chronicle/docs/detection/timestamp-definitions) |
| **Rules Lifecycle** | [Rules Editor](https://docs.cloud.google.com/chronicle/docs/detection/manage-all-rules) · [Test](https://docs.cloud.google.com/chronicle/docs/detection/run-rule-historical-data) · [Deploy](https://docs.cloud.google.com/chronicle/docs/detection/run-rule-live-data) · [Scheduling](https://docs.cloud.google.com/chronicle/docs/detection/rule-execution-frequency) · [Quotas](https://docs.cloud.google.com/chronicle/docs/detection/rule-quotas) |
| **Search & Dashboards** | [Statistics](https://docs.cloud.google.com/chronicle/docs/investigation/statistics-aggregations-in-udm-search) · [Multi-stage](https://docs.cloud.google.com/chronicle/docs/investigation/multi-stage-yaral) · [Joins](https://docs.cloud.google.com/chronicle/docs/investigation/search-joins) · [Outer joins](https://docs.cloud.google.com/chronicle/docs/investigation/outer-joins) · [Dedup](https://docs.cloud.google.com/chronicle/docs/investigation/deduplication-yaral) · [Select](https://docs.cloud.google.com/chronicle/docs/investigation/select-unselect) |
| **Reference Lists & Tables** | [Reference list syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/reference-list-syntax) · [Data tables](https://docs.cloud.google.com/chronicle/docs/investigation/data-tables) |
| **Best Practices** | [Rule best practices](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-best-practices) · [Known issues](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-issues) |
| **Cloud Examples** | [GCP CloudAudit](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/gcp-cloudaudit) · [Cloud Storage audit](https://docs.cloud.google.com/storage/docs/audit-logging) |
| **Reference** | [Get started with YARA-L](https://docs.cloud.google.com/chronicle/docs/yara-l/getting-started) · [YARA-L functions](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |

---

## Contents

### How this guide is organized

Each chapter carries a **type tag** so you can browse by purpose, not just number:

| Tag | Meaning |
|-----|---------|
| **Concept** | Ideas and decisions to make before you write a rule |
| **Procedure** | Steps to write a rule or query |
| **Worked Example** | A complete end-to-end walkthrough |
| **Case Study** | A realistic scenario from start to finish |
| **Reference** | Look-up tables you consult while working |
| **Practice** | Exercises with an answer key |

---

### Part I — Foundations

- [01 · Start with a question](#c01) [Concept · Procedure]
- [02 · Read the event before writing the rule](#c02) [Concept]

### Part II — Rule sections (`meta` → `options`)

- [03 · meta · Describe the rule](#c03) [Procedure]
- [04 · events · Filter, bind and join](#c04) [Procedure]
- [05 · re.* · Test, capture and replace](#c05) [Procedure]
- [06 · Strings, arrays and maps](#c06) [Procedure]
- [07 · match · Keys, time buckets and windows](#c07) [Procedure]
- [08 · outcome · Reuse values and calculate statistics](#c08) [Procedure]
- [09 · condition · Decide which groups qualify](#c09) [Procedure]
- [10 · options · Empty keys and repeat findings](#c10) [Procedure]

### Part III — Search operations

- [11 · Search · Dedup, order, limit and select](#c11) [Procedure]
- [12 · Worked example · From login to sorted table](#c12) [Worked Example]

### Part IV — Advanced detection patterns

- [13 · metrics.* · Time bins and historical statistics](#c13) [Procedure]
- [14 · Thresholds and distinct counts](#c14) [Concept · Procedure]
- [15 · Join records on the right value](#c15) [Procedure]
- [16 · Require a strict event sequence](#c16) [Procedure]
- [17 · Detect an expected event that never appears](#c17) [Procedure]
- [18 · Lists, tables and entity context](#c18) [Concept · Procedure]
- [19 · Cloud Storage case study](#c19) [Case Study]

### Part V — Searches, charts and history

- [20 · Searches, charts and multiple stages](#c20) [Procedure]
- [21 · Use history or earlier detections](#c21) [Procedure]

### Part VI — Lifecycle

- [22 · Debug, test and release](#c22) [Procedure]

### Part VII — Reference and practice

- [23 · YARA-L reference — common patterns](#c23) [Reference]
- [24 · Practice and answer key](#c24) [Practice]
- [25 · Function index](#c25) [Reference]
- [26 · Sources and verification notes](#c26) [Reference]

---

<a id="c01"></a>

## 01 · Start with a question

**Type:** Concept · Procedure

**Why this exists:** Before writing any rule, you must decide what behavior qualifies as a detection. Writing filters first without a question produces rules that either miss real attacks or alert on routine activity.

**What it is:** A decision exercise that frames the detection as an answerable question: which actors, which actions, what must be shared, what count, what time window, and what order.

**How to use it:** Write the question as a sentence, then identify the event roles, shared keys, counts, time windows and ordering requirements. Each answer maps to a YARA-L section: `events` for filters, `match` for grouping, `outcome` for calculations, `condition` for the final test.

**What can go wrong:** A vague question ("suspicious logins") cannot be tested. A too-specific question ("exactly five failures from IP X at 10:04") misses variations. The question must be testable: both a passing case and a failing case must be imaginable.

**Google SecOps · YARA-L 2.0 · 12 December 2026**  
Work from the records to a rule, then try to make the rule fail.

> **Reference:** [Single and multiple event rules in YARA-L](https://docs.cloud.google.com/chronicle/docs/yara-l/yara-l-2-0-examples) — shows complete rule structure with all sections.

A user fails to log in five times and then succeeds. Should that create an alert? First decide whether all five failures must involve the same account, the same source IP and the same application. Then decide whether they must happen **before one particular success**. Those decisions determine almost every line of the rule.

| Start with your question | Open | Try this |
|---|---|---|
| Where does each line belong? | [03](#c03) through [11](#c11) | Read one rule, then change one section at a time |
| Can I extract a value and use it later? | [05](#c05), [08](#c08), [12](#c12) | Trace one account through the whole query |
| What replaces `bucket(span=5m)`? | [07](#c07), [13](#c13), [20](#c20) | Compare counts on either side of 10:05 |
| Can a function read history and return a statistic? | [13](#c13), [21](#c21) | Change the minimum count per day and see the average change |
| How do I count attempts versus distinct users? | [14](#c14) | Change the grouping key and watch a threshold stop working |
| How do I join, order or detect missing steps? | [15](#c15) through [19](#c19) | Swap two Cloud Storage times and then change one bucket name |
| Why does my rule show no results? | [22](#c22) | Inspect the values on both sides of a join |
| Where are the practice exercises and reference tables? | [23](#c23) through [26](#c26) | Try the exercises before checking the answers |

### Where each section runs

Read down this table in writing order. Skip the sections that do not apply. Search often starts with field tests directly. An event variable such as `$e` helps distinguish the records in a join.

| Section | Rules Editor | Search | Decision | Docs |
|---|---|---|---|---|
| `meta` | Required | Omit | What is this rule for? | [Meta syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/meta-syntax) |
| `events` | Required | Event filters can start directly | Which records and values qualify? | [Events syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/events-syntax) |
| `match` | For grouped rules | Optional | Which records belong together? | [Match syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax) |
| `outcome` | Optional | Optional | Which facts should I calculate or return? | [Outcome syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/outcome-syntax) |
| `condition` | Required | For filtering calculated results | Which records or groups pass? | [Condition syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) |
| `options` | Optional | Omit | How should the rule handle empty values or repeats? | [Options syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/options-syntax) |
| `dedup` | Omit | Optional | Which result rows count as duplicates? | [Deduplication](https://docs.cloud.google.com/chronicle/docs/investigation/deduplication-yaral) |
| `order` | Omit | Optional on grouped results | Which calculated row should appear first? | [Statistics](https://docs.cloud.google.com/chronicle/docs/investigation/statistics-aggregations-in-udm-search) |
| `limit` | Omit | Optional | How many rows do I want? | [Statistics](https://docs.cloud.google.com/chronicle/docs/investigation/statistics-aggregations-in-udm-search) |
| `select` or `unselect` | Omit | Optional, choose one | Which columns should appear? | [Select/unselect](https://docs.cloud.google.com/chronicle/docs/investigation/select-unselect) |

A common mistake is to carry the last three lines of a reporting query into a detection. If an analyst wants the ten busiest users, sort and limit in Search. If they want a detection for every user with ten failures, test the count in the rule.

### A short vocabulary for the first pass

- **YARA-L 2.0** [the language Google SecOps uses to search security events and write detection rules]. Use it with logs and detections. Classic file-scanning YARA examples have different sections and inputs. → [Get started](https://docs.cloud.google.com/chronicle/docs/yara-l/getting-started)
- **Named sections** [the parts of a rule such as `meta`, `events`, `match`, `outcome`, `condition` and `options`]. Write each test and calculation in its own named section. → [Meta syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/meta-syntax)
- **Metadata** [facts about a record, such as its source and time]. The `meta` section describes the rule itself. The `metadata` fields describe the incoming event. → [UDM field list](https://docs.cloud.google.com/chronicle/docs/reference/udm-field-list)
- **Correlation** [connecting events that may be related] needs evidence of identity and time. A **key** [the value you compare to connect or group records] can be a user, session, resource or combination of values. → [Windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic)
- **String** [text], **integer** [a whole number], **float** [a number that can include a fraction] and **boolean** [true or false] describe different value types. Type matters when comparing fields. → [Expressions](https://docs.cloud.google.com/chronicle/docs/yara-l/expressions)
- **Syntax** [rules for writing valid code] can be correct while the detection still expresses the wrong behavior. Test both. → [VerifyRule API](https://docs.cloud.google.com/chronicle/docs/reference/parity/rule/verify-rule)

### One question, three product areas

| Product area | What you ask it to do | Form to use | Docs |
|---|---|---|---|
| Search | Show matching events or a table for the selected time | Field filters, optionally `match`, `outcome` and result controls | [Get started with YARA-L](https://docs.cloud.google.com/chronicle/docs/yara-l/getting-started) |
| Dashboards | Show a chart or table that updates as the time range changes | A search that returns the time, grouping fields and measures the chart needs | [Statistics & aggregations](https://docs.cloud.google.com/chronicle/docs/investigation/statistics-aggregations-in-udm-search) |
| Rules | Record a detection when the conditions hold | A named `rule` with `meta`, `events` and `condition`. Add `match`, `outcome` and `options` as needed | [Manage all rules](https://docs.cloud.google.com/chronicle/docs/detection/manage-all-rules) |

A **detection** [a recorded rule match] can exist without an **alert** [a match sent for investigation]. A saved search, a rule test, a detection and an alert answer different questions. Check each separately.

### Read an example like an engineer

- **S01, S02…** are complete Search queries. **R01, R02…** are complete rule drafts. Blocks marked **fragment** belong inside another query.
- The examples use invented records. The thresholds [counts or values that trigger a match] are starting points for practice. Replace product names, fields and values with ones you have observed.
- The offline exercises check expected relationships between events. Google SecOps has not compiled [checked against its language rules] or run these examples here. No alerts have been turned on. Verify every draft in your own environment before enabling it. → [Run rule against historical data](https://docs.cloud.google.com/chronicle/docs/detection/run-rule-historical-data)
- Where documentation differs by product area or release, this guide names the difference. Use the linked product documentation and your editor for the final check. → [YARA-L 2.0 known issues](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-issues)

**Read further**  
[Get started with YARA-L](https://docs.cloud.google.com/chronicle/docs/yara-l/getting-started) · [Single and multiple event rules in YARA-L](https://docs.cloud.google.com/chronicle/docs/yara-l/yara-l-2-0-examples) · [Edit rules in the Rules Editor](https://docs.cloud.google.com/chronicle/docs/detection/manage-all-rules) · [Apply a rule to live data](https://docs.cloud.google.com/chronicle/docs/detection/run-rule-live-data) · [Control columns with select and unselect keywords](https://docs.cloud.google.com/chronicle/docs/investigation/select-unselect) · [Remove duplicate results](https://docs.cloud.google.com/chronicle/docs/investigation/deduplication-yaral) · [Analyze search data with statistics](https://docs.cloud.google.com/chronicle/docs/investigation/statistics-aggregations-in-udm-search)

<a id="c02"></a>

## 02 · Read the event before writing the rule

**Type:** Concept

**Why this exists:** You cannot write a correct filter if you do not know what fields exist, what values they hold, or whether a field can be missing or repeated. Guessing field names produces rules that compile but return nothing.

**What it is:** An inspection exercise. Read a real UDM record, identify which fields carry the identity, action, time and resource you need, and note which fields can be empty, repeated or differently named across products.

**How to use it:** Start with a known event type. Inspect one raw and one UDM record side by side. Write down each field path, its sample value, its type, and whether it can hold multiple values. Then write filters against those exact paths.

**What can go wrong:** Two login products can use different UDM fields for the same concept. A field can be empty on some records. A repeated field holds several values and changes what equality means. The event time may differ from the ingestion time.

> **Reference:** [UDM field list](https://docs.cloud.google.com/chronicle/docs/reference/udm-field-list) · [UDM usage guide](https://docs.cloud.google.com/chronicle/docs/unified-data-model/udm-usage) · [Default parsers](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers)

### A small login record

This is a shortened example for reading, with unrelated fields omitted. It is not an import file.

```json
{
  "metadata": {
    "event_type": "USER_LOGIN",
    "event_timestamp": "2026-12-10T10:04:50Z",
    "product_event_type": "4625"
  },
  "principal": { "ip": ["192.0.2.8"] },
  "target": { "user": { "userid": "maya" } },
  "security_result": [{ "action": ["FAIL"] }]
}
```

The original product event code in this example is text. The account being logged into is `target.user.userid`. For some products, the identity you need may be under `principal.user`. Check both on a real failure and success.

| UDM field or group | Question it answers | What can go wrong |
|---|---|---|
| `metadata.log_type` | Which source type produced this? | Product name and log type can differ |
| `metadata.event_type` | What kind of event is it in UDM? | Many product actions can share a type |
| `metadata.product_event_type` | Which original code or method? | Capitalization, prefixes and versions can differ |
| `metadata.id` | Which UDM record is this? | It is a bytes field. It does not identify a session or cloud object |
| `metadata.product_log_id` | Which original record did the product report? | Check that it is present and unique in the intended scope |
| `principal` | Who or what acted? | A proxy or service account can represent many people |
| `src` | What was the source, if recorded separately? | It need not be the actor |
| `target` | What account, resource or host was acted on? | The account here may become the actor later |
| `intermediary`, `observer`, `about` | What was in the path, observed the action or supplied related detail? | Several entries may exist |
| `security_result` | What action or finding did the product report? | A missing failure is insufficient evidence of success |
| `network`, `extensions`, `additional` | Which protocol, event-specific detail or extra field is available? | A value in the raw log can be missing from UDM |

### S01 · Discover the values first

```search
metadata.event_type = "USER_LOGIN"

match:
  metadata.log_type, metadata.product_event_type, security_result.action

outcome:
  $records = count_distinct(metadata.id)

order:
  $records desc
```

Use a small time range containing a known failure. The expected shape is one row per source, code and reported action, plus a count. A record with several actions can appear in several groups. Also open the plain filter `metadata.event_type = "USER_LOGIN"` to inspect records with empty fields.

### Which time should you compare?

| Field under `metadata` | Meaning | Best use | Docs |
|---|---|---|---|
| `event_timestamp` | When the source says the action occurred | Order of events and time windows | [Timestamp definitions](https://docs.cloud.google.com/chronicle/docs/detection/timestamp-definitions) |
| `collected_timestamp` | When the collection system gathered it, if supplied | Measure time spent before collection | [Timestamp definitions](https://docs.cloud.google.com/chronicle/docs/detection/timestamp-definitions) |
| `ingested_timestamp` | When Google SecOps received it | Estimate arrival delay | [Timestamp definitions](https://docs.cloud.google.com/chronicle/docs/detection/timestamp-definitions) |
| Detection time, outside this UDM record | When the engine generated the detection | Investigate rule timing | [Detection delays](https://docs.cloud.google.com/chronicle/docs/detection/detection-delays) |

A failure at 10:01 received at 10:07 can correctly precede a success at 10:03 received at 10:04. Sorting by arrival reverses that story. A clock set incorrectly at the source can still make event order unreliable.

### S02 · Inspect the actual values

```search
metadata.event_type = "USER_LOGIN"

select:
  metadata.log_type, metadata.product_event_type,
  target.user.userid, principal.user.userid, principal.ip,
  security_result.action, metadata.event_timestamp, metadata.ingested_timestamp
```

Keep one raw and one UDM record for each step. Write down the exact field path, sample value, type and whether the field can contain more than one value. In Search, `select` controls the columns you see. It does not filter records.

**Read further**  
[Unified Data Model field list](https://docs.cloud.google.com/chronicle/docs/reference/udm-field-list) · [UDM usage guide](https://docs.cloud.google.com/chronicle/docs/unified-data-model/udm-usage) · [Timestamp definitions](https://docs.cloud.google.com/chronicle/docs/detection/timestamp-definitions) · [Control columns with select and unselect keywords](https://docs.cloud.google.com/chronicle/docs/investigation/select-unselect) · [Analyze search data with statistics](https://docs.cloud.google.com/chronicle/docs/investigation/statistics-aggregations-in-udm-search)

<a id="c03"></a>

## 03 · meta · Describe the rule

**Type:** Procedure

**Why this exists:** A detection without a description cannot be reviewed, tested or handed off. Another analyst (or your future self) must be able to tell what the rule proves, who owns it, and how severe a match is.

**What it is:** The `meta` section labels the rule with author, description, severity and optional classification. It is documentation inside the rule, not a filter.

**How to use it:** Write one sentence that names the actor, action, what must be shared, the count, the time window and any order. The sentence must describe both a passing case and a failing case. Fill in `author`, `description`, `severity` and any team labels.

**What can go wrong:** A vague description ("suspicious login") cannot be turned into a test. A severity label does not turn on alerting or calculate risk. `meta.author` describes the rule owner; `$e.metadata.vendor_name` describes an event source — they answer different questions.

> **Reference:** [Meta section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/meta-syntax) · [YARA-L 2.0 examples](https://docs.cloud.google.com/chronicle/docs/yara-l/yara-l-2-0-examples)

### A template you can edit

```fragment
meta:
  author = "Identity Detection Team"
  description = "Five or more login failures for one account from one source IP within ten minutes."
  severity = "MEDIUM"
  platform = "Identity"
  data_source = "Login events"
  category = "Authentication"
  version = "1.0"
  reference = "https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-examples"
```

Use simple unquoted keys, one per line, and quoted text values. Put the section first inside the braces. These labels are a suggested team format. Google requires the section. Your team can choose the labels it needs.

| Label | What to write | How to review it | Reference |
|---|---|---|---|
| `author` | Stable team name or contact | Can the analyst find an owner after a staff change? | [Meta syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/meta-syntax) |
| `description` | Observed action and exact rule logic | If you say "then", can you point to an actual time comparison? | [Rule best practices](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-best-practices) |
| `severity` | Expected impact if the event is real | A label alone does not turn on alerting or calculate risk | [Alerting](https://docs.cloud.google.com/chronicle/docs/detection/alerting) |
| `platform`, `data_source` | Product and actual log feed | Filter the feed separately in `events` when needed | [UDM usage](https://docs.cloud.google.com/chronicle/docs/unified-data-model/udm-usage) |
| `category`, `tactic`, `technique` | Optional classification and a verified ATT&CK mapping [a named behavior in a security knowledge base] | Use only when the evidence supports this interpretation | [MITRE ATT&CK](https://attack.mitre.org/) |
| `version`, `reference` | Review version and the source for the logic | Use your own change history too. A string label cannot restore a rule | [VerifyRule](https://docs.cloud.google.com/chronicle/docs/reference/parity/rule/verify-rule) |
| `priority`, `type` | Optional labels from your team's process | Check what the receiving workflow actually reads | [Rule labels](https://docs.cloud.google.com/chronicle/docs/detection/manage-all-rules) |

`meta.author` and `$e.metadata.vendor_name` answer different questions. The first describes the rule owner. The second describes an event source. In detection output, look up a label through `detection.detection.rule_labels["author"]`. Do not rely on the separate `rule_author` field being filled from this label.

**Review exercise** — “Suspicious login” gives no testable promise. “At least five failures for one account and source IP in the ten minutes before a successful login for that pair” specifies two event roles, two shared values, a count and an end event. Change the description when you change any of them.

### Start with a simpler rule

R01 uses one event. R02 adds a threshold and R05 adds the successful login. Keep all three descriptions separate so each tells an analyst exactly what the corresponding rule proves.

### R01 · One reported login failure

```yaral
rule Learn_Login_Failure {
  meta:
    author = "Detection Lab"
    description = "Records one login marked FAIL for a named target account."
    severity = "LOW"

  events:
    $e.metadata.event_type = "USER_LOGIN"
    $e.security_result.action = "FAIL"
    $e.target.user.userid != ""

  outcome:
    $account = $e.target.user.userid
    $source_ips = array_distinct($e.principal.ip)

  condition:
    $e
}
```

For the example in chapter 02, expect account `maya` and IP `192.0.2.8`. A record marked `ALLOW` should fail this test. A mistyped password is a common explanation. Use this as a test rule. One alert per failure would usually create too much work.

| Section, in writing order | What belongs here | Frequent mistake |
|---|---|---|
| `rule Name { … }` | A unique, readable name and the enclosing braces | Pasting the full block into Search |
| `meta:` | Quoted values for author, description, severity [impact if real] and other labels | Expecting a label to change the filter |
| `events:` | Source filters, field checks, value assignments and joins | Defining a new event role that has no equality link |
| `match:` | Grouping values and a time window when comparing multiple events | Adding every field you want to display |
| `outcome:` | Calculations and evidence for the analyst | Returning a list when the expression needs one value |
| `condition:` | The final test for the detection | Treating the order of `and` terms as time order |
| `options:` | Rule behavior such as duplicate suppression [reducing repeated detections] | Confusing it with time grouping |

**First edit.** Add a filter for a log type you observed in S01. Run the same time range again. If the expected failure disappears, go back to its UDM record before adding a second event.

**Second edit.** To require five failures, bind an account in `events`, add a time window in `match` and change `condition` to `#e >= 5`. Rework the outputs for a group of records. R02 shows the full change.

**Read further**  
[Meta section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/meta-syntax) · [Events section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/events-syntax) · [Single and multiple event rules in YARA-L](https://docs.cloud.google.com/chronicle/docs/yara-l/yara-l-2-0-examples) · [Outcome section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/outcome-syntax) · [Condition section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) · [Options section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/options-syntax)

<a id="c04"></a>

## 04 · events · Filter, bind and join

**Type:** Procedure

**Why this exists:** `events` is where you tell the engine which records qualify and how different actions connect. Without this section, a rule has nothing to evaluate — every event matches or nothing does.

**What it is:** The first section inside a rule after `meta`. It contains field tests (predicates), value assignments (placeholders), equality links between event roles, and optional time comparisons. All tests in `events` must be true for an event to participate in that role.

**How to use it:** Bind each event role to a variable (`$fail`, `$ok`, `$create`). Test fields with `=`, `!=`, regex or `in %list`. Link roles by giving them the same placeholder value (`$fail.target.user.userid = $user` and `$ok.target.user.userid = $user`). Order events with timestamp comparisons.

**What can go wrong:** `$user != ""` alone never assigns `$user` — it must follow an equality assignment. Two assignments to the same name (`$user = $raw` then `$user = strings.to_lower(...)`) are two requirements, not one transformation. Empty values are excluded from match keys by default. A repeated field comparison with plain `!=` can keep records containing the excluded value.

> **Reference:** [Events section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/events-syntax) · [Expressions](https://docs.cloud.google.com/chronicle/docs/yara-l/expressions) · [Repeated fields](https://docs.cloud.google.com/chronicle/docs/yara-l/repeated-fields)

| Expression | How to read it |
|---|---|
| `$fail.metadata.event_type = "USER_LOGIN"` | Keep login events in the role named `fail` |
| `$fail.target.user.userid = $user` | Bind [give] the account value to `$user` |
| `$ok.target.user.userid = $user` | Require the success to have the same value |
| `$user != ""` | Reject an empty string after binding |
| `$fail` in `condition` | At least one failure is required |
| `#fail >= 5` | At least five distinct events satisfy the failure role |
| `#user >= 5` | At least five distinct account values, provided `$user` is not a grouping key |
| `$users = count_distinct($fail.target.user.userid)` | Compute an outcome to show or test |

### Names and comments

Use readable names such as `$create`, `$user` and `$failed_count` for the three roles of a variable. Use a rule name beginning with a letter and stick to letters, numbers and underscores. Avoid reserved names like `window_start`. Document why a filter exists with `//` for one line or `/* … */` for a block. For example, `// Keep the original case because object names are case sensitive` explains a decision a future editor could otherwise undo.

### Operators and types

Use `=` for equality, `!=` for inequality, and `<`, `<=`, `>` or `>=` for ordered values. Use numbers for numeric fields and quoted strings for text. An **enum** [a field with a fixed list of allowed values] uses its defined value, even when written in quotes. Regular expressions [patterns for matching text] need strings.

### Negation — exclude a value, or exclude missing too

| Pattern | Meaning | When the field is missing |
|---------|---------|--------------------------|
| `$field != "admin"` | Field exists AND is not "admin" | Excluded (no match) |
| `not($field = "admin")` | NOT (field equals "admin") | Included (match) |
| `$field = ""` | Field is empty text | Included (match) |
| `$field != ""` | Field has any non-empty value | Excluded (no match) |

### Negation with regular expressions — exclude a pattern

| Pattern | Meaning | When the field is missing |
|---------|---------|--------------------------|
| `not re.regex($field, "pattern")` | Field does NOT match the regex | Excluded (no match) — `re.regex` returns `false` |
| `$field != //pattern//` | Inline regex: field does not match pattern | Excluded (no match) |
| `$field = //pattern//` | Field matches the regex | Excluded (no match) |
| `not($field = //pattern//)` | Field does NOT match inline regex | Included (match) |

```fragment
# Keep events where hostname does NOT look like an API server
not re.regex($e.target.hostname, `^api-[0-9]+\.lab\.example$`)

# Same test using inline regex negation
$e.target.hostname != //^api-[0-9]+\.lab\.example$//

# Keep events where command line is NOT base64-encoded PowerShell
not re.regex($e.target.process.command_line, `(?i)-enc\s+\w+`)

# Combine: login failures that are NOT from a known admin IP
$e.security_result.action = "FAIL"
not re.regex($e.principal.ip, `^10\.0\.1\.(10|11|12)$`)
```

```fragment
# Keep events where user exists but is not "admin"
$e.target.user.userid != ""

# Keep events where user is anything except "admin" — including events with no user field at all
not($e.target.user.userid = "admin")

# Keep events that have a hostname field at all (any non-empty value)
$e.principal.hostname != ""
```

> **Reference:** [Expressions, operators, and other constructs](https://docs.cloud.google.com/chronicle/docs/yara-l/expressions) · [re.regex](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-regex)

```fragment
$e.metadata.log_type = "GCP_CLOUDAUDIT"
$e.target.resource.resource_type = "CLOUD_ORGANIZATION"
```

This is the way to check the organization resource type when your events contain that enum. A text pattern on `resource_type` can produce the error “expected string” because the field is an enum. For text matching, use the resource name and inspect whether the name contains the scope you need.

### Group alternatives deliberately

Adjacent tests in `events` normally act like `and`. With explicit operators, `not` takes priority, then `and`, then `or`. Make the intended group clear whenever the logic mixes them.

```fragment
$e.metadata.event_type = "USER_LOGIN"
($e.security_result.action = "FAIL" or
 $e.security_result.action = "BLOCK")
$e.target.user.userid != ""
```

Here either action must still be a login with an account. Only combine the actions if your source uses both for the behavior you want. A policy block can occur before password checking.

### Text, patterns and IP ranges

```fragment
$e.principal.hostname = "LAB-01" nocase
$e.target.hostname = /(^|\.)example\.org$/ nocase
re.regex($e.target.hostname, `^api-[0-9]+\.example\.org$`) nocase
net.ip_in_range_cidr($e.principal.ip, "192.0.2.0/24")
```

The fragment describes an example network event. `^` and `$` mark the start and end of the text. A dot must be escaped to mean a literal dot. `nocase` ignores capitalization for that test. Backticks preserve backslashes. With double quotes, write `"\\."` for a literal dot in a pattern. CIDR [a way of writing an IP range] uses the number after the slash to set the size of the network.

| Need | Example inside `events` | Detail | Reference |
|---|---|---|---|
| Extract one item | `$domain = re.capture($e.target.user.userid, "@([^@]+)$")` | A capture group is the part in parentheses. Use zero or one group and reject an empty result | [re.capture](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-capture) |
| Remove a prefix | `$member = re.replace($e.target.resource.attribute.labels["ser_binding_deltas_member"], "^(user:\|serviceAccount:)", "")` | Check the allowed identity types before removing prefixes | [re.replace](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-replace) |
| Normalize [choose one spelling for] a host | `$host = strings.to_lower($e.principal.hostname)` | Keep the original for review. Preserve case on object paths | [strings.to_lower](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| Combine values | `$label = strings.concat($e.metadata.log_type, "/", $e.metadata.product_event_type)` | Use fields of one event in an assignment. Prefer separate grouping keys for identity | [strings.concat](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| Keep the first nonempty choice | `$who = strings.coalesce($e.principal.user.userid, $e.principal.user.email_addresses)` | Use only when both fields refer to the same person and share a usable format | [strings.coalesce](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |

A new placeholder must trace back to an event field. A line like `$user != ""` alone never assigns it. Avoid building a series of new placeholders from functions of other computed placeholders. Use the original field in a nested expression and check it in the editor.

**Practice.** Match `api-7.example.org` and reject `api-7.example.org.other`. The end marker in the third line makes the difference.

### What can run inside events?

Yes, you can change text, extract parts, build a new key, do field comparisons, check a list, and link multiple event roles **before grouping**. The UDM record remains intact. A placeholder [a reusable name for a value] gives you a second way to use its contents.

| Need | Write inside `events` | What the engine uses | Reference |
|---|---|---|---|
| Select a record | `$a.metadata.event_type = "USER_LOGIN"` | A test | [Events syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/events-syntax) |
| Give a field a name | `$raw = $a.target.user.userid` | One original value per matching account | [Expressions](https://docs.cloud.google.com/chronicle/docs/yara-l/expressions) |
| Build a key | `$key = strings.to_lower($a.target.user.userid)` | A second value with lower-case letters | [strings.to_lower](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| Reject bad keys | `$key != ""` | An explicit empty-value check | [Expressions](https://docs.cloud.google.com/chronicle/docs/yara-l/expressions) |
| Test a pattern | `re.regex($a.target.user.userid, "@")` | A yes/no result | [re.regex](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-regex) |
| Keep only a part | `$suffix = re.capture($a.target.user.userid, "@([^@]+)$")` | Captured text | [re.capture](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-capture) |
| Require the same account elsewhere | `$key = strings.to_lower($b.target.user.userid)` | An equality link between two event roles | [Match syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax) |
| Require order | `$a.metadata.event_timestamp.seconds < $b.metadata.event_timestamp.seconds` | A time test, in addition to an equality link | [Timestamp definitions](https://docs.cloud.google.com/chronicle/docs/detection/timestamp-definitions) |
| Use known values | `$a.principal.hostname in %managed_hosts` | A lookup against a configured list | [Reference lists](https://docs.cloud.google.com/chronicle/docs/yara-l/reference-list-syntax) |
| Detect a count across events | Move to `condition` or `outcome` | Group first so a count has a clear meaning | [Condition syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) |

### A field, a function and a new value

If an identity comes from a policy change, this fragment gives the source value and the shorter comparison value separate names. Only accept the two identity types you mean to process. Use the original value when the type matters.

```fragment
$raw_member = $grant.target.resource.attribute.labels["ser_binding_deltas_member"]
re.regex($grant.target.resource.attribute.labels["ser_binding_deltas_member"], `^(user:|serviceAccount:).+$`)
$member_id = re.replace($grant.target.resource.attribute.labels["ser_binding_deltas_member"],
                        `^(user:|serviceAccount:)`, "")
$member_id != ""
```

For `serviceAccount:reader@lab.example`, the calculated value is `reader@lab.example`. To link a later action, compare it to the field that holds the later actor’s actual email. For example, `$use.principal.user.email_addresses = $member_id` is a possible equality link. Check that the audit record places the recipient and the later actor in those exact fields. A grantor [the person who gives permission] can be different from the recipient.

### Why a second equals sign can lose your result

Read two assignments to the same name as two requirements. The fragment below demands that the original account already equal its lower-case form. For `Maya@Lab.Example` that equality fails.

```fragment
$user = $e.target.user.userid
$user = strings.to_lower($e.target.user.userid)
```

Instead, keep the source and the key under separate names. Each function assignment in this section should draw directly from **one event variable**. You may use multiple fields from that event. Put functions inside one another to avoid assignments that depend only on another computed placeholder.

```fragment
$raw_user = $e.target.user.userid
$domain = strings.to_lower(re.capture($e.target.user.userid, `^[^@]+@([^@]+)$`))
$domain != ""
```

Work from the inside out. The inner call returns `Lab.Example`, the outer call returns `lab.example` and the comparison rejects missing captures. For two events, calculate one side from `$a` and the other from `$b`, then give both the same key name. A function using `$a` and `$b` together cannot make that assignment. For a calculation across roles, consider a joined `outcome`.

**A useful debugging habit** — Start in Search with the original field beside the calculated value. Delay the empty-value check while inspecting misses. Restore it before joining. A value you attach only to show an analyst can often go straight into `outcome`, which keeps an optional field from becoming an extra requirement.

**Read further**  
[Events section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/events-syntax) · [Expressions, operators, and other constructs](https://docs.cloud.google.com/chronicle/docs/yara-l/expressions) · [Match section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax) · [Outcome section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/outcome-syntax) · [Use reference lists and data tables in YARA-L 2.0](https://docs.cloud.google.com/chronicle/docs/yara-l/reference-list-syntax) · [Functions](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) · [Unified Data Model field list](https://docs.cloud.google.com/chronicle/docs/reference/udm-field-list) · [Condition section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) · [UDM resource types](https://docs.cloud.google.com/chronicle/docs/reference/rest/v1alpha/Noun)

<a id="c05"></a>

## 05 · re.* · Test, capture and replace

**Type:** Procedure

**Why this exists:** Text fields rarely arrive in the exact spelling you need. You must test whether a value matches a pattern, extract part of it into a reusable placeholder, or rewrite it before grouping. Without regex, you can only match exact strings.

**What it is:** Four functions that answer different questions about text: `re.regex` tests (yes/no), `re.capture` extracts the first match, `re.capture_all` extracts all matches, and `re.replace` rewrites matches. They use RE2 syntax.

**How to use it:** Pick the function by the question you need answered. Test with `re.regex` in `events`. Extract with `re.capture` into a placeholder, then test that placeholder is not empty. Rewrite with `re.replace` only for display or key-building, never to change stored data.

**What can go wrong:** A miss returns `""` (empty text) — `$domain != "lab.example"` alone lets local accounts through because the capture missed. Two capture groups cause a compile error. RE2 omits lookaround and back-references. Backticks preserve backslashes; double quotes need escaping. An inline regex `$field = //pattern//` matches the whole field; remove anchors to match inside a longer value.

> **Reference:** [re.regex](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-regex) · [re.capture](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-capture) · [re.capture_all](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-capture_all) · [re.replace](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-replace) · [RE2 syntax](https://github.com/google/re2/wiki/Syntax)

| Function | Question | Result for `code=17 code=42` using pattern `code=([0-9]+)` |
|---|---|---|
| `re.regex(text, pattern)` | Did it match anywhere? | `true` |
| `re.capture(text, pattern)` | What was the first captured value? | `"17"` |
| `re.capture_all(text, pattern)` | What were all the captured values? | `["17", "42"]` |
| `re.replace(text, pattern, "x")` | What remains after changing each match? | `"x x"` |

### re.regex — test without extracting

Use a text field. In a rule, the expression itself is a test. In Search you can drop the event prefix for a single source.

```fragment
re.regex($e.target.hostname, `^api-[0-9]+\.lab\.example$`) nocase
```

Inline regex on a field comparison (same test, shorter form):

```fragment
$e.target.hostname = //^api-[0-9]+\.lab\.example$//
```

`API-7.lab.example` passes. `api-7.lab.example.other` fails because the pattern must reach the end of the field. Remove both anchors [the start and end markers] and a match inside a longer value is enough. A literal prefix may be easier to express as `strings.starts_with($e.target.hostname, "api-")` if the case is already consistent.

| Pattern element | Meaning | Example | RE2 Docs |
|---|---|---|---|
| `^` and `$` | Start and end of text by default | `^FAIL$` matches the whole value | [Anchors](https://github.com/google/re2/wiki/Syntax#anchors) |
| `.` and `\.` | An arbitrary character except a newline, and a literal dot | `lab\.example` | [Literal](https://github.com/google/re2/wiki/Syntax#literals) |
| `[0-9]+` | One or more digits | `17` | [Character class](https://github.com/google/re2/wiki/Syntax#character-classes) |
| `[^/]+` | One or more characters other than slash | A single path component | [Character class](https://github.com/google/re2/wiki/Syntax#character-classes) |
| `*`, `+`, `?`, `{2,4}` | Zero or more, one or more, optional, two to four | `[0-9]{2,4}` | [Repetition](https://github.com/google/re2/wiki/Syntax#repetition) |
| `(...)` | Group that saves the matched text | `code=([0-9]+)` | [Grouping](https://github.com/google/re2/wiki/Syntax#grouping) |
| `(?:...)` | Group without saving another value | Use where the RE2 version in your editor accepts it | [Non-capturing](https://github.com/google/re2/wiki/Syntax#grouping) |
| `(?i)`, `(?s)`, `(?m)` | Ignore case, let dot cross newlines, let anchors work per line | For a simple test you can also append `nocase` for case handling | [Flags](https://github.com/google/re2/wiki/Syntax#flags) |

Backticks preserve backslashes. With double quotes use `"lab\\.example"` to represent the pattern `lab\.example`. For a Windows path in backticks, a literal backslash still needs **two** backslashes in the pattern. RE2 [the pattern engine] omits lookaround [checking adjacent text without including it in a match] and references to earlier groups **inside the pattern**. Test an inclusion and an exclusion separately. Replacement text has its own rules below.

### re.capture — choose the whole match or one group

```fragment
$ticket = re.capture($e.metadata.description, `INC-[0-9]+`)
$digits = re.capture($e.metadata.description, `INC-([0-9]+)`)
$digits != ""
```

For `open INC-307 then INC-400`, `$ticket` is `INC-307` and `$digits` is `307` as text. Zero capture groups return the first full match. One returns the first saved part. Two or more cause a compile error [the editor rejects the code]. To get two separate columns, write two calls with one group each.

```fragment
$account = re.capture($e.target.user.userid, `^([^@]+)@[^@]+$`)
$domain  = re.capture($e.target.user.userid, `^[^@]+@([^@]+)$`)
```

A miss returns `""`. The test `$domain != "lab.example"` alone can therefore let plain local accounts through. Add `$domain != ""` if the rule requires a domain. This pattern teaches splitting an account at exactly one `@`. It does not validate complete email syntax.

### re.capture_all — keep several matches

Use zero or one capture group. The function returns an array [a list] of separate, non-overlapping matches. A list with no entries has no second item. Select item 1 for the second entry because indexes [positions in the list] start at zero.

### S14 · Check the first, second and combined codes

```search
metadata.description != ""
re.regex(metadata.description, `code=[0-9]+`)

outcome:
  $first_code = re.capture(metadata.description, `code=([0-9]+)`)
  $second_code = arrays.index_to_str(re.capture_all(metadata.description, `code=([0-9]+)`), 1)
  $summary = arrays.join_string(re.capture_all(metadata.description, `code=([0-9]+)`), ", ")

limit:
  50

select:
  metadata.description, $first_code, $second_code, $summary
```

The sample gives `17`, `42` and `17, 42`. With `code=17` alone the second cell is empty. If your parser uses `security_result[0].description`, substitute that path consistently and check whether index zero covers the records you want.

To return the list itself in a rule without grouping, use the following sections. For a grouped rule decide whether you want a count of events, a set of individual codes, or a set of summaries. Aggregating joined strings preserves whole summaries.

```fragment
events:
  $message = $e.security_result[0].description
  re.regex($e.security_result[0].description, `code=[0-9]+`)
outcome:
  $all_codes = re.capture_all($message, `code=([0-9]+)`)
condition:
  $e
```

### re.replace — change every matching part

```fragment
$member = re.replace($e.target.resource.attribute.labels["ser_binding_deltas_member"],
                     `^(user:|serviceAccount:)`, "")
$reversed = re.replace($e.target.user.userid, `^([^@]+)@([^@]+)$`, `\2/\1`)
```

The first line turns `user:maya@lab.example` into `maya@lab.example`. Keep the original identity type when it affects the join. Only remove prefixes from types the detection intends to accept. The second line turns `maya@lab.example` into `lab.example/maya`. Here `\1` through `\9` refer to saved parts of the pattern and `\0` to the whole match. Multiple capture groups are valid in this replacement use.

| Input | Pattern | Replacement | Output |
|---|---|---|---|
| `a---b--c` | `-+` | `_` | `a_b_c` |
| `maya` | `^user:` | Empty text | `maya`, unchanged on a miss |
| Empty text | `^$` | `unknown` | `unknown` |
| `banana` | `ana` | `X` | `bXna`, because the matches overlap |

An empty pattern can insert text between characters. Use `^$` to select only an empty field. Use `re.capture` when a missing prefix should fail extraction. With `re.replace`, an unchanged value may still become a valid-looking key.

### S15 · Inspect a bucket, its object path and original case

```search
metadata.log_type = "GCP_CLOUDAUDIT"
metadata.product_event_type = "storage.objects.create"
target.resource.name != ""

outcome:
  $bucket = re.capture(target.resource.name, `/buckets/([^/]+)/objects/`)
  $object = re.capture(target.resource.name, `/objects/(.+)$`)

limit:
  50

select:
  target.resource.name, $bucket, $object
```

For `projects/_/buckets/lab-a/objects/Reports/May.csv`, expect `lab-a` and `Reports/May.csv`. A bucket-only record has no object part. Keep empty captures visible while checking the mapping. For production, require the expected parts. Compare actual escaped paths on both sides of the join before decoding them.

**Read further**  
[re.regex](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-regex) · [re.capture](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-capture) · [re.capture_all](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-capture_all) · [re.replace](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-replace) · [RE2 pattern syntax](https://github.com/google/re2/wiki/Syntax) · [Expressions, operators, and other constructs](https://docs.cloud.google.com/chronicle/docs/yara-l/expressions) · [Functions](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) · [Collect Google Cloud Audit Logs](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/gcp-cloudaudit)

<a id="c06"></a>

## 06 · Strings, arrays and maps

**Type:** Procedure

**Why this exists:** Raw event values rarely arrive in the exact form you need for grouping. Names have different case, IPs arrive as lists, URLs embed hostnames, and map keys repeat. You must clean, split and restructure values before they can be used as keys or compared reliably.

**What it is:** String functions (`strings.to_lower`, `strings.trim`, `strings.split`, `strings.concat`, `strings.coalesce`, etc.), array handling (`any`, `all`, `array_distinct`, direct indexing), and map label access (`labels["key"]`). These transform values in `events` before grouping.

**How to use it:** Clean first (`strings.trim`, `strings.to_lower`), then bind the cleaned value as a key. Test repeated fields with `any` or `all`, not plain `!=`. Access map labels by key name. Build composite keys carefully — a slash in a field can make a concatenated key ambiguous.

**What can go wrong:** Lowercasing an account can merge two different identity systems. Concatenating fields with a slash can create ambiguous keys. Repeated fields with `any` match if one item qualifies — `any $ip != "bad"` is true if any IP is not bad. Map keys that repeat use first-value behavior; two changes in one event can be mixed. Direct array indexing inside an outcome is a known issue — bind the item in `events` first.

In one login record let `target.user.userid` hold ` Maya@Lab.Example `, including a space at both ends. Separate the questions "What did the source send?" and "Which spelling should the join use?"

> **Reference:** [Functions](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) · [Repeated fields](https://docs.cloud.google.com/chronicle/docs/yara-l/repeated-fields) · [Expressions](https://docs.cloud.google.com/chronicle/docs/yara-l/expressions)

```fragment
$original = $e.target.user.userid
$clean = strings.trim($e.target.user.userid, " ")
$key = strings.to_lower(strings.trim($e.target.user.userid, " "))
$label = strings.concat($e.metadata.log_type, "/", $e.target.user.userid)
$key != ""
```

`$clean` becomes `Maya@Lab.Example`. `$key` becomes `maya@lab.example`. Lowercase the entire account only if the identity system treats those spellings alike. For object names, case can be meaningful. To merge several fields into a key, prefer separate `match` variables where possible. A slash inside a field can make a concatenated key ambiguous [open to more than one interpretation].

| Goal | Expression inside a rule | What to inspect | Reference |
|---|---|---|---|
| Prefer the first available account value | `strings.coalesce($e.target.user.userid, $e.target.user.email_addresses[0])` | Do the sources use the same account format? | [strings.coalesce](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| Extract the host from a URL | `strings.extract_hostname($e.target.url)` | `https://app.lab.example.org/a` gives `app.lab.example.org` | [strings.extract_hostname](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| Get a registered domain | `strings.extract_domain($e.target.url)` | The same URL gives `example.org`. Multiple services can share it | [strings.extract_domain](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| Get component 2 of a path | `arrays.index_to_str(strings.split($e.target.resource.name, "/"), 1)` | Empty leading parts change positions | [strings.split](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) · [arrays.index_to_str](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| Count occurrences in a string | `strings.count_substrings($e.metadata.description, "code=")` | This counts markers inside a record. `#e` counts events | [strings.count_substrings](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| Check a suffix | `strings.ends_with($e.target.file.full_path, ".csv")` | Test a mixed-case extension too | [strings.ends_with](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| Decode text | `strings.url_decode($e.target.url)` | Keep the original. An encoded slash can change which part you capture | [strings.url_decode](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |

### Repeated values and named labels

A **repeated field** [a field that can hold several values] changes what equality, exclusion and counting mean. An **array** [an ordered list of values] can also be produced by a function. A **map** [a set of keys and their values] lets you read a label by name.

Consider `principal.ip = ["192.0.2.8", "198.51.100.3"]`. Before reading the result, predict whether each test matches.

| Test | Result | Reason |
|---|---|---|
| `any $e.principal.ip = "192.0.2.8"` | Yes | At least one IP matches |
| `all $e.principal.ip = "192.0.2.8"` | No | The second IP differs |
| `any $e.principal.ip != "192.0.2.8"` | Yes | One different IP is enough |
| `all $e.principal.ip != "192.0.2.8"` | No | Use this meaning when the IP must be absent from a populated list |
| `$e.principal.ip[0] = "192.0.2.8"` | Yes | Index zero picks the first item. Order may vary by source |

An unmodified repeated-field comparison can work on individual expanded values. A plain `!=` can therefore retain a record containing the excluded value. Test a mixed list, an empty list and a missing field. Use `re.regex(any $e.principal.ip, "^192[.]0[.]2[.]")` with the modifier on the field. Avoid `any` or `all` when binding a placeholder, joining repeated fields, indexing or using a reference list.

### What did the placeholder capture?

```fragment
$ip = $e.principal.ip
net.ip_in_range_cidr($ip, "192.0.2.0/24")
```

In a grouped outcome, `array_distinct($ip)` shows the matching IP values. With both example addresses, only `192.0.2.8` qualifies. A rule grouped on `$ip` can place one event in multiple groups if more than one IP qualifies.

### A map lookup can lose information

```fragment
$e.target.resource.attribute.labels["ser_binding_deltas_action"] = "ADD"
$e.target.resource.attribute.labels["ser_binding_deltas_role"] = "roles/storage.objectViewer"
```

Google documents first-value behavior when a map key repeats. A policy edit can contain several changes. A role on one change and a member on a different change must never be treated as proof of one grant. Compare each original `bindingDeltas[]` item and verify how it reaches UDM. When row identity is lost, keep the rule as a lead until the mapping preserves each change.

**Indexing rules.** Direct field indices are fixed, nonnegative integers. Index each repeated part of a nested path if using this form. An out-of-range string item can become `""`. Do not mix direct array indexing with map syntax. For an indexed output, bind the chosen item in `events` first, for example `$first_ip = $e.principal.ip[0]`. Then use `$first_ip` in the outcome, with an aggregate when grouping. Direct indexing of a repeated field inside an outcome is a known issue. Functions such as `arrays.index_to_str` have their own argument rules.

**Read further**  
[Repeated fields](https://docs.cloud.google.com/chronicle/docs/yara-l/repeated-fields) · [Expressions, operators, and other constructs](https://docs.cloud.google.com/chronicle/docs/yara-l/expressions) · [Collect Google Cloud Audit Logs](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/gcp-cloudaudit) · [YARA-L 2.0 known issues](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-issues) · [Functions](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)

<a id="c07"></a>

## 07 · match · Keys, time buckets and windows

**Type:** Procedure

### Decide what one row means

Complete the sentence "one result for each ___ during ___." The first blank gives the key. The second gives the time rule. In the Rules Editor, bind the keys in `events`. In Search you can also use a direct UDM field. Put the time expression once, after all the keys.

> **Reference:** [Match section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax) · [Apply YARA-L 2.0 windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic) · [Statistics & aggregations](https://docs.cloud.google.com/chronicle/docs/investigation/statistics-aggregations-in-udm-search)

| Intended unit | Example | Where it fits | Reference |
|---|---|---|---|
| One event | Leave out `match` | Single-record rule or raw Search | [Single event rules](https://docs.cloud.google.com/chronicle/docs/yara-l/yara-l-2-0-examples) |
| One total for a selected range | Leave out `match` and use `outcome: $n = count_distinct(metadata.id)` | Statistical Search | [Statistics](https://docs.cloud.google.com/chronicle/docs/investigation/statistics-aggregations-in-udm-search) |
| One row per user over the selected range | `match: $user` | Search | | [Match syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax)
| One row per user and IP | `match: $user, $ip by 5m` | Fixed Search blocks | | [Windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic)
| One row per domain after extraction | `match: $domain by 5m` | Search, after a function in the event filters | | [Match syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax)
| One row for all logins in each block | Filter to `USER_LOGIN` and group by `metadata.event_type by 5m` | Search. The type now has only one possible value | | [Match syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax)
| One row per server every two hours | `match: principal.hostname over every 2h` | Search. Same fixed grouping as `by 2h` | | [Windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic)
| One group per user in overlapping windows | `match: $user over 10m` | A rule checking for a burst | | [Windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic)
| One starting event per window | `match: $bucket over 30m after $create` | Rule with a required starting event | | [Windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic)
| One ending event per window | `match: $user, $ip over 10m before $ok` | Rule with a required ending event | | [Windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic)
| First hour of an entity’s validity | `match: graph.entity.ip by first hour` | Search on records valid over a time range. Without `first`, a long record can contribute to several hours | | [Windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic)

The `first` modifier for records with a start and end does **not** select the first login per account. For that question, group by the account and find the lowest event time. `over every 5m` and `over 5m` differ by a word and by whether the windows overlap.

**Adding a key changes the question.** Suppose IP A has failures for Maya, Leo and Sam. Grouping by IP gives one group with three users. Grouping by IP and user gives three groups with one user each. A threshold of three users becomes impossible for each pair. Keep values that you only want to see in `outcome`.

### Empty keys and failed extractions

Ordinary match placeholders exclude zero values by default. These include empty text, numeric zero, false and the first enum value. A placeholder assigned by a function is an important exception. A missed capture can put unrelated records together under `""`. Always decide what to do with the missed value in `events`. Chapter 10 covers the separate rule option that allows zero keys.

### Choose the clock

**For a chart with `span=5m`, start with `by 5m` in Search.** For a rule asking whether related events occur within a period, choose a window based on whether a particular event should set its start or end.

| Question | Match clause | What it does | Reference |
|---|---|---|---|
| How many failures per user in the whole selected range? | `$user` | Search groups everything in range for that user | [Match syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax) |
| How many in each fixed five minutes? | `$user by 5m` | Tumbling [separate, consecutive time blocks] | [Windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic) |
| Do enough events share a five-minute window? | `$user over 5m` | Hop [overlapping blocks with start times chosen by the system] | [Windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic) |
| What follows each creation? | `$user over 5m after $create` | Sliding [the event sets a window edge] looking forward | [Windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic) |
| What precedes each success? | `$user over 5m before $ok` | Sliding, looking backward | [Windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic) |

Google documents `by` for statistical Search and Dashboards. Its rule window guide also shows `by` in Rules as a preview [a feature that can vary by region or account]. Test availability before relying on it in a rule. Use `before` and `after` in the Rules Editor for these examples. The dedicated window guide marks them as Rules-only for ordinary queries. Some example pages show different behavior.

### S03 · Failures per user per five minutes

Each event records one user in `target.user.userid` and one action in `security_result.action`. Use the same field names in your own environment.

```search
metadata.event_type = "USER_LOGIN"
security_result.action = "FAIL"
$user = target.user.userid
$user != ""

match:
  $user by 5m

outcome:
  $failures = count_distinct(metadata.id)

order:
  window_start asc
```

Choose a line chart. Use the time bucket as the horizontal axis, `$failures` for height and `$user` for the separate lines. In some views `window_start` is displayed as `TIME_BUCKET`. If the editor does not accept the optional ordering, remove the `order` section and sort the results by time in the view.

S03 counts unique UDM record IDs per user per bucket. For a strict reading check the selected range, time zone, partial first and last buckets, missing results, source filters and series limits. A missing data point and a recorded zero are different.

### Work through the boundary

All rows have user `maya` and IP `192.0.2.8`. Times are UTC [the common time standard].

| ID | Time | Action | Fixed five-minute bucket start |
|---|---|---|---|
| F1 | 10:04:30 | FAIL | 10:00 |
| F2 | 10:04:50 | FAIL | 10:00 |
| F3 | 10:05:05 | FAIL | 10:05 |
| F4 | 10:05:20 | FAIL | 10:05 |
| F5 | 10:05:40 | FAIL | 10:05 |
| S1 | 10:06:00 | ALLOW | 10:05 |

- **Fixed buckets** give counts of 2 and 3. Neither reaches 5.
- **One possible hop window** starting at 10:03 contains all five failures. You cannot specify that this is the exact window Google will generate. Summing counts across overlapping windows can double-count records.
- **Five minutes before S1** looks back to 10:01. All five failures qualify. Move S1 to 10:05:10 and only three precede it.



### Time controls to keep separate

| Control | Example | What changes | Reference |
|---|---|---|---|
| Search time picker | Last 24 hours | Records available to the query | [Get started](https://docs.cloud.google.com/chronicle/docs/yara-l/getting-started) |
| Fixed interval | `by 5m` | Width of each reporting block | [Windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic) |
| Rule window | `over 10m` | Which events can qualify together | [Windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic) |
| Rule schedule | Every 10 minutes, if eligible | How often the engine evaluates the rule | [Rule scheduling](https://docs.cloud.google.com/chronicle/docs/detection/rule-execution-frequency) |
| Suppression | `suppression_window = 1h` | Which completed detections are treated as repeats | [Options syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/options-syntax) |

Search also supports `over every 5m` for fixed grouping. `over 5m` has different behavior. In statistical Search, time units also include week and month. For rules start with short `m`, `h` or `d` windows. Google’s general match table lists 1 minute–48 hours, the rule preview for `by` lists up to 72 hours, and the scheduler separately describes some longer rules. Check the specific feature in your editor before designing long periods.

Use `window_start` and `window_end` only with a defined window, in supported sections such as `outcome`, `condition` or query `order`. They are reserved words without `$`. The first and last observed event times are separate measurements.

**Read further**  
[Apply YARA-L 2.0 windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic) · [Match section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax) · [Analyze search data with statistics](https://docs.cloud.google.com/chronicle/docs/investigation/statistics-aggregations-in-udm-search) · [Understand rule run scheduling](https://docs.cloud.google.com/chronicle/docs/detection/rule-execution-frequency) · [Options section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/options-syntax)

<a id="c08"></a>

## 08 · outcome · Reuse values and calculate statistics

**Type:** Procedure

### How to return something you already assigned

A **scalar** [a single value] can be copied straight to an outcome when the event field has only one value and there is no `match`. A group has potentially many values. Choose whether you need a list, a count, a numerical total, or text from a particular event. Give the outcome a fresh name.

> **Reference:** [Outcome section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/outcome-syntax) · [Use aggregations](https://docs.cloud.google.com/chronicle/docs/investigation/use-aggregations-in-yaral-detection-rules) · [Functions](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)

### R16 · Return the captured domain from one event

```yaral
rule Learn_One_Failure_With_Domain {
  meta:
    author = "Detection Lab"
    description = "One failed login with a domain in the target account."
    severity = "LOW"

  events:
    $e.metadata.event_type = "USER_LOGIN"
    $e.security_result.action = "FAIL"
    $raw = $e.target.user.userid
    $domain = strings.to_lower(re.capture($e.target.user.userid, `^[^@]+@([^@]+)$`))
    $domain != ""

  outcome:
    $reported_account = $raw
    $reported_domain = $domain
    $observed_ips = array_distinct($e.principal.ip)

  condition:
    $e
}
```

For `Maya@Lab.Example`, the second outcome is the text `lab.example`. The original account remains available. The IP field can carry several values even on one event, so this rule collects the IPs as a list.

### R17 · Reuse the same value after grouping

```yaral
rule Learn_Failures_Across_Accounts_In_One_Domain {
  meta:
    author = "Detection Lab"
    description = "At least three failed login events and two distinct account strings for one domain within five minutes."
    severity = "MEDIUM"

  events:
    $e.metadata.event_type = "USER_LOGIN"
    $e.security_result.action = "FAIL"
    $raw = $e.target.user.userid
    $domain = strings.to_lower(re.capture($e.target.user.userid, `^[^@]+@([^@]+)$`))
    $domain != ""

  match:
    $domain over 5m

  outcome:
    $reported_domains = array_distinct($domain)
    $attempts = count_distinct($e.metadata.id)
    $accounts = count_distinct($raw)
    $examples = array_distinct($raw)
    $earliest_account = window.first($e.metadata.event_timestamp.seconds, $raw)
    $first_s = min($e.metadata.event_timestamp.seconds)
    $last_s = max($e.metadata.event_timestamp.seconds)
    $elapsed_s = $last_s - $first_s
    $risk_score = if($accounts >= 5, 75, 40)

  condition:
    $e and $attempts >= 3 and $accounts >= 2
}
```

Suppose three separate failures occur at seconds 5, 15 and 60 for `a@lab.example`, `a@lab.example` and `b@lab.example`. The rule can return `["lab.example"]`, 3 attempts, 2 accounts, `a@lab.example` as the first account, 55 seconds elapsed and a score of 40. Two accounts and three events prove activity across names. They do not prove one person caused it. If a single client is required, add a source key and test shared gateways.

| Source you already have | One event, no grouping | Grouped rule | Reference |
|---|---|---|---|
| Single string `$domain` | `$reported_domain = $domain` | `$reported_domains = array_distinct($domain)` | [array_distinct](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| A single string required in a grouped result | Copy the single text | `$reported_domain = window.first($e.metadata.event_timestamp.seconds, $domain)` when the key is constant | [window.first](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| User field | `$account = $e.target.user.userid` | `$accounts = count_distinct($e.target.user.userid)` | [count_distinct](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| Repeated IP | `$ips = array_distinct($e.principal.ip)` | Same expression, now across the group | [array_distinct](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| Size field | `$bytes = $e.network.sent_bytes` | `$bytes = sum($e.network.sent_bytes)` if each row is one measurement | [sum](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| Previous outcome | Use its name in a later calculation | `$elapsed_s = $last_s - $first_s` uses two finished results | [Outcome syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/outcome-syntax) |

With `match`, even a placeholder that is a grouping key must be aggregated if you refer to it as a value in a new outcome. In Search the key is already available for display. Simply include `$domain` in `select` if no extra outcome is necessary.

### Three easy mistakes

1. `$domain = $domain` attempts to reuse an existing name. Give the reported value its own name.
2. `$peak = max($attempts)` tries to aggregate an outcome twice. Use `$attempts` directly for a score, or put the earlier calculation in a separate Search stage if you need a maximum of counts.
3. `array_distinct` gives a limited set for review. Use a separate `count_distinct` over the original field for thresholds. Avoid calling `arrays.length` on a previous outcome or applying `any` and `all` to outcome variables.

### Pick a calculation for a group

An **aggregate** [one result calculated from many values] turns a set of events into evidence you can read. Use the condition to decide when a group should qualify. Use the outcome to explain what happened in that group.

| Question | Expression for a grouped rule | What to watch | Reference |
|---|---|---|---|
| How many distinct records? | `count_distinct($e.metadata.id)` | Different UDM IDs can still come from duplicate source logs | [count_distinct](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| How many rows were included? | `count($e.metadata.id)` | Joins and repeated fields can multiply rows | [count](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| How many unique users? | `count_distinct($e.target.user.userid)` | Reject empty user IDs first | [count_distinct](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| Which users? | `array_distinct($e.target.user.userid)` | A limited sample, without guaranteed chronological order | [array_distinct](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| Keep repeated values? | `array($e.metadata.product_event_type)` | Same output size limit, repeated values retained | [array](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| When did it start or end? | `min($e.metadata.event_timestamp.seconds)` and `max(…)` | These are observed times, separate from window edges | [min/max](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| How much traffic? | `sum($e.network.sent_bytes)` | Confirm one record represents one measurement | [sum](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| What was the average? | `window.avg($e.network.sent_bytes)` | In Search use `avg(network.sent_bytes)` | [window.avg](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| What string came first? | `window.first($e.metadata.event_timestamp.seconds, $e.target.hostname)` | Ties need a decision. Use `window.last` for the latest | [window.first](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |

A single event may have a simple text outcome. With `match`, aggregate event fields and placeholders when they can produce several values. A previously calculated outcome is already a result. Use it directly in later calculations. Avoid `max($already_counted)`. Google lists up to 20 outcome variables. The outcome guide limits array results to 25 sampled items in Rules and Dashboards and 1,000 in Search. Never use array length as a substitute for a large distinct count.

### Why two failures can appear to be six

Suppose two failures link to three successes and every failure precedes every success in the same group. There are 2 × 3 = 6 qualifying pairs. In a join that includes every pair, `count($fail.metadata.id)` can be 6, while `count_distinct($fail.metadata.id)` is 2. A byte value of 100 on each failure could sum to 600 instead of 200. Summing only unique numeric values would also be wrong because the two legitimate values happen to be equal. Compute byte totals on the original event stream before a many-to-many join.

### R08 · Several destinations and a large total

```yaral
rule Learn_Host_Transfer_Volume {
  meta:
    author = "Detection Lab"
    description = "One host reports at least 100 MiB sent across five or more destination hosts in fifteen minutes."
    severity = "MEDIUM"

  events:
    $e.metadata.event_type = "NETWORK_CONNECTION"
    $host = $e.principal.hostname
    $host != ""
    $e.target.hostname != ""
    $e.network.sent_bytes > 0

  match:
    $host over 15m

  outcome:
    $total_bytes = sum($e.network.sent_bytes)
    $destinations = count_distinct($e.target.hostname)
    $destination_sample = array_distinct($e.target.hostname)
    $connections = count_distinct($e.metadata.id)
    $risk_score = if($destinations >= 20, 75, 55)

  condition:
    $e and $total_bytes >= 104857600 and $destinations >= 5
}
```

Five records with distinct destinations and 20 MiB each reach 100 MiB [104,857,600 bytes]. Four destinations at the same total fail the destination test. This rule excludes IP-only flows and may include internal transfers. Verify whether byte measurements are per connection or running totals. Backup and deployment jobs are routine explanations.

### Conditional calculations

- `if(test, value_if_true, value_if_false)` chooses one value. Keep both branches the same type.
- `max(if($e.target.port = 443, 1, 0))` asks whether any qualifying event used port 443. This requires a suitable event source.
- `sum(if($e.target.port = 443, 1, 0))` counts qualifying rows and inherits the multiplication problem above.
- `$risk_score` feeds risk calculations. `$risk_entity_to_score_user` can identify the account that should receive the score, where supported. Check that this is the intended account before assigning risk.
- Use `+`, `-`, `*`, `/` and integer `%` for arithmetic. Guard zero denominators. Byte fields can be unsigned [unable to represent negative values]. For arithmetic with signed integer constants, convert compatible values deliberately, for example `cast.as_int($e.network.sent_bytes) * 2`. Check ranges before conversion.

**Condition detail.** For event presence use `$e`, for a count use `#e`, and for an outcome use its `$name`. Keep multiple required roles joined by `and`. For alternatives in a single role, express them as one grouped filter in `events`. The condition guide restricts event-level `or` and warns against mixing alternatives with missing-event logic. Use separate rules when the alternatives describe different chains.

### R19 · Compare one large observation with the group average

This is a second way to use statistics. The group comes from `match` and the numbers come from records in that group. The rule flags a host when one connection reports more than three times the group average, with at least five observed connections. No historical metric is requested.

```yaral
rule Learn_Large_Connection_Compared_With_Group {
  meta:
    author = "Detection Lab"
    description = "One connection exceeds three times the mean sent bytes for at least five connections on a host in ten minutes."
    severity = "LOW"

  events:
    $e.metadata.event_type = "NETWORK_CONNECTION"
    $host = $e.principal.hostname
    $host != ""

  match:
    $host over 10m

  outcome:
    $records = count_distinct($e.metadata.id)
    $mean_bytes = window.avg($e.network.sent_bytes)
    $peak_bytes = max($e.network.sent_bytes)
    $cutoff = 3 * $mean_bytes
    $excess = $peak_bytes - $cutoff

  condition:
    $e and $records >= 5 and $excess > 0.0
}
```

Take five unique connection events, each with one byte measurement. Their values are 0, 10, 10, 10 and 70. Assume the zero was measured, and that the source reports one finished connection per row. The total is 100, the average is 20 and the cutoff is 60. The peak is 70. The rule qualifies. This is a demonstration with tiny values. Decide on a real minimum volume, source and traffic direction before using it.

| Calculation on those five values | What it tells you | Reference |
|---|---|---|
| `window.avg($e.network.sent_bytes)` | Mean of 20 with the zero included | [window.avg](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| `window.avg($e.network.sent_bytes, true)` | Mean of 25 when ignoring zero. The cutoff becomes 75 and this group fails | [window.avg](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| `window.median($e.network.sent_bytes)` | Median [middle value after sorting] of 10 | [window.median](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| `window.mode($e.network.sent_bytes)` | Mode [most common value] of 10. Ties can give different answers | [window.mode](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| `window.range($e.network.sent_bytes)` | Gives the low and high pair, 0 and 70. To get a single difference, subtract the minimum from the maximum | [window.range](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| `window.stddev($e.network.sent_bytes)` | Spread measured in bytes. A large single observation changes it | [window.stddev](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| `window.variance($e.network.sent_bytes)` | Spread measured in squared bytes | [window.variance](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| `window.percentile($e.network.sent_bytes, 95)` | Preview calculation for the 95th percentile. Confirm support and test a much larger sample | [window.percentile](https://docs.cloud.google.com/chronicle/docs/preview/detection-engine/yara-l-2-0-functions/window-percentile) |
| `window.first($e.metadata.event_timestamp.seconds, $e.target.hostname)` | Hostname associated with the earliest observed time. Swap in `window.last` for the latest | [window.first](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |

A large value raises its own average. With three or fewer nonnegative observations, no value can be **greater than** three times their mean, since three times the mean is at least the total. That is one reason to require a minimum number of observations. Comparing to a separate reference period changes this behavior. Another subtle choice is whether the feed uses zero for missing measurements. Make that decision before switching the second argument to `true`.

**A quick placement test** — Compare the host’s peak and mean in R19 for a current-window decision. Use S20 to read previous daily counts. Use S22 for statistics over a series of custom blocks. Moving `avg` onto a field inside one block answers a different question from averaging its counts across many blocks.

**Read further**  
[Use aggregations in YARA-L queries](https://docs.cloud.google.com/chronicle/docs/investigation/use-aggregations-in-yaral-detection-rules) · [Functions](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) · [Outcome section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/outcome-syntax) · [window.percentile • preview](https://docs.cloud.google.com/chronicle/docs/preview/detection-engine/yara-l-2-0-functions/window-percentile) · [Use metrics functions for Risk Analytics rules](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) · [Condition section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) · [YARA-L 2.0 known issues](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-issues)

<a id="c09"></a>

## 09 · condition · Decide which groups qualify

**Type:** Procedure

Use `events` to define a candidate [one record that might qualify]. Use `condition` to decide whether the required event roles and calculated facts qualify together. A condition in Search filters the result table. A rule needs the condition to decide when to create a detection.

> **Reference:** [Condition section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) · [Search conditions](https://docs.cloud.google.com/chronicle/docs/investigation/yara-l-2-0-conditions)

| Write this | Meaning | What can go wrong | Reference |
|---|---|---|---|
| `$e` or `#e > 0` | At least one distinct event in that role | A single hit can qualify | [Condition syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) |
| `#e >= 5` | At least five distinct events | This tells you nothing about the number of users | [Condition syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) |
| `#user >= 3` | At least three distinct values of a placeholder | Use a placeholder outside the match keys | [Condition syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) |
| `$a and $b` | Both roles must exist | Either can occur first without a time test | [Condition syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) |
| `$a and #b = 0` | Required A with no qualifying B | A missing log can look like a missing action | [Condition syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) |
| `$a and #b >= 0` | A required, B optional | B can exist. This is not an absence test | [Condition syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) |
| `$e and $attempts >= 3` | At least one event and a numeric outcome threshold | Use the computed name with `$` | [Outcome syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/outcome-syntax) |
| `$e and $score > 2.5` | Compare a decimal outcome to a decimal value | Check that the types agree | [Expressions](https://docs.cloud.google.com/chronicle/docs/yara-l/expressions) |
| `$e and $tier = "HIGH"` | Test a text outcome using `=` or `!=` | A text label cannot serve as a numeric score | [Expressions](https://docs.cloud.google.com/chronicle/docs/yara-l/expressions) |
| `$e and arrays.contains($examples, "a@lab.example")` | Test membership in a returned list | A limited list may omit a real value. Filter the input for an exact requirement | [arrays.contains](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |

### Rules for combining conditions

A **bounded** test [one that requires a record] includes `$a` and `#a >= 1`. An **unbounded** test [one that can succeed with zero records] includes `#b = 0` and `#b < 3`. For ordinary event-based absence rules, require at least one actual event. The event that sets a sliding window edge must be required. Cover every event role in the condition, directly or through its bound value.

Use `and` between different event roles. Google restricts `or` in event and placeholder conditions to one event variable and disallows it with unbounded tests. Use `#b = 0` for missing events. Outcome comparisons support their own boolean logic, including `not`. Put related tests in parentheses. Do not use a match key as a condition variable. Put `$domain != ""` in `events`, then test `$accounts` in `condition`.

### S16 · Require two of three signals in Search

```search
metadata.event_type = "USER_LOGIN"
security_result.action = "FAIL"
$ip = principal.ip
$ip != ""
target.user.userid != ""

match:
  $ip by 10m

outcome:
  $failures = count_distinct(metadata.id)
  $accounts = count_distinct(target.user.userid)
  $sources = count_distinct(metadata.log_type)

condition:
  2 of [
    $failures >= 5,
    $accounts >= 3,
    $sources >= 2
  ]

order:
  $failures desc
```

Six records, three users and one source pass two checks. Six records, one user and one source pass only one. Confirm that different sources represent different evidence. The same login copied into two feeds can inflate this test. Google documents `N of`, `any of` and `all of` for Search conditions. For a rule, a readable alternative is to add three scores after calculating the three counts.

```fragment
  $signals = if($failures >= 5, 1, 0) + if($accounts >= 3, 1, 0) + if($sources >= 2, 1, 0)
condition:
  $e and $signals >= 2
```

Place the first line at the end of `outcome`, after defining each of the three numbers. In the rule, use an event variable and a supported rule window. Chapter 17 goes further into missing-event timing.

**Read further**  
[Condition section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) · [Search conditions and N of X](https://docs.cloud.google.com/chronicle/docs/investigation/yara-l-2-0-conditions) · [Outcome section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/outcome-syntax) · [Match section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax)

<a id="c10"></a>

## 10 · options · Empty keys and repeat findings

**Type:** Procedure

Put `options` last in a rule. The two settings below solve different problems.

| Option | Default | When to consider changing it |
|---|---|---|
| `allow_zero_values = true` | False | A legitimate group uses zero, false or empty text as a key |
| `suppression_window = 1h` | Disabled | Several detections for the same key should be treated as repeats during a fixed period |

### When zero is a legitimate value

Suppose a numeric result code of 0 means success. Grouping directly on that value can remove successful rows by default. If you need the zero group and can tell missing codes from real zero codes, place the following after the condition.

```fragment
options:
  allow_zero_values = true
```

This option affects the rule’s match keys. It cannot create records for an empty time period or undo an explicit `$code != 0` filter. Check all the other keys before enabling it. A missing account must never silently link otherwise unrelated customers. Chapter 07 explains why function outputs need their own tests.

### R18 · Reduce repeated findings for one account

```yaral
rule Learn_Failure_Per_Account_With_Suppression {
  meta:
    author = "Detection Lab"
    description = "Records a failed login with repeat findings limited per target account."
    severity = "LOW"

  events:
    $e.metadata.event_type = "USER_LOGIN"
    $e.security_result.action = "FAIL"
    $account = $e.target.user.userid
    $account != ""

  outcome:
    $suppression_key = $account
    $reported_user = $account

  condition:
    $e

  options:
    suppression_window = 1h
}
```

With a single-event rule, the special outcome `$suppression_key` sets which findings are treated as repeats. Without it, suppression can be global. Maya and Leo should be independent here. In a system with duplicate account names across customer domains, scope the rule or include that domain in the key.

In a grouped multi-event rule, the match variables determine suppression. For R02, `$user, $ip over 10m` means separate pairs. Add `suppression_window = 1h` in `options`. The suppression interval must be **longer** than the match interval. Adding a key solely to reduce suppression also changes which events contribute to the count.

Google describes fixed, separate suppression windows. Two findings close in time can fall on opposite sides of a boundary. **Run test does not apply suppression.** Check the rule logic in Test, then verify suppression separately in an approved controlled deployment. Search `dedup` changes returned rows only.

**Read further**  
[Options section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/options-syntax) · [Match section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax) · [Edit rules in the Rules Editor](https://docs.cloud.google.com/chronicle/docs/detection/manage-all-rules)

<a id="c11"></a>

## 11 · Search · Dedup, order, limit and select

**Type:** Procedure

A Search query often finishes with a table and a sort. In YARA-L Search, the writing order after `condition` is `dedup`, `order`, `limit`, then either `select` or `unselect`. Skip any you do not need. A rule ends earlier, with `condition` and optional `options`.

| Task | Search section | What happens |
|---|---|---|
| Remove repeated result keys | `dedup: $user` | Keeps a representative result. Avoid assuming the newest one survives |
| Rank large to small | `order: $failures desc` | Highest calculated count first |
| Rank small to large | `order: $failures asc` | Lowest calculated count first. Ascending is the default |
| Return at most ten rows | `limit: 10` | Applies to the output as a whole |
| Show chosen columns | `select: $user, $failures` | Lists the additional fields in the requested order. Default UI columns may remain |
| Hide an intermediate result | `unselect: $internal_count` | Retains the calculation. Choose this or `select` |

### S17 · Show the busiest five accounts

```search
metadata.event_type = "USER_LOGIN"
security_result.action = "FAIL"
$user = target.user.userid
$user != ""

match:
  $user

outcome:
  $failures = count_distinct(metadata.id)
  $first_s = min(metadata.event_timestamp.seconds)
  $last_s = max(metadata.event_timestamp.seconds)
  $elapsed_s = $last_s - $first_s

condition:
  $failures >= 2

order:
  $failures desc

limit:
  5

select:
  $user, $failures, $elapsed_s
```

Maya with 8 failures precedes Sam with 3. Ana with 1 is removed before sorting. The two time values are used even though only the difference appears. Equal counts can tie at the cut-off. Avoid relying on a particular winner. If you change `match` to `$user by 5m`, the limit now returns five user-and-time rows overall.

If you want all available result columns except the two temporary times, replace the entire `select` section with this.

```fragment
unselect:
  $first_s, $last_s
```

### When to remove duplicates

In an ungrouped query, use a simple single-value field, an event placeholder or a supported ungrouped outcome. In a grouped query, deduplicate on match keys or outcomes. It runs after outcomes have been calculated. If one event joined to six rows, a final `dedup` cannot repair an inflated `sum`. Fix the join or aggregate earlier.

### S18 · Get first and last observed login times by user

```search
metadata.event_type = "USER_LOGIN"
$user = target.user.userid
$user != ""

match:
  $user

outcome:
  $first_seen = earliest(metadata.event_timestamp)
  $last_seen = latest(metadata.event_timestamp)
  $event_count = count_distinct(metadata.id)

order:
  $last_seen desc

select:
  $user, $first_seen, $last_seen, $event_count
```

The timestamp helpers in statistical Search return time values, not a complete event. For whole seconds use `min(metadata.event_timestamp.seconds)` and `max(metadata.event_timestamp.seconds)`. For an associated string in a rule see `window.first` and `window.last` in chapter 08. To require A before B, use a timestamp comparison between the two event variables. Reordering the results cannot make the earlier test true.

### Result limits to check on a large search

Google’s statistical Search page lists a maximum span of 90 days per query, with older data available within retention [the time your organization keeps events]. It lists up to 100,000 statistical results for the interface and long-running search API, and up to 10,000 for the synchronous `instances.udmSearch` response. These are limits on results. An explicit `limit: 5` requests an even smaller table. Narrow the time range first if you are trying to account for every group.

**Read further**  
[Get started with YARA-L](https://docs.cloud.google.com/chronicle/docs/yara-l/getting-started) · [Control columns with select and unselect keywords](https://docs.cloud.google.com/chronicle/docs/investigation/select-unselect) · [Remove duplicate results](https://docs.cloud.google.com/chronicle/docs/investigation/deduplication-yaral) · [Analyze search data with statistics](https://docs.cloud.google.com/chronicle/docs/investigation/statistics-aggregations-in-udm-search) · [Search conditions and N of X](https://docs.cloud.google.com/chronicle/docs/investigation/yara-l-2-0-conditions)

<a id="c12"></a>

## 12 · Worked example · From login to sorted table

**Type:** Worked Example

**Question** — For each five-minute block and email domain, show at least three failure events across two or more distinct account strings. List the busiest groups first. Work with the small sample below before adapting the query to a larger time range.

| ID | UTC time | Target user ID | Action | Calculated domain |
|---|---|---|---|---|
| 01 | 10:01:00 | `a@Lab.Example` | FAIL | `lab.example` |
| 02 | 10:01:15 | `a@Lab.Example` | FAIL | `lab.example` |
| 03 | 10:02:00 | `b@lab.example` | FAIL | `lab.example` |
| 04 | 10:02:15 | `local-service` | FAIL | Empty, removed |
| 05 | 10:03:00 | `c@lab.example` | ALLOW | Filtered out |
| 06 | 10:04:59 | `a@two.example` | FAIL | `two.example` |
| 07 | 10:05:00 | `a@two.example` | FAIL | `two.example` |
| 08 | 10:05:11 | `d@two.example` | FAIL | `two.example` |
| 09 | 10:06:14 | `d@two.example` | FAIL | `two.example` |
| 10 | 10:08:01 | `e@two.example` | FAIL | `two.example` |

### S19 · From a captured field to a sorted table

```search
metadata.event_type = "USER_LOGIN"
security_result.action = "FAIL"
$domain = strings.to_lower(re.capture(target.user.userid, `^[^@]+@([^@]+)$`))
$domain != ""

match:
  $domain by 5m

outcome:
  $block = window_start
  $attempts = count_distinct(metadata.id)
  $accounts = count_distinct(target.user.userid)
  $names = array_distinct(target.user.userid)

condition:
  $attempts >= 3 and $accounts >= 2

order:
  $attempts desc

limit:
  10

select:
  $block, $domain, $attempts, $accounts
```

### Predict the table

| Block start, shown here in UTC | Domain | Attempts | Distinct account strings |
|---|---|---|---|
| 10:05 | two.example | 4 | 3 |
| 10:00 | lab.example | 3 | 2 |

1. **Filter.** Eight of the ten rows survive. Row 05 has a different action. Row 04 has no captured domain.
2. **Transform.** Only the extracted domain is converted to lower case. Counting complete account strings preserves their original case. If `a@Lab.Example` and `a@lab.example` represent the same account, normalize the full account separately before counting.
3. **Group.** There are three populated groups. Row 06 falls one second before the boundary. It forms the only record for `two.example` in the earlier group.
4. **Calculate.** The block label comes from `window_start`. The first actual event in the `lab.example` group occurs at 10:01. For audit work, show that time separately. The displayed format of a bucket can vary by view.
5. **Qualify.** The earlier `two.example` group fails both thresholds. It is removed before ranking.
6. **Rank and display.** The later row is first because it has four failures. Ten is a maximum. The list of names is available for inspection if you add `$names` to `select`. Remove the unused calculation after testing if it is expensive.

### Turn the report into a detection

Compare S19 with R17. The rule names the event `$e` and uses the same extraction. `$domain over 5m` can catch events across 10:05. For the fixed-block requirement use `$domain by 5m` in the rule only where the preview is supported. Keep the event and thresholds in the rule condition. Remove the reporting lines after the condition. The rule can produce a different number of detections because overlapping windows can include different event sets.

**Test a change** — Move row 07 one second earlier. The two groups at `two.example` now contain 2 and 3 records. The later one still qualifies because it contains d and e. Both surviving groups now have 3 failed logins. Compare sets of rows, since count alone no longer determines their order.

**Read further**  
[re.regex](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-regex) · [re.capture](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-capture) · [Expressions, operators, and other constructs](https://docs.cloud.google.com/chronicle/docs/yara-l/expressions) · [Match section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax) · [Apply YARA-L 2.0 windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic) · [Outcome section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/outcome-syntax) · [Search conditions and N of X](https://docs.cloud.google.com/chronicle/docs/investigation/yara-l-2-0-conditions) · [Control columns with select and unselect keywords](https://docs.cloud.google.com/chronicle/docs/investigation/select-unselect) · [Analyze search data with statistics](https://docs.cloud.google.com/chronicle/docs/investigation/statistics-aggregations-in-udm-search)

<a id="c13"></a>

## 13 · metrics.* · Time bins and historical statistics

**Type:** Procedure

**Why this exists:** Google SecOps pre-calculates certain security metrics (login counts, DNS query volumes, network bytes, file executions) and stores them as daily or hourly summaries. `metrics.*` lets you read those pre-calculated summaries instead of scanning every raw event. This is faster and cheaper for historical comparisons, but only works with metrics Google already computes — not with arbitrary UDM fields.

**What it is:** A family of ~22 pre-defined functions (`metrics.auth_attempts_fail`, `metrics.network_bytes_outbound`, `metrics.dns_queries_total`, etc.). Each function is already tied to a specific UDM event type and action. You call it with a time bin (`period`), a history range (`window`), a measure (`metric`), a statistic (`agg`), and one or more dimension keys (UDM fields used as lookup keys).

**How to use it:** Pick the metric function that matches your detection need. Bind the UDM field you want to look up as a dimension. Use `period:1d` with `window:30d` for daily history, or `period:1h` with `window:today` for hourly history. Wrap the call in an aggregation (`max`, `avg`) in `outcome`. Compare the current count to the historical peak or average.

**What can go wrong:** You cannot use `metrics.*` with arbitrary UDM fields — the metric name and supported dimension combinations are fixed by Google. A zero return can mean "no events" or "no history available." Daily history has up to a 6-hour delay. Metric calls work in `outcome` only, not in `events`.

---

### Anatomy of a metrics.* call — each parameter explained

A `metrics.*` call has six named parts. Each answers a different question about the historical data Google has already summarized:

```fragment
metrics.<function_name>(
  period:<time_bin>,
  window:<history_range>,
  metric:<measure>,
  agg:<statistic>,
  <dimension_field>:$dimension_value,
  filter:<keep_if_true>   // optional
)
```

| Parameter | WHY it exists | WHAT it controls | HOW to choose it | Skepticism / when NOT to use |
|-----------|--------------|------------------|------------------|------------------------------|
| **`<function_name>`** | Google pre-computes only specific event populations. You cannot invent a new metric function. | Which event population to look up (e.g., failed logins, DNS queries, outbound bytes). | Match your detection need: `auth_attempts_fail` for login failures, `dns_queries_total` for DNS, `network_bytes_outbound` for bytes sent. | Don't guess. If your event type isn't in the supported list, use raw Search aggregation instead. |
| **`period:`** | The time bin each historical observation covers. | How much time goes into one number (one day, one hour). | Use `1d` for daily comparisons, `1h` for hourly comparisons. | Don't use `5m`, `7d`, or custom periods — Google only supports documented combinations. |
| **`window:`** | How much history to scan and combine. | The lookback range (30 days of daily history, or today's hours). | Use `30d` with `1d`, or `today` with `1h`. | Don't substitute `7d` or `30d` with `1h` — unsupported combinations return errors or empty results. |
| **`metric:`** | What to measure inside each time bin. | `event_count_sum` (count events), `value_sum` (sum bytes), `first_seen`/`last_seen` (timestamps), `num_unique_filter_values` (distinct values of a wildcard field). | Use `event_count_sum` for counts, `value_sum` for byte totals, `num_unique_filter_values` for distinct domains/users. | `value_sum` only works with byte functions. `num_unique_filter_values` needs exactly one wildcard field (`field:*`). |
| **`agg:`** | How to collapse multiple historical bins into one number. | `sum` (add all periods), `max` (largest period), `min` (smallest), `avg` (average nonzero), `stddev` (spread), `num_metric_periods` (count of active periods). | Use `max` for busiest day, `sum` for total across the window, `avg` for typical daily volume. | `avg`/`stddev` exclude zeros. `sum` on daily unique counts double-counts users active on multiple days. |
| **`<dimension_field>:$value`** | The lookup key — which historical bucket to read. | Which entity's history to retrieve (user, IP, hostname, etc.). | Bind the UDM field from the current event: `target.user.userid:$user`, `principal.asset.ip:$ip`. | The dimension must be a supported combination for that function. A missing or mismatched dimension returns zero, not an error. |
| **`filter:`** (optional) | Pre-filter historical observations before `agg`. | Keep only periods meeting a condition (e.g., only days with at least 3 events). | Use metric fields and constants: `filter:event_count_sum >= 3`. | Cannot reference `$user`, threshold placeholders, or event fields from the current rule. |

---

### How the two aggregations differ — inner `agg` vs outer `max(…)`

There are **two** aggregation steps, and confusing them is a common source of wrong results:

1. **Inner `agg:`** collapses each time bin's measurements into one number per period.
2. **Outer `max(…)`** (or `sum`, `avg`) collapses the returned values across all current matched events in the group.

Example: daily failure counts for one user are 2, 4, and 6 across 30 days.
- Inner `agg:max` → 6 (the busiest single day)
- Inner `agg:sum` → 12 (total failures across active days, but counts a returning user on multiple days)
- Inner `agg:avg` → 4 (average of nonzero days only; zeros excluded)

If three current events all refer to the same user, the outer `max(6, 6, 6)` returns 6. The outer `sum(6, 6, 6)` returns 18 — almost certainly wrong.

**Rule:** Use outer `max` when you want "the worst historical day for this entity." Use outer `sum` only when you intentionally want to add across multiple entities, and understand that this can inflate counts.

---

### Why Google pre-computes these metrics (and why you can't just count raw events)

Raw event scanning requires reading every matching UDM record, parsing fields, and computing aggregates at query time. For a 30-day history across millions of logins, that is slow and expensive.

Google pre-computes `metrics.*` summaries at ingestion time:
- **WHY:** Sub-second historical comparisons in detection rules without scanning raw events.
- **WHAT it means:** The metric is already "baked in" with Google's definition of what counts (e.g., `auth_attempts_fail` = `USER_LOGIN` with no `ALLOW` action).
- **HOW you use it:** You read the pre-computed number; you do not re-derive it.
- **Skepticism:** You cannot change Google's definition. If `auth_attempts_fail` counts mixed `FAIL`+`ALLOW` events differently than you expect, you cannot override it — use raw Search instead.


<a id="c13"></a>

**No.** This is the most common mistake with `metrics.*`.

| What you might try | Does it work? | What to use instead |
|---|---|---|
| `metrics.count($e.target.user.userid)` | ❌ No — there is no `metrics.count` | `count($e.metadata.id)` or `count_distinct($e.metadata.id)` in `outcome` |
| `metrics.sum($e.network.sent_bytes)` | ❌ No — `metrics.*` does not take raw UDM expressions | `sum($e.network.sent_bytes)` in `outcome` |
| `metrics.auth_attempts_fail(target.user.userid:$user)` | ✅ Yes — the metric name is fixed; the UDM field is the **dimension** (lookup key) | Use as shown |

**The rule:**

- The **metric name** (`auth_attempts_fail`, `network_bytes_outbound`, `dns_queries_total`, etc.) is fixed by Google. You pick from the ~22 supported functions. Each one is already defined as a specific UDM event type and action (for example, `auth_attempts_fail` means `USER_LOGIN` events where no action was `ALLOW`).
- The **UDM field** (`target.user.userid:$user`, `principal.asset.ip:$ip`) goes in the **dimension** position — it tells Google *which historical bucket to look up*, not what to count.

If you need to count, sum, or average a custom UDM field or expression that is not one of the supported `metrics.*` names, do not use `metrics.*`. Use a regular grouped Search with `count()`, `count_distinct()`, `sum()`, `avg()` in `outcome`, or `window.*` functions in a rule.

---

### Metric function vs metric type vs UDM field — three separate concepts

A `metrics.*` call combines three different things. Confusing them is a common source of errors:

| Concept | Example | Purpose | Fixed by Google? |
|---------|---------|---------|-----------------|
| **Metric function** | `metrics.auth_attempts_fail()` | Which event population to analyse | ✅ Yes — pick from ~22 supported functions |
| **Metric type** | `event_count_sum` | What to measure inside each time bin | ✅ Yes — only 5 documented types |
| **UDM field** | `target.user.userid` | Which entity's history to look up | ❌ No — but must be a supported dimension |

Consider this example:

```yaral
outcome:
    $total = max(metrics.auth_attempts_fail(
        period:1d,
        window:30d,
        metric:event_count_sum,
        agg:sum,
        target.user.userid:$user
    ))
```

| Component | Role |
|-----------|------|
| `metrics.auth_attempts_fail()` | Metric function — which event population (failed logins) |
| `metric:event_count_sum` | Metric type — what to measure (count of events) |
| `target.user.userid:$user` | UDM field — which user's history to look up (dimension) |
| `agg:sum` | How to combine historical bins into one number |

---

### Can we use these five metric types for other activities?

Yes — the same metric types work across different supported metric functions:

| Metric type | Other possible use cases |
|-------------|-------------------------|
| `event_count_sum` | Number of DNS queries, HTTP requests, or process executions |
| `first_seen` | First time a machine queried a domain |
| `last_seen` | Last time a particular file was executed |
| `value_sum` | Total network bytes transferred (restricted to byte functions) |
| `num_unique_filter_values` | Number of different domains queried by a machine |

Google currently documents only these five metric types. `value_sum` is restricted to functions containing `bytes` in their names (e.g., `metrics.network_bytes_outbound`).

---

### Can we create our own custom metrics?

**No.** Google does not provide a way to create custom `metrics.*` functions or custom metric types. You cannot write:

```yaral
# ❌ These do not exist:
metrics.custom()
metrics.gcp_iam_changes()
metrics.event_count()
metrics.service_account_creation()

# ❌ You cannot create a new metric type either:
metric:custom_sum
```

Google controls which historical measurements are available through `metrics.*`. If your detection need isn't covered by one of the ~22 supported functions, you must calculate your own statistics directly from UDM events using regular Search aggregation (`count()`, `count_distinct()`, `sum()`, `avg()`) or multi-stage queries (see S22).

---

### What works vs what does not — side by side

```fragment
# ❌ DOES NOT WORK — metrics.* does not accept raw UDM field expressions
$bad = metrics.sum($e.network.sent_bytes)
$bad = metrics.count($e.target.user.userid)

# ✅ WORKS — fixed metric name + UDM field as dimension (lookup key)
$good = max(metrics.auth_attempts_fail(
  period:1d, window:30d, metric:event_count_sum, agg:max,
  target.user.userid:$user
))

# ✅ WORKS for custom UDM math — use regular outcome aggregation, not metrics.*
outcome:
  $total_bytes = sum($e.network.sent_bytes)
  $login_count = count_distinct($e.metadata.id)
```

---

### Read one call from the inside out

```fragment
$peak = max(metrics.auth_attempts_fail(
  period:1d,
  window:30d,
  metric:event_count_sum,
  agg:max,
  target.user.userid:$user
))
```

| Part | What it controls | In this example |
|---|---|---|
| `metrics.auth_attempts_fail` | Which event population Google has already summarized | `USER_LOGIN` without any `ALLOW` action |
| `target.user.userid:$user` | Dimension [the supported key used to look up the stored observations] | The account value taken from the current event |
| `period:1d` | How much time goes into one observation | One day |
| `window:30d` | The history to combine | Thirty available daily periods |
| `metric:event_count_sum` | What to measure inside each period | Number of unique events |
| Optional `filter:event_count_sum >= 3` | Which historical observations to keep before combining | Keep days with at least three events |
| `agg:max` | How to turn the retained observations into one value | Largest daily count |
| Outer `max(…)` | How to combine the returned values in the current matched group | Keep the highest historical answer in this group |

The two maximums work on different sets. If the daily values for one user are 2, 4 and 6, `agg:avg` gives 4 for that user. If three current events all refer to the same user, the outer `max` sees 4, 4, 4 and returns 4. An outer `sum` would risk returning 12. If the group contains several users the outer maximum selects the largest user result. Include the lookup key in `match` for a per-user answer.

Use metric calls in **`outcome` only**. In a query with `match`, wrap the call in an aggregation. A rule using a metric counts as multi-event even when it has one event variable and no explicit `match`. The product can have separate quotas [usage limits] for these rules.

### Two time combinations

| Period | Window | Meaning |
|---|---|---|
| `1d` | `30d` | Use the latest available daily history that does not overlap the current event interval |
| `1h` | `today` | Use available hours between the end of that daily history and the beginning of the current interval. Include a daily metric in the same query or rule |

Do not substitute `period:5m`, `window:7d` or `period:1h, window:30d`. Use raw Search for custom periods. Google documents a delay of up to six hours after the end of the UTC day before daily history is ready. For example, at 02:00 UTC yesterday’s complete summary might still be pending. `today` can cover a different length from the time since local midnight. The time picker determines which **current records** supply the keys to Search.

### Measures and statistics

| `metric` | Per-period meaning | Good combination |
|---|---|---|
| `event_count_sum` | Unique matching events | `agg:max` for busiest day, `agg:sum` for total |
| `first_seen` | Earliest matching event time in a period | `agg:min` for first observed time, subject to history being available |
| `last_seen` | Latest matching event time in a period | `agg:max` for most recent historical time |
| `value_sum` | Bytes in the period, only in the byte functions | `agg:avg` for mean daily volume on days with nonzero bytes |
| `num_unique_filter_values` | Distinct values of one wildcard field, computed when the query runs | `agg:max` for the largest daily number of countries |

| `agg` | What is combined | Important behavior |
|---|---|---|
| `sum` | Sum of period measurements | Adding daily unique counts counts a returning value on multiple days |
| `max` | Largest measurement | One unusual day can set the comparison for the month |
| `min` | Smallest measurement | Watch for zero when a lookup lacks history |
| `avg` | Average of nonzero measurements | Excludes zeros |
| `stddev` | Standard deviation [how widely values differ from the average] | Excludes zeros |
| `num_metric_periods` | Count of periods with a nonzero measurement | Useful for checking whether there is enough history |

The Search metrics reference also lists `earliest` and `latest` for time. Use S18 for complete Search expressions over raw event timestamps. The daily history examples here use `first_seen` with `min` and `last_seen` with `max`.

### A thirty-day example you can calculate by hand

Take 30 fully observed days. Daily counts on three days are 2, 4 and 6. The remaining 27 days have zero. The total is 12, the maximum is 6 and the count of active days is 3. The metric average is `12 / 3 = 4`. A calendar-day average including all zeros would be `12 / 30 = 0.4`. If you require at least three events per day first, only 4 and 6 remain, so the new average is 5. In real data, establish that the feed was working before treating an empty day as zero.

---

### Supported dimension combinations — which UDM fields work together

A historical function accepts specific **combinations** of fields. Finding each field somewhere on the documentation does not establish that they can be used together. Start with one supported set. Confirm that every lookup value is populated and has the same format as the historical key. A lower-case version that helped a raw join can miss a case-sensitive lookup.

| Function family | Supported dimension combinations | NOT supported |
|-----------------|---------------------------------|---------------|
| `metrics.auth_attempts_*` | `target.user.userid:$user` | `target.user.userid` alone with `target.application` |
| `metrics.dns_queries_*` | `principal.asset.hostname:$host`<br>`principal.asset.ip:$ip`<br>`principal.asset.hostname` + `network.dns_domain` | `network.dns_domain` alone<br>`metadata.log_type`<br>`metadata.product_event_type` |
| `metrics.dns_bytes_outbound` | `principal.asset.hostname:$host`<br>`principal.asset.ip:$ip` | `target.resource.name`<br>`principal.process.command_line` |
| `metrics.network_bytes_*` | `principal.asset.ip:$ip`<br>`principal.asset.hostname:$host` | `principal.ip` (may differ from `principal.asset.ip`) |
| `metrics.file_executions_*` | `metadata.event_type:$type` + `principal.process.file.sha256:$sha` | — |
| `metrics.resource_*` / `metrics.alert_event_name_count` | `principal.asset.asset_id:$asset` + `principal.process.file.full_path:$path` + `security_result.rule_name:$name`<br>`principal.user.userid:$actor` + `metadata.vendor_name:$vendor` + `metadata.product_name:$product` | — |

Even when a field is supported, you must use a supported **combination** of fields. A namespace (the source scope used to keep values such as identical hostnames separate) is optional when tied to a supported entity. For `principal.asset.hostname:$host`, you can add `principal.namespace:$ns` when available. Omitting it can pool namespaces.

A raw `events` filter narrows the current events. It does **not** rewrite the definition of the stored metric. If the metric lacks the field you need, use your own grouped Search.

---

### Worked example 1 · Total DNS queries from a machine

**WHY:** Detect when a host queries far more domains than its historical norm — possible sign of domain generation algorithms (DGA) or data exfiltration over DNS.

**HOW:**

```search
metadata.event_type = "NETWORK_DNS"
$host = principal.asset.hostname
$host != ""

match:
  $host by 1h

outcome:
  $current_dns = count_distinct(metadata.id)
  $peak_daily_dns = max(metrics.dns_queries_total(
    period:1d, window:30d,
    metric:event_count_sum, agg:max,
    principal.asset.hostname:$host
  ))
  $excess = $current_dns - $peak_daily_dns

order:
  $excess desc
```

**Skepticism:** A zero for `$peak_daily_dns` can mean no events OR no history available. Check `$active_days >= 7` before alerting. Daily history has up to a 6-hour delay.

---

### Worked example 2 · First time a machine queried a domain

**WHY:** Detect when a machine queries a domain for the first time — possible sign of new C2 communication or software installation.

**HOW:**

```search
metadata.event_type = "NETWORK_DNS"
$host = principal.asset.hostname
$domain = network.dns_question_name
$host != ""
$domain != ""

match:
  $host

outcome:
  $first_seen_domain = max(metrics.dns_queries_total(
    period:1d, window:30d,
    metric:first_seen, agg:min,
    principal.asset.hostname:$host,
    network.dns_domain:$domain
  ))
```

**Skepticism:** `first_seen` returns the earliest matching event time in a period. `agg:min` gives the earliest observed time. This requires `network.dns_domain` as a dimension combined with `principal.asset.hostname` — `network.dns_domain` alone is not supported.

---

### Worked example 3 · Maximum different domains queried per day

**WHY:** Detect when a host queries an unusually large number of distinct domains — possible sign of DGA or DNS tunneling.

**HOW:**

```search
metadata.event_type = "NETWORK_DNS"
$host = principal.asset.hostname
$host != ""

match:
  $host

outcome:
  $max_unique_domains = max(metrics.dns_queries_total(
    period:1d, window:30d,
    metric:num_unique_filter_values, agg:max,
    principal.asset.hostname:$host,
    network.dns_domain:*
  ))
```

**Skepticism:** `num_unique_filter_values` needs exactly one wildcard field (`network.dns_domain:*`). The `*` marks the field whose distinct values to count. Google allows one such field per calculation. A daily sum would count the same domain on multiple days; `agg:max` gives the largest daily count instead.

---

### S20 · Compare the current login count with daily history

```search
metadata.event_type = "USER_LOGIN"
$user = target.user.userid
$user != ""

match:
  $user

outcome:
  $current = count_distinct(metadata.id)
  $peak_day = max(metrics.auth_attempts_total(
    period:1d, window:30d, metric:event_count_sum, agg:max,
    target.user.userid:$user
  ))
  $mean_active_day = max(metrics.auth_attempts_total(
    period:1d, window:30d, metric:event_count_sum, agg:avg,
    target.user.userid:$user
  ))
  $active_days = max(metrics.auth_attempts_total(
    period:1d, window:30d, metric:event_count_sum, agg:num_metric_periods,
    target.user.userid:$user
  ))

order:
  $current desc

select:
  $user, $current, $peak_day, $mean_active_day, $active_days
```

Select a complete day for the current range if you want to compare day with day. A zero returned for a user can mean there is no matching history. If this report is for established accounts, try adding `condition: $active_days >= 7` before `order`. Seven is a practice choice. For new accounts, investigate missing data as a separate question. A key must occur in the current search to produce a row.

### Dimensions, namespaces and period filters

A historical function accepts specific **combinations** of fields. Finding each field somewhere on the page does not establish that they can be used together. Start with one supported set. Confirm that every lookup value is populated and has the same format as the historical key. A lower-case version that helped a raw join can miss a case-sensitive lookup.

- `target.user.userid:$user` and `target.user.userid:$user, target.application:$app` are different lookups. Projecting only user into `match` while looking up several applications can mix answers.
- A namespace [the source scope used to keep values such as identical hostnames separate] is optional when tied to a supported entity. For `principal.asset.hostname:$host`, you can add `principal.namespace:$ns` when available. Omitting it can pool namespaces.
- A raw `events` filter narrows the current events. It does not rewrite the definition of the stored metric. If the metric lacks the field you need, use your own grouped Search.
- The optional `filter` checks measurements **inside a historical period** before `agg` runs. It can use metric fields, constants and supported expressions. It cannot reference `$user`, a threshold placeholder or an event field. In contrast, a dimension can take a bound placeholder. Separate the named arguments with commas.

```fragment
$busy_day_peak_bytes = max(metrics.network_bytes_outbound(
  period:1d, window:30d,
  metric:value_sum, agg:max,
  principal.asset.ip:$ip,
  filter:value_sum > 1048576 AND event_count_sum > 2
))
```

For one asset IP, a day with 9 MiB in one event fails the count check. A day with 4 MiB in three events passes. If those are the only two days, the result is 4,194,304 bytes. MiB [a unit equal to 1,048,576 bytes] is used only for the explanation. Bind the actual `principal.asset.ip` for this lookup. The similarly named `principal.ip` may have different values.

### S21 · Count countries per day and take the largest count

```search
metadata.event_type = "USER_LOGIN"
$user = target.user.userid
$user != ""

match:
  $user

outcome:
  $peak_countries = max(metrics.auth_attempts_total(
    period:1d, window:30d,
    metric:num_unique_filter_values, agg:max,
    target.user.userid:$user,
    principal.ip_geo_artifact.location.country_or_region:*
  ))

order:
  $peak_countries desc
```

Use exactly one wildcard [the `*` marking the field to count]. Suppose Monday has IN, IN, SE and Tuesday has SE, US. Each day has two unique countries. The peak is 2. A daily sum would be 4. Across the union of both days there are 3 unique countries. Use a raw `count_distinct` over the whole interval for that last question.

### Pair daily and hourly history

A useful question is whether an account has appeared in either available period. The following belongs in a grouped outcome after binding `$user`. The two counts have different units. Test whether either is positive, or test both for zero when investigating unseen users. Avoid adding the counts and calling the result “days”.

```fragment
$seen_days = max(metrics.auth_attempts_success(
  period:1d, window:30d, metric:event_count_sum, agg:num_metric_periods,
  target.user.userid:$user
))
$seen_hours = max(metrics.auth_attempts_success(
  period:1h, window:today, metric:event_count_sum, agg:num_metric_periods,
  target.user.userid:$user
))
```

Both zero means no evidence in those returned measurements. There may be a missing feed, a different name, or a gap before the latest summaries are ready. It cannot prove that this account has never logged in.

---

### Worked example · DNS query volume anomaly (DNS metric)

**WHY:** Detect when a host queries far more domains than its historical norm — a possible sign of domain generation algorithms (DGA) or data exfiltration over DNS.

**WHAT:** Compare the current hour's distinct domain count against the historical daily peak of distinct domains for that host.

**HOW:**

```search
metadata.event_type = "NETWORK_DNS"
$host = principal.asset.hostname
$host != ""
$domain = network.dns_question_name
$domain != ""

match:
  $host by 1h

outcome:
  $current_domains = count_distinct($domain)
  $peak_daily_domains = max(metrics.dns_queries_total(
    period:1d, window:30d,
    metric:num_unique_filter_values, agg:max,
    principal.asset.hostname:$host,
    network.dns_question_name:*
  ))
  $excess = $current_domains - $peak_daily_domains

order:
  $excess desc
```

**Skepticism:** `num_unique_filter_values` needs exactly one wildcard field (`network.dns_question_name:*`). The wildcard field counts distinct values **computed when the query runs**, not pre-stored. A zero for `$peak_daily_domains` can mean no history — check `$active_days >= 7` before alerting.

---

### Worked example · Network bytes outbound spike (byte metric)

**WHY:** Detect when a host sends more bytes than its historical daily maximum — possible data exfiltration.

**WHAT:** Compare current outbound bytes against the historical daily peak for that asset IP.

**HOW:**

```search
metadata.event_type = "NETWORK_CONNECTION"
$ip = principal.asset.ip
$ip != ""

match:
  $ip

outcome:
  $current_bytes = sum(network.sent_bytes)
  $peak_daily_bytes = max(metrics.network_bytes_outbound(
    period:1d, window:30d,
    metric:value_sum, agg:max,
    principal.asset.ip:$ip
  ))
  $excess = $current_bytes - $peak_daily_bytes

order:
  $excess desc
```

**Skepticism:** `value_sum` only works with byte functions (`network_bytes_outbound`, `network_bytes_inbound`, `network_bytes_total`). `principal.asset.ip` and `principal.ip` may hold different values — bind the one that matches your metric's documented dimension. A day with bytes in a single event may fail a `filter:event_count_sum > 2` check even if the byte total is high.

---

### metrics.* vs raw Search aggregation vs multi-stage queries

| Capability | `metrics.*` | Raw Search (`count`, `sum`, `avg`) | Multi-stage queries |
|------------|------------|-----------------------------------|---------------------|
| **Pre-computed history** | ✅ Yes — Google stores daily/hourly summaries | ❌ No — scans raw events | ❌ No — scans raw events |
| **Arbitrary UDM fields** | ❌ No — fixed metric names only | ✅ Yes — any field | ✅ Yes — any field |
| **Custom filters** | ❌ Limited — `filter` uses metric fields only | ✅ Yes — any `events` filter | ✅ Yes — stage 1 can filter anything |
| **Works in detection rules** | ✅ Yes | ⚠️ Search only, not rules | ❌ No — Search/Dashboards only |
| **Query speed** | Fast — reads summaries | Slower — scans raw events | Slowest — multiple stages |
| **History depth** | 30 days daily, today hourly | Limited by time picker | Limited by time picker |
| **Zero means** | No events OR no history | No events | No events |

**When to use `metrics.*`:** You need a fast historical comparison in a detection rule, and Google's pre-defined metric matches your question.

**When NOT to use `metrics.*`:** You need a custom event type, a custom field combination, a filter Google doesn't support, or you're writing Search (not rules). Use raw Search aggregation or multi-stage queries instead.


Read the key letter in the last column with the next table. It gives one documented field set to begin with. The linked references list the other combinations. Names and field sets are specific to each function.

> **Reference:** [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) · [Historical metrics in Search](https://docs.cloud.google.com/chronicle/docs/investigation/yara-l-2-0-metrics-search)

| Function | What qualifies | Key | Reference |
|---|---|---|---|
| `metrics.alert_event_name_count` | Alerts from the supported Carbon Black, CrowdStrike Falcon, Microsoft Graph API Alerts or Microsoft Sentinel feeds | A | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| `metrics.auth_attempts_total` | `USER_LOGIN` | B | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| `metrics.auth_attempts_success` | Login with at least one `ALLOW` | B | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| `metrics.auth_attempts_fail` | Login with no `ALLOW` | B | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| `metrics.dns_bytes_outbound` | Positive sent bytes to 53 over UDP or TCP, or 3000 over TCP | C | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| `metrics.dns_queries_total` | Populated `network.dns.id` | C | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| `metrics.dns_queries_success` | DNS query with response code 0 | C | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| `metrics.dns_queries_fail` | DNS query with response code greater than 0 | C | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| `metrics.file_executions_total` | `PROCESS_LAUNCH` | D | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| `metrics.file_executions_success` | Process launch with at least one `ALLOW` | D | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| `metrics.file_executions_fail` | Process launch with no `ALLOW` | D | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| `metrics.http_queries_total` | Populated `network.http.method` | C | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| `metrics.http_queries_success` | HTTP query with response code below 400 | C | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| `metrics.http_queries_fail` | HTTP query with response code at least 400 | C | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| `metrics.network_bytes_inbound` | Nonzero received bytes | C | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| `metrics.network_bytes_outbound` | Nonzero sent bytes | C | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| `metrics.network_bytes_total` | Either direction nonzero, with both directions added for `value_sum` | C | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| `metrics.resource_creation_total` | `RESOURCE_CREATION` or `USER_RESOURCE_CREATION` | E | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| `metrics.resource_creation_success` | A qualifying creation with at least one `ALLOW` | E | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| `metrics.resource_deletion_success` | `RESOURCE_DELETION` with at least one `ALLOW` | E | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| `metrics.resource_read_success` | `RESOURCE_READ` with at least one `ALLOW` | E | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| `metrics.resource_read_fail` | `RESOURCE_READ` with no `ALLOW` | E | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |

| Key | One supported set of named inputs | Detail to verify | Reference |
|---|---|---|---|
| A | `principal.asset.asset_id:$asset, principal.process.file.full_path:$path, security_result.rule_name:$name` | Check that the alert source records a process path | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| B | `target.user.userid:$user` | Check account format and identity scope | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| C | `principal.asset.ip:$ip` | The asset path is significant. A hostname is another supported choice for these families | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| D | `metadata.event_type:$type, principal.process.file.sha256:$sha` | Verify which process has the file hash [a value used to identify file content] | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |
| E | `principal.user.userid:$actor, metadata.vendor_name:$vendor, metadata.product_name:$product` | Verify all three fields before adding a resource name | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) |

**When NOT to use `metrics.*`:** You need a custom event type, a custom field combination, a filter Google doesn't support, or you're writing Search (not rules). Use raw Search aggregation or multi-stage queries instead.

---

### Detailed skepticism — limitations and failure modes

| Limitation | WHY it matters | HOW to detect it | What to do instead |
|------------|---------------|------------------|-------------------|
| **Fixed metric names only** | Google defines ~22 functions. You cannot create `metrics.custom()` or `metrics.gcp_iam_changes()`. | Your event type isn't in the supported list. | Use raw Search `count()`/`count_distinct()`/`sum()` in `outcome`. |
| **Fixed dimension combinations** | Each function accepts specific field combinations (e.g., `principal.asset.hostname` + `network.dns_domain`). | A lower-case version that worked in a raw join misses the case-sensitive lookup. | Verify the exact dimension set in the metrics functions reference before using. |
| **Zero return is ambiguous** | Zero can mean "no events in history" OR "no history available at all." | The account is new, or the feed had a gap. | Check `num_metric_periods >= N` to confirm sufficient history exists. |
| **6-hour daily delay** | Daily history isn't ready until up to 6 hours after UTC day end. | At 02:00 UTC, yesterday's summary might still be pending. | Don't alert on yesterday's data before 08:00 UTC. Use `window:today` for same-day hourly data. |
| **`outcome` only** | Metric calls cannot appear in `events`. | You try to use `metrics.*` as an event filter. | Move the metric call to `outcome` and test it in `condition`. |
| **Multi-event quota** | A rule using a metric counts as multi-event even with one event variable. | Separate quotas may apply. | Check your rule quotas before deploying metric-based rules at scale. |
| **`avg`/`stddev` exclude zeros** | The average of [2, 4, 6, 0, 0] is 4, not 2.4. | You need calendar-day average including inactive days. | Use `sum` / `num_metric_periods` to compute your own average, or accept the nonzero-only average. |
| **`sum` on daily counts double-counts** | A user active on 5 days counts 5 times in a `sum` of daily unique counts. | You want total unique users across the window, not total user-days. | Use `max` for peak, or raw Search `count_distinct` over the whole interval. |
| **`num_unique_filter_values` is query-time computed** | Distinct values are computed when the query runs, not pre-stored. | You need exactly one wildcard field (`field:*`). | Use raw `count_distinct` over the whole interval for cross-day distinct counts. |
| **Filter cannot reference current fields** | The `filter:` argument cannot reference `$user`, threshold placeholders, or event fields. | Your filter needs a value from the current event. | Apply the filter in `events` or `condition` instead, or use raw Search. |


### S22 · Build custom five-minute bins and apply statistics again

Here you control both the field tests and the length of each block. Stage one counts records in each populated block. Stage two calculates statistics on those counts. This pattern fits Search and Dashboards. Do not paste the stage block into a rule.

```search
stage blocks {
  metadata.event_type = "USER_LOGIN"
  security_result.action = "FAIL"
  $user = target.user.userid
  $user != ""

  match:
    $user by 5m

  outcome:
    $n = count_distinct(metadata.id)
}

$user = $blocks.user

match:
  $user

outcome:
  $observed_blocks = count_distinct($blocks.window_start)
  $mean_per_block = avg($blocks.n)
  $peak_per_block = max($blocks.n)
  $total = sum($blocks.n)

order:
  $peak_per_block desc
```

For three populated blocks with 2, 3 and 7 failures the output is 3 blocks, an average of 4, a peak of 7 and a total of 12. If your range covered four full blocks and the missing one was known to be zero, the average across the whole range would be 3. The stage averages returned rows. Verify partial windows, missing data and time alignment before changing the denominator [the number you divide by].

**Where to continue** — S09 applies a minimum count before counting qualifying blocks. R13 compares a short burst to a historical daily peak. For a chart, use stage one by itself. For a custom five-minute decision in a live rule, use a supported rule window and a current threshold or an independently maintained reference value.

**Read further**  
[Use metrics functions for Risk Analytics rules](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) · [Historical metrics in Search](https://docs.cloud.google.com/chronicle/docs/investigation/yara-l-2-0-metrics-search) · [Match section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax) · [Analyze search data with statistics](https://docs.cloud.google.com/chronicle/docs/investigation/statistics-aggregations-in-udm-search) · [Use aggregations in YARA-L queries](https://docs.cloud.google.com/chronicle/docs/investigation/use-aggregations-in-yaral-detection-rules) · [Create multi-stage queries](https://docs.cloud.google.com/chronicle/docs/investigation/multi-stage-yaral) · [Apply YARA-L 2.0 windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic) · [Outcome section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/outcome-syntax)

**Verified on:** Google SecOps (Chronicle) YARA-L 2.0 documentation, 13 December 2026. Metric function names, dimension combinations, and parameter support checked against official documentation. Example queries have not been executed against a live tenant.

<a id="c14"></a>

## 14 · Thresholds and distinct counts

**Type:** Concept · Procedure

A multi-event rule can use just **one event variable**. The important question is whether one record is enough to satisfy the test.

### R02 · Repeated failures for one account and IP

```yaral
rule Learn_Failures_One_Account_One_IP {
  meta:
    author = "Detection Lab"
    description = "Five or more failed logins for one account from one IP in ten minutes."
    severity = "MEDIUM"

  events:
    $e.metadata.event_type = "USER_LOGIN"
    $e.security_result.action = "FAIL"
    $user = $e.target.user.userid
    $ip = $e.principal.ip
    $user != ""
    $ip != ""

  match:
    $user, $ip over 10m

  outcome:
    $failed_events = count_distinct($e.metadata.id)
    $first_failure = min($e.metadata.event_timestamp.seconds)
    $last_failure = max($e.metadata.event_timestamp.seconds)

  condition:
    #e >= 5
}
```

The chapter 07 records qualify in a window containing F1–F5. If F5 has another IP, the largest pair has four failures. If a company gateway shares an IP among users, the account still separates them. If the same username exists in two identity systems, constrain the log source and add an observed domain or customer key.

### Change R02 into a fixed-bucket rule

If your Rules Editor supports the preview, keep R02’s `events` section and replace the remainder with the fragment below. Rename the rule and update its description. This requires five failures in the **same clock block**, so the chapter 07 sample fails even though R05 qualifies.

```fragment
match:
  $user, $ip by 5m

outcome:
  $failed_events = count_distinct($e.metadata.id)
  $block_start = window_start
  $block_end = window_end

condition:
  #e >= 5
```

If this form is unavailable in Rules, use S03 for fixed reporting. Replacing `by` with `over` changes which events can count together.

### R03 · Many accounts from one IP

```yaral
rule Learn_Many_Accounts_Failing_From_One_IP {
  meta:
    author = "Detection Lab"
    description = "At least fifteen failures against at least five accounts from one IP in ten minutes."
    severity = "MEDIUM"

  events:
    $fail.metadata.event_type = "USER_LOGIN"
    $fail.security_result.action = "FAIL"
    $ip = $fail.principal.ip
    $user = $fail.target.user.userid
    $ip != ""
    $user != ""

  match:
    $ip over 10m

  outcome:
    $failure_count = count_distinct($fail.metadata.id)
    $account_count = count_distinct($user)
    $sample_accounts = array_distinct($user)

  condition:
    #fail >= 15 and #user >= 5
}
```

| Input from one IP in one qualifying window | R02 | R03 |
|---|---|---|
| 15 failures against one user | Yes | No |
| 3 failures each against 5 users | No | Yes |
| 14 failures against 5 users split 3, 3, 3, 3, 2 | No | No |
| 15 failures against 5 users split 7, 2, 2, 2, 2 | Yes, for the first user | Yes |

**Why remove `$user` from `match`?** Within a user/IP group the user is already fixed. You cannot measure the number of different users from that IP by counting inside each pair. A match key also cannot be used as a count condition in that group.

The second pattern can be consistent with password spraying [trying the same or a small set of passwords across accounts]. Failure counts cannot reveal which password was used. Check shared gateways, old credentials stored by apps and the login service involved before raising the priority.

**Change one thing at a time.** For your ADFS data, check whether the original event code appears as `metadata.product_event_type = "1203"`, whether the event is `USER_LOGIN` and how the product marks a failure. If confirmed, narrow R02 to that source and change `#e >= 5` to `#e >= 10` for ten failures per pair. Changing only the displayed count will not change the rule.

**Read further**  
[Single and multiple event rules in YARA-L](https://docs.cloud.google.com/chronicle/docs/yara-l/yara-l-2-0-examples) · [Condition section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) · [Match section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax) · [Apply YARA-L 2.0 windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic) · [Outcome section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/outcome-syntax) · [UDM usage guide](https://docs.cloud.google.com/chronicle/docs/unified-data-model/udm-usage) · [Google community • grouping and outcomes](https://security.googlecloudcommunity.com/tuesday-s-tip-of-the-week-93/tuesday-s-tip-of-the-week-match-windows-and-outcomes-controlling-when-and-what-your-rules-report-8049)

<a id="c15"></a>

## 15 · Join records on the right value

**Type:** Procedure

A **join** [linking records through matching values] describes which records can belong together. The `match` section then chooses the groups and time limit. Listing several event types alone does not link them.

> **Reference:** [Events syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/events-syntax) · [Search joins](https://docs.cloud.google.com/chronicle/docs/investigation/search-joins) · [Outer joins](https://docs.cloud.google.com/chronicle/docs/investigation/outer-joins)

### Four ways to express a link

| Form | Example inside `events` | When to choose it | Reference |
|---|---|---|---|
| Direct equality | `$a.target.user.userid = $b.principal.user.userid` | Same identity changes role | [Events syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/events-syntax) |
| Shared placeholder | `$a.target.user.userid = $user` and `$b.target.user.userid = $user` | Reuse the value in grouping | [Match syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax) |
| Chain through a middle event | A shares a user with B, B shares a host with C | No single field occurs on every step | [Events syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/events-syntax) |
| Extract then compare | `re.capture($a.target.resource.name, "^([^/]+)/") = $b.target.resource.name` | One side embeds the value in a longer string | [re.capture](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-capture) |

Every event role must connect through equality, directly or through the others. A timestamp inequality, arithmetic, two identical constant filters or a shared duration cannot do that job. A function or many `or` choices as the only link can be expensive. Start with a strong native key when available.

### S04 · Keep logins even when no network event is found

```search
$login.metadata.event_type = "USER_LOGIN"
$login.principal.hostname != ""
$net.metadata.event_type = "NETWORK_CONNECTION"
left join $login.principal.hostname = $net.principal.hostname
$host = $login.principal.hostname

match:
  $host over 5m

outcome:
  $logins = count_distinct($login.metadata.id)
  $destinations = array_distinct($net.target.ip)
```

A login from `lab-01` with a matching network record and a login from `lab-02` with no network record should both be represented. Inspect how empty values appear on `lab-02`. This is a host-level association. The network action may belong to another process or user on the machine. It may even precede the login.

### Inner, outer and anti-join decisions

| Goal | Search or Dashboard | Rules, after an equality link in `events` |
|---|---|---|
| Require A and B | Equality join with both records required | `$a and $b` |
| Preserve A when B is missing | `left join` with A on the left | `$a and #b >= 0` |
| Preserve B when A is missing | `right join` with B on the right | `$b and #a >= 0` |
| Find A with no B, an anti-join [keep only unmatched rows] | Inspect unmatched rows with an outer join, checking default values | `$a and !$b` or `$a and #b = 0` |
| Keep unmatched records from both sides | Full outer join is unsupported in the cited guide | Investigate both directions separately |

The explicit `left join` and `right join` keywords are for Search and Dashboards. In Rules, the condition tells the engine which event is required. Bind the match key to a required event. In event-to-context outer joins, preserve the UDM event.

### R04 · A bridge event joins two different keys

```yaral
rule Learn_Account_Login_Host_Connection {
  meta:
    author = "Detection Lab"
    description = "A created account logs in, then its source host records a network connection."
    severity = "LOW"

  events:
    $created.metadata.event_type = "USER_CREATION"
    $created.target.user.userid = $user
    $login.metadata.event_type = "USER_LOGIN"
    $login.security_result.action = "ALLOW"
    $login.target.user.userid = $user
    $login.principal.hostname = $host
    $net.metadata.event_type = "NETWORK_CONNECTION"
    $net.principal.hostname = $host
    $user != ""
    $host != ""
    $created.metadata.event_timestamp.seconds < $login.metadata.event_timestamp.seconds
    $login.metadata.event_timestamp.seconds < $net.metadata.event_timestamp.seconds

  match:
    $user, $host over 30m after $created

  outcome:
    $destination_ips = array_distinct($net.target.ip)
    $connection_count = count_distinct($net.metadata.id)

  condition:
    $created and $login and $net
}
```

An account created at 11:00, a matching login from `lab-01` at 11:02 and a connection from `lab-01` at 11:04 fit. A connection only from `lab-02` fails. The creation role has no hostname requirement. The network role has no account requirement. The login provides both values. Treat this as a learning example until a session or process link makes the attribution [who caused the action] stronger.

**Know the editor.** Google’s Search join guide lists two UDM event inputs per ordinary Search query. For a three-event rule, test A+B and B+C separately in Search. Then test the full rule in Rules. Pair success alone does not establish that the same B works for both pairs.

**Read further**  
[Events section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/events-syntax) · [Apply joins in search and dashboards](https://docs.cloud.google.com/chronicle/docs/investigation/search-joins) · [Correlate data using outer joins](https://docs.cloud.google.com/chronicle/docs/investigation/outer-joins) · [Condition section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) · [Apply YARA-L 2.0 windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic) · [Chronicle community rule • suspicious login and Drive download](https://github.com/chronicle/detection-rules/blob/main/rules/community/workspace/google_workspace_suspicious_login_and_google_drive_file_download.yaral)

<a id="c16"></a>

## 16 · Require a strict event sequence

**Type:** Procedure

A rule written with A first, B second and C third can still match the wrong sequence. The order of text is for the reader. Event timestamps control the order of actions.

| Requirement | How to encode it |
|---|---|
| A and B in any order | Join the keys, use `over 10m`, require both |
| B later than A | Also compare `$a.metadata.event_timestamp.seconds < $b.metadata.event_timestamp.seconds` in `events` |
| Use every A as a starting point | `$key over 10m after $a` and require `$a` |
| Count the failures leading up to a success | Use the success as the pivot [event setting the window edge] with `before $ok` |
| B and C both after A, either order | Anchor to A and require all three. Explicitly compare each to A if ties must fail |
| Strict A → B → C | Require A < B and B < C, plus identity links and one overall window |
| Show results in order | Use `order:` in Search. This does not require actions to occur in that order |

### R05 · Five failures before the same success

```yaral
rule Learn_Five_Failures_Before_Success {
  meta:
    author = "Detection Lab"
    description = "Five failed logins precede an allowed login for the same account and IP."
    severity = "MEDIUM"

  events:
    $fail.metadata.event_type = "USER_LOGIN"
    $fail.security_result.action = "FAIL"
    $fail.target.user.userid = $user
    $fail.principal.ip = $ip
    $ok.metadata.event_type = "USER_LOGIN"
    $ok.security_result.action = "ALLOW"
    $ok.target.user.userid = $user
    $ok.principal.ip = $ip
    $user != ""
    $ip != ""
    $fail.metadata.event_timestamp.seconds < $ok.metadata.event_timestamp.seconds

  match:
    $user, $ip over 5m before $ok

  outcome:
    $failures = count_distinct($fail.metadata.id)
    $first_failure = min($fail.metadata.event_timestamp.seconds)
    $last_failure = max($fail.metadata.event_timestamp.seconds)
    $success_time = min($ok.metadata.event_timestamp.seconds)

  condition:
    #fail >= 5 and $ok
}
```

In chapter 07 the five failures precede S1 by 20–90 seconds. Moving S1 to 10:05:10 leaves three. Keeping S1 in place but changing its account also breaks the match. The rule still allows another earlier success in the same period. It does not require five **consecutive** failures.

### R06 · Create, log in, delete the same account

```yaral
rule Learn_Account_Create_Login_Delete {
  meta:
    author = "Detection Lab"
    description = "A user account is created, logs in and is deleted in that order within thirty minutes."
    severity = "MEDIUM"

  events:
    $create.metadata.event_type = "USER_CREATION"
    $create.target.user.userid = $user
    $login.metadata.event_type = "USER_LOGIN"
    $login.target.user.userid = $user
    $login.security_result.action = "ALLOW"
    $remove.metadata.event_type = "USER_DELETION"
    $remove.target.user.userid = $user
    $user != ""
    $create.metadata.event_timestamp.seconds < $login.metadata.event_timestamp.seconds
    $login.metadata.event_timestamp.seconds < $remove.metadata.event_timestamp.seconds

  match:
    $user over 30m after $create

  outcome:
    $creation_time = min($create.metadata.event_timestamp.seconds)
    $login_times = array_distinct($login.metadata.event_timestamp.seconds)
    $removal_times = array_distinct($remove.metadata.event_timestamp.seconds)
    $login_ips = array_distinct($login.principal.ip)

  condition:
    $create and $login and $remove
}
```

| A create | B login | C delete | Expected for one user |
|---|---|---|---|
| 10:00 | 10:05 | 10:20 | Qualifies |
| 10:00 | 10:20 | 10:05 | Fails B < C even though B and C follow A |
| 10:00 | 10:20 | 10:40 | Fails the overall 30-minute limit, even with two 20-minute gaps |
| 10:00 | 10:05 | 10:05 | Fails the strict seconds comparison |
| 10:00 | 10:05 | 10:30 exactly | Test the end boundary in your editor before stating whether it is included |



### Four details that change the result

1. **Resolution [smallest unit of time distinguished].** `.seconds` ignores fractions. If two actions were recorded at 10:00:00.100 and 10:00:00.800, a strict seconds check rejects them. With reliable fractions, compare seconds first and compare nanoseconds only when seconds tie. If the source stores only whole seconds, the order within one second is unknown.
2. **One overall time limit.** A 30-minute window after A gives the whole chain 30 minutes. For a second requirement such as B within 5 minutes of A, add a separate timing filter after the equality join. For example, `$b.metadata.event_timestamp.seconds - $a.metadata.event_timestamp.seconds <= 300` plus A < B. Test arithmetic and timestamp types in the editor.
3. **Same event in two roles.** Where roles can overlap, use different type or action tests and a strict time check when appropriate. To demand different records for concurrent roles, compare reliable event IDs after linking on the actual business key.
4. **One valid chain is enough.** An unrelated early C need not defeat a later valid C. Independently taking the earliest A, earliest B and earliest C can hide a valid sequence. Require order on the linked records before summarizing them.

### Optional filter for subsecond order

Use this inside `events` after the equality joins. Repeat for the second pair when needed. This expression is a draft for testing with populated nanoseconds.

```fragment
($a.metadata.event_timestamp.seconds < $b.metadata.event_timestamp.seconds or
 ($a.metadata.event_timestamp.seconds = $b.metadata.event_timestamp.seconds and
  $a.metadata.event_timestamp.nanos < $b.metadata.event_timestamp.nanos))
```

For a temporary account created during a build job, R06 may describe authorized work. Verify the account’s stable ID, identity system, administrator and expected lifetime before treating the activity as suspicious.

**Read further**  
[Single and multiple event rules in YARA-L](https://docs.cloud.google.com/chronicle/docs/yara-l/yara-l-2-0-examples) · [Apply YARA-L 2.0 windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic) · [Events section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/events-syntax) · [Condition section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) · [Expressions, operators, and other constructs](https://docs.cloud.google.com/chronicle/docs/yara-l/expressions) · [Construct composite detection rules](https://docs.cloud.google.com/chronicle/docs/yara-l/composite-detection-rules) · [Unified Data Model field list](https://docs.cloud.google.com/chronicle/docs/reference/udm-field-list) · [Chronicle community rule • suspicious login and Drive download](https://github.com/chronicle/detection-rules/blob/main/rules/community/workspace/google_workspace_suspicious_login_and_google_drive_file_download.yaral) · [Sigma • ordered correlation example](https://github.com/SigmaHQ/sigma-specification/blob/main/specification/sigma-correlation-rules-specification.md)

<a id="c17"></a>

## 17 · Detect an expected event that never appears

**Type:** Procedure

A **bounded condition** [a requirement that at least one event must exist] gives a rule something to start from. An **unbounded condition** [a test that permits zero matches] lets it ask what was missing.

| Condition | Meaning |
|---|---|
| `$start and $end` | At least one of each |
| `$start and !$end` | A start and no matching end |
| `$start and #end >= 0` | Keep a start whether or not an end exists |
| `$start and #end < 3` | Zero, one or two ends |
| `!$start and !$end` | No starting event for an ordinary event-driven rule |

### R07 · A login without a matching logout

This teaching rule assumes both event types contain the same target account and machine. A stable shared session ID would be stronger. The rule deliberately asks a narrower question than whether a session is still open.

```yaral
rule Learn_Login_Without_Logout_Observation {
  meta:
    author = "Detection Lab"
    description = "No logout observed for a user and target machine in thirty minutes after an allowed login."
    severity = "LOW"

  events:
    $start.metadata.event_type = "USER_LOGIN"
    $start.security_result.action = "ALLOW"
    $start.target.user.userid = $user
    $start.target.hostname = $host
    $end.metadata.event_type = "USER_LOGOUT"
    $end.target.user.userid = $user
    $end.target.hostname = $host
    $user != ""
    $host != ""

  match:
    $user, $host over 30m after $start

  outcome:
    $login_time = min($start.metadata.event_timestamp.seconds)

  condition:
    $start and !$end
}
```

- Login at 09:00, same user and machine logout at 09:10 → no match.
- Login at 09:00, logout on a different machine → missing matching logout.
- No login → no starting event. An ordinary window cannot create an identity from nothing.
- A missing log, a long session or a logout from a different session on the same machine can change the answer.

**Timing matters.** The condition guide specifies an extra hour for non-existence queries to allow late records. Do not promise an alert exactly 30 minutes after login. Keep the starting event required. A filter that excludes logout events from the first role does not prove a separate logout is absent.

**When an entire source falls silent.** Start with an inventory of expected sources and normal reporting intervals. Check a supported fixed-window zero-count feature or a separate log-health measure. Test whether a completely silent source still produces a group and whether a missing collector can be distinguished from a quiet system. A historical maximum event timestamp is useful only for sources represented in the selected range.

**Read further**  
[Condition section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) · [Apply YARA-L 2.0 windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic) · [Correlate data using outer joins](https://docs.cloud.google.com/chronicle/docs/investigation/outer-joins) · [Understand rule run scheduling](https://docs.cloud.google.com/chronicle/docs/detection/rule-execution-frequency) · [YARA-L 2.0 known issues](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-issues)

<a id="c18"></a>

## 18 · Lists, tables and entity context

**Type:** Concept · Procedure

Use a **reference list** [a maintained set of values] for membership. Use a **data table** [named columns and rows] when values must belong together or you need another column. **Entity context** [known information about a user, machine or other item] helps you add facts that might not be in the event.

### Membership checks

These are separate examples. Create or identify the referenced resources before using them.

```fragment
$e.target.hostname in %watched_hosts nocase
$e.target.hostname in regex %watched_patterns
$e.principal.ip in cidr %managed_ranges
not $e.principal.hostname in %lab_hosts
$e.target.user.userid in %account_inventory.userid
```

Use `nocase` with supported string or regex lists. Check the behavior on mixed IP lists before using a negative match. The reference guide lists up to 10 `in` tests per rule, including up to 5 regex and 5 CIDR tests. Keep data table tests separate from ordinary field tests when combining alternatives.

### R09 · Exclude only an approved account and host pair

Assume a data table with ID `approved_logins` and string columns `userid` and `hostname`. The table must already exist.

| userid | hostname |
|---|---|
| maya | app-01 |
| ravi | app-02 |

```yaral
rule Learn_Unlisted_Login_Pair {
  meta:
    author = "Detection Lab"
    description = "An allowed login has no matching user and host row in the approved_logins table."
    severity = "LOW"

  events:
    $e.metadata.event_type = "USER_LOGIN"
    $e.security_result.action = "ALLOW"
    $user = $e.target.user.userid
    $host = $e.target.hostname
    $user != ""
    $host != ""
    $user = %approved_logins.userid
    $host = %approved_logins.hostname

  match:
    $user, $host over 5m

  outcome:
    $login_count = count_distinct($e.metadata.id)

  condition:
    $e and #approved_logins = 0
}
```

A login by Maya to `app-01` is excluded when the stored user is `maya`. A login by `maya` to `app-02` remains. Two independent membership tests could wrongly drop it because both values appear somewhere in the table. Check table freshness, casing, access, owner and exception expiry before using this for action.

### Optional information from an inventory

Suppose `%assets` contains `hostname` and `owner`. Bind `$host = %assets.hostname` alongside `$host = $e.target.hostname` in `events`. Return `$owners = array_distinct(strings.coalesce(%assets.owner, "unknown"))` in a grouped outcome. Use `$e and #assets >= 0` to keep hosts missing from the inventory. Use `$e and #assets > 0` to require an inventory record.

### R10 · Add information from an asset record

```yaral
rule Learn_Connection_With_Asset_Context {
  meta:
    author = "Detection Lab"
    description = "A source host with a recorded high-severity vulnerability makes a network connection."
    severity = "LOW"

  events:
    $e.metadata.event_type = "NETWORK_CONNECTION"
    $e.principal.hostname = $host
    $host != ""
    $asset.graph.entity.hostname = $host
    $asset.graph.entity.asset.vulnerabilities.severity = "HIGH"

  match:
    $host over 15m

  outcome:
    $destinations = array_distinct($e.target.ip)

  condition:
    $e and $asset
}
```

This requires asset information in your environment. A matching asset gives context about exposure. It does not establish exploitation [use of a weakness to gain access]. Confirm the asset identifier, when the finding was valid and whether the host has since been fixed. A reused hostname can point to a different machine.

**Read further**  
[Use reference lists and data tables in YARA-L 2.0](https://docs.cloud.google.com/chronicle/docs/yara-l/reference-list-syntax) · [Search data tables](https://docs.cloud.google.com/chronicle/docs/investigation/data-tables) · [Correlate data using outer joins](https://docs.cloud.google.com/chronicle/docs/investigation/outer-joins) · [Single and multiple event rules in YARA-L](https://docs.cloud.google.com/chronicle/docs/yara-l/yara-l-2-0-examples) · [Repeated fields](https://docs.cloud.google.com/chronicle/docs/yara-l/repeated-fields)

<a id="c19"></a>

## 19 · Cloud Storage case study

**Type:** Case Study

**Goal.** First detect creation and deletion of the same object name. Then detect creation of a bucket, a write into that bucket and a later policy change granting broad read access. These are two different units of analysis [the item each result describes].

### Check the original logs and UDM side by side

GCS [Google Cloud Storage] stores objects [files or other saved data] inside buckets [named containers]. A storage bucket is a resource. A time bucket is an interval used for counting. IAM [Identity and Access Management] controls the roles assigned to users, groups and other identities.

Cloud Storage object creation and deletion are Data Access `DATA_WRITE` operations. Data Access logging is disabled by default for Cloud Storage. Check its configuration and whether the route to SecOps includes the data access log. A feed limited to Admin Activity can show a bucket change while hiding the object write.

| Step | Original value to look for | Candidate UDM field | What to verify |
|---|---|---|---|
| Source | `protoPayload.serviceName` equals `storage.googleapis.com` | `metadata.log_type` equals `GCP_CLOUDAUDIT` | Same project and time range for every step |
| Operation | `protoPayload.methodName` | `metadata.product_event_type` | Exact spelling with versions and prefixes |
| Resource | `protoPayload.resourceName`, `resource.labels.bucket_name` | `target.resource.name`, sometimes `target.resource_ancestors.name` | Full path, bare bucket name or object-only name |
| Actor | `protoPayload.authenticationInfo.principalEmail` | `principal.user.email_addresses` | Can be an automated identity or absent |
| Result | `protoPayload.status`, authorization and response | `security_result.action` | Inspect a genuine success and a failure. Some parser paths default to `ALLOW` |
| Change | `protoPayload.serviceData.policyDelta.bindingDeltas[]` | `target.resource.attribute.labels` | Confirm the action, role and member belong to one change |

### S05 · Find the methods before committing to a rule

```search
metadata.log_type = "GCP_CLOUDAUDIT"
metadata.product_event_type = /^storage\./ nocase

match:
  metadata.product_event_type, metadata.event_type

outcome:
  $records = count_distinct(metadata.id)
  $examples = array_distinct(target.resource.name)
  $actors = array_distinct(principal.user.email_addresses)

order:
  $records desc
```

If there are no rows, remove the pattern and inspect the methods from the same time range. Look for `storage.buckets.create` or the observed alternative, `storage.objects.create`, `storage.objects.delete` and `storage.buckets.setIamPolicy`. The parser also lists forms such as `storage.buckets.insert` and `storage.setIamPermissions`. Expect differences in UDM event types. For instance, the parser table maps `storage.buckets.setIamPolicy` to `RESOURCE_PERMISSIONS_CHANGE`. Adding a project IAM filter such as `USER_RESOURCE_UPDATE_PERMISSIONS` can drop this event.

### R11 · Same object name created and deleted within five minutes

```yaral
rule Learn_GCS_Create_Then_Delete_Object_Name {
  meta:
    author = "Detection Lab"
    description = "Allowed create and delete events share one full Cloud Storage object path within five minutes."
    severity = "LOW"

  events:
    $put.metadata.log_type = "GCP_CLOUDAUDIT"
    $put.metadata.product_event_type = "storage.objects.create"
    $put.security_result.action = "ALLOW"
    $put.target.resource.name = $path
    re.regex($put.target.resource.name, `^projects/[^/]+/buckets/[^/]+/objects/.+`)

    $del.metadata.log_type = "GCP_CLOUDAUDIT"
    $del.metadata.product_event_type = "storage.objects.delete"
    $del.security_result.action = "ALLOW"
    $del.target.resource.name = $path
    $put.metadata.event_timestamp.seconds < $del.metadata.event_timestamp.seconds

  match:
    $path over 5m after $put

  outcome:
    $writers = array_distinct($put.principal.user.email_addresses)
    $deleters = array_distinct($del.principal.user.email_addresses)
    $created_at = min($put.metadata.event_timestamp.seconds)
    $deleted_at = min($del.metadata.event_timestamp.seconds)

  condition:
    $put and $del
}
```

A create at 10:00 and a delete at 10:03 for `projects/_/buckets/lab-a/objects/reports/q1.csv` fit. A delete of `reports/q2.csv` fails. The same name can be reused for a new object version. If the exact version matters, require an observed generation ID on both events. Different actors are allowed. A temporary build artifact is a routine explanation.

### R12 · Bucket created → object written → viewer access granted

The draft assumes the following UDM names and one policy change per event. The period starts at bucket creation.

| Role | Time | Example `target.resource.name` | Key after extraction |
|---|---|---|---|
| A · `$bucket_create` | 10:01 | `projects/_/buckets/lab-a` | `projects/_/buckets/lab-a` |
| B · `$write` | 10:06 | `projects/_/buckets/lab-a/objects/private/q1.csv` | `projects/_/buckets/lab-a` |
| C · `$grant` | 10:17 | `projects/_/buckets/lab-a` | `projects/_/buckets/lab-a` |

```yaral
rule Learn_GCS_New_Bucket_Write_Then_Viewer_Grant {
  meta:
    author = "Detection Lab"
    description = "A new bucket receives an object and then a broad Storage Object Viewer grant within thirty minutes."
    severity = "HIGH"

  events:
    $bucket_create.metadata.log_type = "GCP_CLOUDAUDIT"
    $bucket_create.metadata.product_event_type = "storage.buckets.create"
    $bucket_create.security_result.action = "ALLOW"
    $bucket_create.target.resource.name = $bucket_path
    $bucket_path != ""

    $write.metadata.log_type = "GCP_CLOUDAUDIT"
    $write.metadata.product_event_type = "storage.objects.create"
    $write.security_result.action = "ALLOW"
    re.capture($write.target.resource.name, `^(projects/[^/]+/buckets/[^/]+)/objects/.+`) = $bucket_path

    $grant.metadata.log_type = "GCP_CLOUDAUDIT"
    $grant.metadata.product_event_type = "storage.buckets.setIamPolicy"
    $grant.security_result.action = "ALLOW"
    $grant.target.resource.name = $bucket_path
    $grant.target.resource.attribute.labels["ser_binding_deltas_action"] = "ADD"
    $grant.target.resource.attribute.labels["ser_binding_deltas_role"] = "roles/storage.objectViewer"
    $grant.target.resource.attribute.labels["ser_binding_deltas_member"] = /^(allUsers|allAuthenticatedUsers)$/

    $bucket_create.metadata.event_timestamp.seconds < $write.metadata.event_timestamp.seconds
    $write.metadata.event_timestamp.seconds < $grant.metadata.event_timestamp.seconds

  match:
    $bucket_path over 30m after $bucket_create

  outcome:
    $created_at = min($bucket_create.metadata.event_timestamp.seconds)
    $first_write_at = min($write.metadata.event_timestamp.seconds)
    $first_grant_at = min($grant.metadata.event_timestamp.seconds)
    $object_count = count_distinct($write.target.resource.name)
    $object_sample = array_distinct($write.target.resource.name)
    $writers = array_distinct($write.principal.user.email_addresses)
    $grantors = array_distinct($grant.principal.user.email_addresses)
    $members = array_distinct($grant.target.resource.attribute.labels["ser_binding_deltas_member"])

  condition:
    $bucket_create and $write and $grant
}
```

**Why it works on the sample.** One capture group keeps the bucket path and drops the object suffix. Direct equality connects creation and grant. The time window starts at A. The two inequalities enforce A < B < C. A different grantor is allowed. If B and C swap times, the window still contains them, but the second inequality now fails.

**What a match establishes.** The mapped events report the sequence and an added viewer binding [a role assigned to a member]. `allUsers` can include anonymous access. `allAuthenticatedUsers` is broad authenticated access. Check policy conditions, effective public access prevention, the complete change and whether the object still existed. This rule does not establish that anyone read the object, or that data left the organization.

### How to return the bucket you joined on

R12 already binds `$bucket_path` in `events`. That key connects three different event roles. To send it to a case as evidence, add one of the following lines to the existing `outcome`. The first produces a list and the second produces text. Since every valid group shares the bucket key, either can represent the same bucket. Confirm which type the receiving workflow expects.

```fragment
$reported_buckets = array_distinct($bucket_path)
$reported_bucket = window.first($bucket_create.metadata.event_timestamp.seconds, $bucket_create.target.resource.name)
```

For the worked example these produce `["projects/_/buckets/lab-a"]` and `"projects/_/buckets/lab-a"`. If you want the written objects too, keep the existing object output. Adding an object name to the group can split a single bucket into many groups. S15 extracts the short bucket name and object for display, while S06 keeps the complete bucket path for comparison. Pick the same representation on both sides.

### S06 · Check the extracted bucket value alone

```search
metadata.log_type = "GCP_CLOUDAUDIT"
metadata.product_event_type = "storage.objects.create"
$bucket_path = re.capture(target.resource.name, `^(projects/[^/]+/buckets/[^/]+)/objects/.+`)
$bucket_path != ""

match:
  $bucket_path

outcome:
  $objects = array_distinct(target.resource.name)
  $writes = count_distinct(metadata.id)
```

Compare this result to the values for A and C. If A and C use `lab-a`, change the extraction to `^projects/[^/]+/buckets/([^/]+)/objects/.+`. If the object event already has the bucket as an ancestor, inspect each ancestor’s type and name. Prefer a verified native bucket field. Never bind an arbitrary project ancestor as the bucket.

### S07 · Test B and C together in Search

```search
$write.metadata.log_type = "GCP_CLOUDAUDIT"
$write.metadata.product_event_type = "storage.objects.create"
$grant.metadata.log_type = "GCP_CLOUDAUDIT"
$grant.metadata.product_event_type = "storage.buckets.setIamPolicy"
$grant.target.resource.name = $bucket_path
$bucket_path != ""
re.capture($write.target.resource.name, `^(projects/[^/]+/buckets/[^/]+)/objects/.+`) = $bucket_path
$write.metadata.event_timestamp.seconds < $grant.metadata.event_timestamp.seconds

match:
  $bucket_path over 30m

outcome:
  $writes = count_distinct($write.metadata.id)
  $changes = count_distinct($grant.metadata.id)
```

This deliberately checks linkage and order only. Add the action, role and member checks one at a time. Test A+B the same way with the first method, the bucket key and reversed time comparison as appropriate. Finish in Rules with all three roles and the pivot.

**Which rule actually fits the requirement?** If the bucket may be years old, drop A, its time comparison and its outcomes. Keep B < C, use `$bucket_path over 30m after $write`, and require `$write and $grant`. Keep C’s direct key binding. This asks a different, often more useful question about an existing bucket.

**Analyst check.** Review the full change and owner approval first. Then verify effective access, public access prevention, object versions and available read logs. A planned public website release can look identical. Never make a production bucket public just to test this rule.

**Read further**  
[Collect Google Cloud Audit Logs](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/gcp-cloudaudit) · [Cloud Audit Logs with Cloud Storage](https://docs.cloud.google.com/storage/docs/audit-logging) · [Sample queries](https://docs.cloud.google.com/logging/docs/view/query-library) · [IAM roles for Cloud Storage](https://docs.cloud.google.com/storage/docs/access-control/iam-roles) · [Public access prevention](https://docs.cloud.google.com/storage/docs/public-access-prevention) · [Expressions, operators, and other constructs](https://docs.cloud.google.com/chronicle/docs/yara-l/expressions) · [Events section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/events-syntax) · [Apply YARA-L 2.0 windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic) · [Single and multiple event rules in YARA-L](https://docs.cloud.google.com/chronicle/docs/yara-l/yara-l-2-0-examples) · [re.capture](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-capture) · [Outcome section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/outcome-syntax) · [Functions](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)

<a id="c20"></a>

## 20 · Searches, charts and multiple stages

**Type:** Procedure

Start with the question behind a chart. “Top ten IPs today” needs one row per IP. “How many failures per IP in each five-minute period?” needs one row per IP **and** time period. A limit of 10 on the second result would keep 10 rows across the output and could cut off most of the chart.

### S08 · Top ten source IPs by failed logins

```search
metadata.event_type = "USER_LOGIN"
security_result.action = "FAIL"
$ip = principal.ip
$ip != ""
target.user.userid != ""

match:
  $ip

outcome:
  $failures = count_distinct(metadata.id)
  $users = count_distinct(target.user.userid)

order:
  $failures desc

limit:
  10
```

For the least frequent IPs, change `desc` to `asc`. For a chart over time, replace the grouping with `$ip by 5m`, remove the row limit and order by the bucket start. Filter to a few chosen IPs before creating a line for each.

### S09 · Find repeated busy blocks

A **stage** [a named intermediate query] lets you summarize once and then calculate over those results. For each source IP, count fixed five-minute blocks with at least five failures. Show IPs with three or more such blocks.

```search
stage busy {
  metadata.event_type = "USER_LOGIN"
  security_result.action = "FAIL"
  $ip = principal.ip
  $ip != ""

  match:
    $ip by 5m

  outcome:
    $attempts = count_distinct(metadata.id)

  condition:
    $attempts >= 5
}

$ip = $busy.ip

match:
  $ip

outcome:
  $busy_blocks = count_distinct($busy.window_start)
  $peak = max($busy.attempts)

condition:
  $busy_blocks >= 3

order:
  $busy_blocks desc
```

Input blocks with counts `6, 2, 5, 9` yield three busy blocks and a peak of nine. Those blocks need not be consecutive. Replacing `by` with overlapping windows changes the question. One burst can then count several times.

Google documents up to four named stages and one final stage in Search and Dashboards. Each stage can read earlier stages. A cross join [adding one shared result to every row] requires a one-row stage with `limit: 1`. A hop or sliding stage cannot depend on another hop or sliding stage. Keep `stage` out of detection rules. For ongoing detection, consider a rule over raw events, a supported historical metric, or a rule over earlier detections.

### S10 · Measure ingestion delay, in seconds

```search
metadata.log_type = "GCP_CLOUDAUDIT"
metadata.event_timestamp.seconds > 0
metadata.ingested_timestamp.seconds > 0
$source_type = metadata.log_type

match:
  $source_type by 1h

outcome:
  $records = count_distinct(metadata.id)
  $min_s = min(metadata.ingested_timestamp.seconds - metadata.event_timestamp.seconds)
  $max_s = max(metadata.ingested_timestamp.seconds - metadata.event_timestamp.seconds)
  $avg_s = avg(metadata.ingested_timestamp.seconds - metadata.event_timestamp.seconds)
```

This subtracts whole-second fields. Actual times of 10:00:00.900 and 10:00:01.100 give 1 in this query and 0.2 seconds with fractions. Where both `.nanos` fields are exposed, the precise expression is `ingested_seconds - event_seconds + (ingested_nanos - event_nanos) / 1000000000.0`. Use the actual field paths inside the calculation. Check the editor before relying on nanoseconds. Keep negative samples while diagnosing clocks, parsing and time zones.

For p95 [the value at or below which roughly 95% of measurements fall], the preview reference lists `window.percentile(values, 95)`. Test it separately on a known small set. The main function page and account capabilities can differ. Avoid assuming a SQL function such as `APPROX_QUANTILES` belongs in a YARA-L query.

### S11 · Group by a local calendar day

```search
metadata.event_type = "USER_LOGIN"
$local_date = timestamp.get_date(metadata.event_timestamp.seconds, "Asia/Kolkata")

match:
  $local_date

outcome:
  $logins = count_distinct(metadata.id)

order:
  $local_date asc
```

An event at 20:00 UTC falls on the next calendar day in India. Grouping by `timestamp.get_hour` alone combines the same hour across dates. When you need a date and hour label together, use `timestamp.get_timestamp(metadata.event_timestamp.seconds, "%F %H:00", "Asia/Kolkata")`. Choose the time range to include complete local days.

### S12 · Return one representative row per account

```search
metadata.event_type = "USER_LOGIN"
security_result.action = "FAIL"
$user = target.user.userid
$user != ""

dedup:
  $user
```

Use `dedup` [remove repeated results by key] to simplify inspection. If you need the earliest or latest event, measure time explicitly. `select` and `unselect` control displayed columns. `order` sorts the output. `limit` caps how many rows are returned. None of these establishes event order in a detection rule.

**Dashboard workflow.** Run the query over an interval with known examples. Check the table first. Choose a time chart, bar chart or table suited to the result. Save it to a dashboard. Change the time picker and verify both the first and last included records. A fixed date filter inside the query can still restrict the dashboard.

**Read further**  
[Analyze search data with statistics](https://docs.cloud.google.com/chronicle/docs/investigation/statistics-aggregations-in-udm-search) · [Create multi-stage queries](https://docs.cloud.google.com/chronicle/docs/investigation/multi-stage-yaral) · [Control columns with select and unselect keywords](https://docs.cloud.google.com/chronicle/docs/investigation/select-unselect) · [Transition from SPL to YARA-L 2.0](https://docs.cloud.google.com/chronicle/docs/yara-l/transition_spl_yaral) · [Apply YARA-L 2.0 windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic) · [Unified Data Model field list](https://docs.cloud.google.com/chronicle/docs/reference/udm-field-list) · [Functions](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) · [window.percentile • preview](https://docs.cloud.google.com/chronicle/docs/preview/detection-engine/yara-l-2-0-functions/window-percentile) · [YARA-L 2.0 known issues](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-issues)

<a id="c21"></a>

## 21 · Use history or earlier detections

**Type:** Procedure

### Pick the right input

| Requirement | Tool | Why |
|---|---|---|
| Did A, B and C occur in this order? | Multi-event rule | Compares the original event times |
| How many five-minute periods passed a threshold? | Multi-stage Search | Calculates over rows returned by an earlier stage |
| What was normal for this account last month? | Supported `metrics.*` function | Reads previously calculated activity |
| Did two existing detections involve the same account? | Composite rule [a rule that reads other detections] | Reuses the output and scope of the earlier rules |

### R13 · Compare a short burst with prior activity

**Check the definition of failure first.** This teaching comparison uses explicit `FAIL` on the current side. The historical function counts `USER_LOGIN` records with no `ALLOW` action. A policy block or an event carrying mixed actions can make those populations different. Use this comparison only after checking the two definitions on your source. If you need exact action matching, use the custom two-stage pattern in S22. It compares a ten-minute count with the **highest daily count** in a supported 30-day history. This is a high bar. It is unsuitable if you actually need a typical ten-minute rate.

```yaral
rule Learn_Login_Burst_Above_Historical_Daily_Peak {
  meta:
    author = "Detection Lab"
    description = "Ten-minute explicit FAIL count exceeds the historical daily peak of no-ALLOW logins for the account."
    severity = "MEDIUM"

  events:
    $e.metadata.event_type = "USER_LOGIN"
    $e.security_result.action = "FAIL"
    $user = $e.target.user.userid
    $user != ""

  match:
    $user over 10m

  outcome:
    $recent = count_distinct($e.metadata.id)
    $daily_peak = max(metrics.auth_attempts_fail(
      period:1d, window:30d,
      metric:event_count_sum, agg:max,
      target.user.userid:$user
    ))
    $excess = $recent - $daily_peak

  condition:
    #e >= 10 and $daily_peak > 0 and $excess > 0
}
```

A historical peak of 8 and 12 recent failures give an excess of 4. A peak of 15 and the same recent events do not qualify. A missing metric may return zero, so the example excludes zero-history users. Check `num_metric_periods` for coverage. Verify which event sources the historical metric includes, whether the current period is included, its refresh time and whether that matches the current count.

**Baseline** [the activity you use for comparison]. To compare like with like, calculate counts for equal time blocks, keep workdays and weekends separate if needed, and exclude the period being tested from the comparison when possible. A large value in a small group can raise its own average. Use `window.avg` for records in the current match and historical metrics only when the metric actually exists.

### R14 · Join two prior detections by a typed outcome

This is a template with two dependencies. The two named rules must exist and each must export a single string outcome called `account`. The names below are examples. Replace them with your own rule names or, preferably, stable rule IDs using `rule_id`. An array of user names is not a single string.

```yaral
rule Learn_Two_Related_Account_Detections {
  meta:
    author = "Detection Lab"
    description = "An account warning detection precedes a data access warning detection for the same account."
    severity = "MEDIUM"

  events:
    $a.detection.detection.rule_name = "Lab_Account_Warning"
    $a.detection.detection.variables["account"].string_val = $user
    $b.detection.detection.rule_name = "Lab_Data_Access_Warning"
    $b.detection.detection.variables["account"].string_val = $user
    $user != ""
    $a.detection.detection_time.seconds < $b.detection.detection_time.seconds

  match:
    $user over 1h

  outcome:
    $first_warning = min($a.detection.detection_time.seconds)
    $next_warning = min($b.detection.detection_time.seconds)

  condition:
    $a and $b
}
```

Warnings for `maya` at 10:10 and 10:16 can qualify. Warnings for different accounts fail. This compares **detection times**. If the underlying actions occurred in the reverse order because of log delays, the rule can still match. To prove action order, use a raw-event rule or verified original timestamps. Detection intervals can overlap several windows.

### Design exercise · Role assignment → key creation → BigQuery

For the cloud sequence you have been working on, the person who grants a role, the identity receiving it and the service account whose key was created can all differ. Treat these as distinct roles.

| Step | Evidence to look for | Link to the next step | What is still unknown |
|---|---|---|---|
| A · Policy change | One `ADD` for `roles/iam.serviceAccountTokenCreator`, the receiving member and the actual project scope | Compare the receiving identity with B’s actor after checking prefixes | The grant alone does not authorize service account key creation |
| B · Key creation | A successful `CreateServiceAccountKey` operation, caller and target account | Compare the target service account with C’s actor | The key may never have been used. Key upload is a separate operation |
| C · Query result request | A result-retrieval method such as the locally observed `jobservice.getqueryresults`, caller, job and status | Use job ID to find related read and completion records | The request alone cannot prove the result size, use of the new key or data leaving the organization |

Use project and identity scope to avoid linking unrelated accounts. Check delegated identities and any recorded key identifier. Use A < B < C on observed event time if that is the actual question. Confirm data access and export evidence independently. An authorized deployment can involve all three steps. This is a design exercise until the exact raw fields and UDM records are available.

**Read further**  
[Use metrics functions for Risk Analytics rules](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) · [Construct composite detection rules](https://docs.cloud.google.com/chronicle/docs/yara-l/composite-detection-rules) · [Expressions, operators, and other constructs](https://docs.cloud.google.com/chronicle/docs/yara-l/expressions) · [Single and multiple event rules in YARA-L](https://docs.cloud.google.com/chronicle/docs/yara-l/yara-l-2-0-examples) · [Create multi-stage queries](https://docs.cloud.google.com/chronicle/docs/investigation/multi-stage-yaral) · [Roles for service account authentication](https://docs.cloud.google.com/iam/docs/service-account-permissions) · [Method: projects.serviceAccounts.keys.create](https://docs.cloud.google.com/iam/docs/reference/rest/v1/projects.serviceAccounts.keys/create) · [BigQuery audit logs overview](https://docs.cloud.google.com/bigquery/docs/reference/auditlogs) · [Method: jobs.getQueryResults](https://docs.cloud.google.com/bigquery/docs/reference/rest/v2/jobs/getQueryResults) · [Collect Google Cloud Audit Logs](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/gcp-cloudaudit)

<a id="c22"></a>

## 22 · Debug, test and release

**Type:** Procedure

### When the individual events match but the rule is empty

1. **List real records.** Record event ID, source, event time, arrival time, account, resource, action and all candidate keys. Keep the case-sensitive originals.
2. **Compare literal values.** Put the keys from A, B and C next to one another. `projects/_/buckets/lab-a`, `lab-a` and `gs://lab-a` are distinct strings.
3. **Reduce the joins.** Run A+B and B+C over the same time range with equality only. Inspect B’s ID. Two pairs using two different B records may never form a complete chain. For example, A at 10:10 links to B2 at 10:20, while B1 at 10:02 links to C at 10:05. Both pair tests pass independently. No B is both later than A and earlier than C.
4. **Check grouping.** Use the minimum stable key. An IP, grantor or filename added for display can split valid matches. Put investigation details in `outcome`.
5. **Check time.** Test all three in a rule over a relevant period, then add A < B and B < C. Finally add the pivot. Verify whether the whole chain fits and whether ties were rejected. Keep testing changes out of live rules.
6. **Check conditions.** Add the threshold, list, role, result filter and required outcomes separately. Record the first point where the expected match disappears.
7. **Inspect delivery.** If the rule test matches, check enabled state, schedule, delays, duplicate reduction, alert settings, visibility and routing. Search rows and delivered alerts can legitimately differ.

### Diagnose a compiler error or wrong total

| Symptom | Likely reason | Smallest useful check | Reference |
|---|---|---|---|
| Variable has no binding | Only an inequality assigns it, or the group comes only from a missing event | Assign a field from a required event with `=` | [Events syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/events-syntax) |
| Events not joined | Only time or constants connect the roles | Draw one equality link for each new role | [Match syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax) |
| String expected, enum received | Text function on `resource_type` or `event_type` | Compare the defined enum directly, without `nocase` | [Expressions](https://docs.cloud.google.com/chronicle/docs/yara-l/expressions) |
| Empty key unexpectedly matches | Two missing values or a failed extraction compare equal | Test original values and filter computed keys explicitly | [Match syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax) |
| Count too high | Expanded lists or multiple event combinations | Compare the number of IDs to the row count | [Condition syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) |
| Outcome needs aggregation | The group contains many values | Use `min`, `max`, `count_distinct` or `array_distinct` as appropriate | [Outcome syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/outcome-syntax) |
| Already aggregated outcome | An existing outcome was wrapped in another aggregate | Refer to it directly or use a new Search stage | [Outcome syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/outcome-syntax) |
| Saved rule fails during a test | Signed and unsigned arithmetic, or unsupported data | Check field types and calculate one expression at a time | [Expressions](https://docs.cloud.google.com/chronicle/docs/yara-l/expressions) |
| Different case in Search | Case-insensitive statistical grouping can lowercase keys | Use case-sensitive Search and return original samples | [Statistics](https://docs.cloud.google.com/chronicle/docs/investigation/statistics-aggregations-in-udm-search) |
| Search works, rule fails | Search-only keyword or function | Remove output controls, use event variables and verify rule support | [Known issues](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-issues) |
| Rule works, Search fails | Rules-only pivot or three event inputs | Use pair searches, then Test on the full rule | [Rule vs Search](https://docs.cloud.google.com/chronicle/docs/investigation/udm-search-vs-rules-results) |
| Slow query | Too many keys, broad patterns or weak joins | Narrow source, method, time range and outputs before expanding | [Best practices](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-best-practices) |

### Optimize without changing the question

**Cardinality** [number of different values] matters. One hundred users with ten IPs each can produce up to a thousand observed user/IP pairs. Adding an event ID can turn every group into a single record and break a threshold. Restrict each role early by a verified log or event type. Prefer exact comparisons and direct keys. Limit broad patterns, repeated-field expansion and unnecessary arrays. Avoid sampling when missing one event would change the result.

Match keys normally exclude default values such as an empty string, zero or false. Check transformed values explicitly. `options: allow_zero_values = true` can retain defaults, but allowing two missing identities to join can create meaningless results. Use this option only for a tested reason.

### Control repeat detections

For R02, after its condition, you can add this optional block.

```fragment
options:
  suppression_window = 1h
```

A multi-event rule uses its match keys for suppression and the suppression period must be longer than the match period. For a single-event rule without grouping, supply a meaningful `$suppression_key` outcome, such as a verified account, to avoid suppressing every account together. Google also removes certain adjacent-window duplicates automatically. The Test feature does not apply `suppression_window`.

### A release checklist

| Step | Evidence to save | Reference |
|---|---|---|
| 1 · Define the behavior | One sentence saying what a match proves and one thing it cannot prove | [Best practices](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-best-practices) |
| 2 · Confirm visibility | Raw and UDM samples for each step, successful and failed examples, parser version if known | [UDM usage](https://docs.cloud.google.com/chronicle/docs/unified-data-model/udm-usage) |
| 3 · Validate syntax | Rules Editor result or Chronicle `VerifyRuleText` API result for that exact revision [saved version] | [VerifyRule API](https://docs.cloud.google.com/chronicle/docs/reference/parity/rule/verify-rule) |
| 4 · Run Test | Time range, expected positives and negatives, matches, event IDs and outcome values | [Run rule historical](https://docs.cloud.google.com/chronicle/docs/detection/run-rule-historical-data) |
| 5 · Check history | A retrohunt [a rule run over stored events] on an approved period, routine activity and missed examples | [Retrohunt](https://docs.cloud.google.com/chronicle/docs/detection/run-rule-historical-data) |
| 6 · Review cost and timing | Distinct keys, monitoring capacity, rule classification, late data and duplicate handling | [Rule quotas](https://docs.cloud.google.com/chronicle/docs/detection/rule-quotas) · [Detection delays](https://docs.cloud.google.com/chronicle/docs/detection/detection-delays) |
| 7 · Enable through the normal review process | Owner, review date, limited exceptions, how to reverse the change and alert delivery check | [Manage rules](https://docs.cloud.google.com/chronicle/docs/detection/manage-all-rules) |

Test results do not generate alerts. Check one delivery separately through your approved process. The current editor guide gives a 14-day test maximum for standard rules. A historical run is a separate action.

### How soon should I see it?

A windowed rule that needs only one event can still be a single-event rule. Requiring several events or qualifying on a grouped outcome changes the evaluation. The current scheduling guide describes a default ten-minute schedule for eligible custom multi-event rules with windows under an hour and hourly evaluation for windows from 1 to 48 hours. Rules using `by` have a separate schedule. Initial processing delays and later checks for late logs can change delivery time. Verify the displayed rule type and schedule in your environment.

**Read further**  
[Edit rules in the Rules Editor](https://docs.cloud.google.com/chronicle/docs/detection/manage-all-rules) · [VerifyRule (V2) parity mapping](https://docs.cloud.google.com/chronicle/docs/reference/parity/rule/verify-rule) · [Run a rule against historical data](https://docs.cloud.google.com/chronicle/docs/detection/run-rule-historical-data) · [Apply a rule to live data](https://docs.cloud.google.com/chronicle/docs/detection/run-rule-live-data) · [Understand rule run scheduling](https://docs.cloud.google.com/chronicle/docs/detection/rule-execution-frequency) · [Understand rule detection delays](https://docs.cloud.google.com/chronicle/docs/detection/detection-delays) · [Understand rule quotas](https://docs.cloud.google.com/chronicle/docs/detection/rule-quotas) · [UDM search compared with Rule results](https://docs.cloud.google.com/chronicle/docs/investigation/udm-search-vs-rules-results) · [Options section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/options-syntax) · [YARA-L 2.0 known issues](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-issues) · [Apply YARA-L 2.0 rule best practices](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-best-practices) · [Match section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax) · [Condition section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax)

<a id="c23"></a>

## 23 · YARA-L reference — common patterns

**Type:** Reference

Work through your detection question from left to right. Label each part as **filter**, **value**, **join**, **group**, **calculation** or **display**. Put each part into the corresponding YARA-L section. Then verify that the same input records still answer the same question.

> **Reference:** [Get started with YARA-L](https://docs.cloud.google.com/chronicle/docs/yara-l/getting-started) · [Events syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/events-syntax) · [Match syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax) · [Outcome syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/outcome-syntax) · [Condition syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax)

### Common YARA-L patterns

| Task | YARA-L pattern | Reference |
|---|---|---|
| Filter by event type and action | `metadata.event_type = "USER_LOGIN"` and `security_result.action = "FAIL"` | [Events syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/events-syntax) |
| Match text that is present | `field != ""` | [Expressions](https://docs.cloud.google.com/chronicle/docs/yara-l/expressions) |
| Match a specific value | `field = "value"` | [Expressions](https://docs.cloud.google.com/chronicle/docs/yara-l/expressions) |
| Match one of several literal values | Group equality tests with `or` | [Reference lists](https://docs.cloud.google.com/chronicle/docs/yara-l/reference-list-syntax) |
| Match one of several maintained values | `field in %list_id` | [Reference lists](https://docs.cloud.google.com/chronicle/docs/yara-l/reference-list-syntax) |
| Test a record versus a group | Comparison in `events`, or an outcome check in `condition` | [Condition syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) |
| Check an IP against a CIDR range | `net.ip_in_range_cidr` or `in cidr %ranges` | [net.ip_in_range_cidr](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| Assign a value from a field | `$name = expression` | [Expressions](https://docs.cloud.google.com/chronicle/docs/yara-l/expressions) |
| Transform text case | `strings.to_lower`, `strings.to_upper` | [strings.to_lower](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| Join text values | `strings.concat` and suitable `cast.*` conversions | [strings.concat](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) · [cast](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| Test or extract with regex | `re.regex`, `re.capture`, `re.capture_all` | [re.regex](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-regex) |
| Replace text | `re.replace` | [re.replace](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-replace) |
| Split text into an array | `strings.split` | [strings.split](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| Test a repeated field | Test with `any` | [Repeated fields](https://docs.cloud.google.com/chronicle/docs/yara-l/repeated-fields) |
| Count rows or distinct records | `count(metadata.id)` or `count_distinct(metadata.id)` | [count](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |
| Group and calculate | Several named results under `outcome` | [Outcome syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/outcome-syntax) |
| Join two event roles | Equate two field paths or bind the same placeholder | [Match syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax) |
| Link events on the same host or key | Separate event roles over the same source linked by keys | S13 |
| Show chosen columns | `select`, `unselect` and named outcomes | [Select/unselect](https://docs.cloud.google.com/chronicle/docs/investigation/select-unselect) |
| Order and limit rows | Order on the correct field and limit rows in Search | [Statistics](https://docs.cloud.google.com/chronicle/docs/investigation/statistics-aggregations-in-udm-search) |
| Format a timestamp | `timestamp.get_timestamp` with a format and time zone | [timestamp.get_timestamp](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) |

### S13 · A process tree across two launch events

For a local process launch, check whether the parent is already in `principal.process` and the launched child is in `target.process`. When the parent’s earlier launch is also needed, link the earlier target to the later principal. The following search assumes the source populates both product-specific IDs consistently.

```search
$parent.metadata.event_type = "PROCESS_LAUNCH"
$child.metadata.event_type = "PROCESS_LAUNCH"
$parent.principal.hostname = $host
$child.principal.hostname = $host
$parent.target.process.product_specific_process_id = $proc_id
$child.principal.process.product_specific_process_id = $proc_id
$host != ""
$proc_id != ""
$parent.metadata.event_timestamp.seconds < $child.metadata.event_timestamp.seconds

match:
  $host, $proc_id over 10m

outcome:
  $parent_paths = array_distinct($parent.target.process.file.full_path)
  $child_paths = array_distinct($child.target.process.file.full_path)
  $child_records = count_distinct($child.metadata.id)
```

If the first event starts process P1 and the next reports P1 as its parent on the same host, expect one linked pair. P1 on another host should fail. A numeric operating system PID [process ID] can be reused. Confirm the parser, product, host or stable asset ID and process lifetime. Restrict the source and one known host during initial testing.

### R15 · Correctly handle a bucket that already existed

This is the shorter version of R12 for the requirement “object written, then viewer grant.” Here the 30 minutes start at the object write. A bucket created last year can qualify.

```yaral
rule Learn_GCS_Write_Then_Viewer_Grant {
  meta:
    author = "Detection Lab"
    description = "A Cloud Storage object write precedes a broad viewer grant on its bucket within thirty minutes."
    severity = "HIGH"

  events:
    $write.metadata.log_type = "GCP_CLOUDAUDIT"
    $write.metadata.product_event_type = "storage.objects.create"
    $write.security_result.action = "ALLOW"
    re.capture($write.target.resource.name, `^(projects/[^/]+/buckets/[^/]+)/objects/.+`) = $bucket_path

    $grant.metadata.log_type = "GCP_CLOUDAUDIT"
    $grant.metadata.product_event_type = "storage.buckets.setIamPolicy"
    $grant.security_result.action = "ALLOW"
    $grant.target.resource.name = $bucket_path
    $bucket_path != ""
    $grant.target.resource.attribute.labels["ser_binding_deltas_action"] = "ADD"
    $grant.target.resource.attribute.labels["ser_binding_deltas_role"] = "roles/storage.objectViewer"
    $grant.target.resource.attribute.labels["ser_binding_deltas_member"] = /^(allUsers|allAuthenticatedUsers)$/
    $write.metadata.event_timestamp.seconds < $grant.metadata.event_timestamp.seconds

  match:
    $bucket_path over 30m after $write

  outcome:
    $object_names = array_distinct($write.target.resource.name)
    $writers = array_distinct($write.principal.user.email_addresses)
    $grantors = array_distinct($grant.principal.user.email_addresses)
    $grant_time = min($grant.metadata.event_timestamp.seconds)

  condition:
    $write and $grant
}
```

Use the same path, result and single-change checks as R12. A write at 10:06 followed by a qualifying grant at 10:17 can match this rule even when no bucket creation is visible. A pre-existing grant followed only by a write does not qualify.

**Read further**  
[Get started with YARA-L](https://docs.cloud.google.com/chronicle/docs/yara-l/getting-started) · [Events section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/events-syntax) · [Correlate data using outer joins](https://docs.cloud.google.com/chronicle/docs/investigation/outer-joins) · [Functions](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) · [Use aggregations in YARA-L queries](https://docs.cloud.google.com/chronicle/docs/investigation/use-aggregations-in-yaral-detection-rules) · [Repeated fields](https://docs.cloud.google.com/chronicle/docs/yara-l/repeated-fields) · [Create multi-stage queries](https://docs.cloud.google.com/chronicle/docs/investigation/multi-stage-yaral) · [Unified Data Model field list](https://docs.cloud.google.com/chronicle/docs/reference/udm-field-list) · [UDM usage guide](https://docs.cloud.google.com/chronicle/docs/unified-data-model/udm-usage) · [Collect Google Cloud Audit Logs](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/gcp-cloudaudit) · [Public access prevention](https://docs.cloud.google.com/storage/docs/public-access-prevention)

## Common Detection Patterns (Cross-Platform)

This section documents detection patterns that appear across **YARA-L**, **CQL** and **SPL**. Each pattern shows the YARA-L form first, then notes how the same logic translates to CQL and SPL. Use these as starting points — replace field names, values and thresholds with your own environment's data.

---

### Pattern 1 · Allowlist / Denylist Filtering

Use a maintained reference list or data table to drop known-good events or flag known-bad ones. This is the most common way to "drop things from a list" during detection.

**YARA-L**

```yaral
rule Denylist_IPs_And_Allowlist_ServiceAccounts {
  meta:
    author = "Detection Lab"
    description = "Flag connections to denylisted IPs, excluding allowlisted service accounts."
    severity = "MEDIUM"

  events:
    $e.metadata.event_type = "NETWORK_CONNECTION"
    $e.principal.ip != ""

    # Denylist: known-bad IPs (inline for small sets)
    not re.regex($e.principal.ip, `^(10\.0\.1\.10|10\.0\.1\.11|10\.0\.1\.12)$`)

    # Allowlist: reference list of known-good service accounts
    not($e.principal.user.userid in %svc_accounts)

    $e.principal.hostname != ""

  match:
    $e.principal.ip over 10m

  outcome:
    $hit_ips = array_distinct($e.principal.ip)
    $hit_users = array_distinct($e.principal.user.userid)

  condition:
    $e
}
```

**CQL equivalent** — use `match()` with a lookup file, or inline `in()`:

```cql
# Denylist: inline IP set
not(src_ip in ["10.0.1.10", "10.0.1.11", "10.0.1.12"])

# Allowlist: reference list via match()
match(file="svc_accounts.csv", column="account", field=User, strict=false)
| not(isnull(account))
```

**SPL equivalent** — use `inputlookup` or `lookup`:

```spl
# Denylist: inline negated match
| where NOT match(src_ip, "^(10\.0\.1\.10|10\.0\.1\.11|10\.0\.1\.12)$")

# Allowlist: lookup drops known-good
| lookup svc_accounts.csv account OUTPUT found
| where isnull(found)
```

**When to use**: Small denylists inline; large or frequently-changing lists in a reference list/table.

---

### Pattern 2 · IOC Matching (Threat Intelligence)

Match event fields against threat-intel indicators (IPs, domains, file hashes, URLs).

**YARA-L**

```yaral
events:
  $e.metadata.event_type = "NETWORK_CONNECTION"
  $e.target.ip != ""
  $e.target.ip in %threat_intel_ips

outcome:
  $ioc_type = "malicious_ip"
  $ioc_source = "threat_intel_v1"

condition:
  $e
```

**CQL equivalent**

```cql
match(file="ioc_feed.csv", column="indicator", field=RemoteAddressIP4, include=["threat_type", "confidence"], strict=false)
| not(isnull(threat_type))
```

**SPL equivalent**

```spl
| lookup ioc_feed.csv indicator AS dest_ip OUTPUT threat_type, confidence
| where isnull(threat_type) == false
```

**When to use**: When you have an external threat-feed file or reference list to match against.

---

### Pattern 3 · Time Series Graphs & Charts

Plot event counts over time buckets. The chart type (line, bar, area) is chosen in the UI; the query returns one row per time bucket.

**YARA-L Search**

```search
metadata.event_type = "USER_LOGIN"
security_result.action = "FAIL"
$user = target.user.userid
$user != ""

match:
  $user by 5m

outcome:
  $failures = count_distinct(metadata.id)

order:
  window_start asc
```

*Choose a line chart: horizontal axis = time bucket, height = `$failures`, separate lines = `$user`.*

**CQL equivalent**

```cql
#event_simpleName=UserLogon
| action="failure"
| timeChart(span=5m, function=count(), series=User, timezone=UTC)
```

**SPL equivalent**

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

**When to use**: Dashboards, trend analysis, spotting spikes over time.

---

### Pattern 4 · Threshold / Burst Detection

Fire when N or more events of a type occur within a time window, grouped by a key.

**YARA-L rule**

```yaral
rule BruteForce_Burst {
  meta:
    author = "Detection Lab"
    description = "5 or more login failures from one account in 10 minutes."
    severity = "HIGH"

  events:
    $e.metadata.event_type = "USER_LOGIN"
    $e.security_result.action = "FAIL"
    $user = $e.target.user.userid
    $user != ""

  match:
    $user over 10m

  outcome:
    $fail_count = count_distinct($e.metadata.id)

  condition:
    $fail_count >= 5
}
```

**CQL equivalent**

```cql
#event_simpleName=UserLogon
| action="failure"
| groupBy([User], function=[count(as=failures)], limit=10000)
| failures >= 5
```

**SPL equivalent**

```spl
index=auth EventCode=4625
| stats count() AS failures BY user
| where failures >= 5
```

*Time-bounded SPL:*

```spl
index=auth EventCode=4625
| bin _time span=10m
| stats count() AS failures BY _time, user
| where failures >= 5
```

**When to use**: Brute force, password spray, rapid repeated actions.

---

### Pattern 5 · Sequence / Correlation (A then B)

Detect when event A happens, followed by event B, linked by a shared key within a time window.

**YARA-L rule**

```yaral
rule Write_Then_Broad_Grant {
  meta:
    author = "Detection Lab"
    description = "Cloud Storage object write followed by broad viewer grant within 30 minutes."
    severity = "HIGH"

  events:
    $write.metadata.log_type = "GCP_CLOUDAUDIT"
    $write.metadata.product_event_type = "storage.objects.create"
    $write.security_result.action = "ALLOW"
    re.capture($write.target.resource.name, `^(projects/[^/]+/buckets/[^/]+)/objects/.+`) = $bucket_path

    $grant.metadata.log_type = "GCP_CLOUDAUDIT"
    $grant.metadata.product_event_type = "storage.buckets.setIamPolicy"
    $grant.security_result.action = "ALLOW"
    $grant.target.resource.name = $bucket_path
    $bucket_path != ""
    $grant.target.resource.attribute.labels["ser_binding_deltas_member"] = /^(allUsers|allAuthenticatedUsers)$/
    $write.metadata.event_timestamp.seconds < $grant.metadata.event_timestamp.seconds

  match:
    $bucket_path over 30m after $write

  outcome:
    $object_names = array_distinct($write.target.resource.name)
    $writers = array_distinct($write.principal.user.email_addresses)
    $grantors = array_distinct($grant.principal.user.email_addresses)

  condition:
    $write and $grant
}
```

**CQL equivalent**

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

**SPL equivalent**

```spl
(index="gcaudit" "storage.objects.create")
OR (index="gcaudit" "storage.buckets.setIamPolicy" (member=allUsers OR member=allAuthenticatedUsers))
| transaction bucket_path maxspan=30m startswith="storage.objects.create" endswith="storage.buckets.setIamPolicy"
| where duration > 0
```

**When to use**: Process chains, write-then-grant, login-then-escalation, download-then-delete.

---

### Pattern 6 · Baseline / Anomaly Detection

Compare current activity to a historical baseline (average, median, percentiles) and flag significant deviation.

**YARA-L** — use `metrics.*` functions in Search or `window.*` in rules:

```search
metadata.event_type = "USER_LOGIN"
$user = target.user.userid
$user != ""

match:
  $user by 1h

outcome:
  $hourly_count = count_distinct(metadata.id)

# Then compare $hourly_count to metrics.auth_attempts_success in a second stage
```

**CQL equivalent**

```cql
#event_simpleName=UserLogon
| timeChart(span=1h, function=count(), series=User)
| streamstats window=7 avg(count) AS baseline_avg
| count > (baseline_avg * 2)
```

**SPL equivalent**

```spl
index=auth EventCode=4625
| bin _time span=1h
| stats count() AS hourly_count BY _time, user
| eventstats avg(hourly_count) AS baseline_avg BY user
| where hourly_count > (baseline_avg * 2)
```

**When to use**: Unusual volume, off-hours activity, deviation from a user's normal baseline.

---

### Pattern 7 · Geolocation & IP Intelligence

Enrich IP fields with geo/ASN context and flag connections from unexpected countries or networks.

**YARA-L**

```yaral
events:
  $e.metadata.event_type = "NETWORK_CONNECTION"
  $e.principal.ip != ""
  net.ip_in_range_cidr($e.principal.ip, "10.0.0.0/8") == false  # exclude internal
  # Geo check would come from enriched UDM fields or a reference list
  not($e.principal.ip in %allowed_countries_ips)

outcome:
  $geo_risk = "external_non_allowed"

condition:
  $e
```

**CQL equivalent**

```cql
#event_simpleName=NetworkConnectIP4
| ipLocation(RemoteAddressIP4)
| not(cidr(RemoteAddressIP4, subnet=["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]))
| Country != "US" and Country != "CA"
```

**SPL equivalent**

```spl
index=network
| lookup geo_ips.csv ip AS dest_ip OUTPUT country, asn
| where NOT cidrmatch("10.0.0.0/8,172.16.0.0/12,192.168.0.0/16", dest_ip)
| where NOT country IN ("US", "CA")
```

**When to use**: Impossible travel, connections from unexpected countries, unknown ASNs.

---

### Pattern 8 · Process Lineage (Parent-Child Tree)

Trace a process tree: parent launched child, possibly across multiple hops.

**YARA-L rule**

```yaral
rule Process_Tree_Parent_Child {
  meta:
    author = "Detection Lab"
    description = "Link parent process launch to child process launch on same host."
    severity = "INFO"

  events:
    $parent.metadata.event_type = "PROCESS_LAUNCH"
    $child.metadata.event_type = "PROCESS_LAUNCH"
    $parent.principal.hostname = $host
    $child.principal.hostname = $host
    $parent.target.process.product_specific_process_id = $ppid
    $child.principal.process.product_specific_process_id = $ppid
    $host != ""
    $ppid != ""
    $parent.metadata.event_timestamp.seconds < $child.metadata.event_timestamp.seconds

  match:
    $host, $ppid over 10m

  outcome:
    $parent_paths = array_distinct($parent.target.process.file.full_path)
    $child_paths = array_distinct($child.target.process.file.full_path)

  condition:
    $parent and $child
}
```

**CQL equivalent**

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
```

**SPL equivalent**

```spl
index=endpoint EventCode=1 OR EventCode=3
| autoregress process_name AS parent_name, parent_pid AS parent_pid
| where parent_pid = ProcessId
| stats values(child_process) BY parent_process
```

**When to use**: Living-off-the-land, process injection, suspicious parent-child pairs.

---

### Pattern 9 · Lateral Movement

Detect an account authenticating to an unusual host, or using an unusual auth method.

**YARA-L**

```yaral
events:
  $e.metadata.event_type = "USER_LOGIN"
  $e.security_result.action = "ALLOW"
  $user = $e.target.user.userid
  $host = $e.target.resource.name
  $user != ""
  $host != ""

  # Baselined host list per user — flag hosts never seen before for this user
  not($host in %user_baseline_hosts[$user])

match:
  $user over 7d

outcome:
  $new_hosts = array_distinct($host)

condition:
  $e
```

**CQL equivalent**

```cql
#event_simpleName=UserLogon
| action="success"
| defineTable(name="user_host_baseline", query={
  #event_simpleName=UserLogon
  | groupBy([User, ComputerName], function=count())
})
| match(table="user_host_baseline", field=[User, ComputerName], column=[User, ComputerName], strict=false)
| isnull(_join_User)
```

**SPL equivalent**

```spl
index=auth EventCode=4624
| stats values(dest) AS hosts BY user
| lookup user_host_baseline.csv user OUTPUT baseline_hosts
| where mvcount(mvfilter(isnull(match(baseline_hosts, dest)))) > 0
```

**When to use**: Pass-the-hash, RDP to new server, SSH jump hosts, unusual remote logon.

---

### Pattern 10 · Data Exfiltration

Detect large outbound data transfers or unusual upload volume.

**YARA-L** — use `metrics.network_bytes_outbound` or count distinct destination IPs:

```search
metadata.event_type = "NETWORK_CONNECTION"
$e.principal.ip != ""
$e.target.ip != ""

match:
  $e.principal.user.userid by 1h

outcome:
  $outbound_bytes = sum($e.network.sent_bytes)
  $distinct_dests = count_distinct($e.target.ip)

# Then condition or alert on $outbound_bytes exceeding baseline
```

**CQL equivalent**

```cql
#event_simpleName=NetworkConnectIP4
| timeChart(span=1h, function=sum(BytesOut), series=User)
| sum > (baseline_avg * 5)
```

**SPL equivalent**

```spl
index=network (action=allow OR action=success)
| stats sum(bytes_out) AS total_out, values(dest) AS dests BY user, _time
| where total_out > 10000000  # 10 MB threshold
| sort 0 -total_out
```

**When to use**: Large uploads, unusual external destinations, data staging before exfil.

---

### Pattern Selection Guide

| What you want to detect | Best pattern | YARA-L tool | CQL tool | SPL tool |
|---|---|---|---|---|
| Block known-bad / allow known-good | Pattern 1 (List) | `%list`, `in %list` | `match(file=...)` | `lookup`, `inputlookup` |
| Match threat-intel indicators | Pattern 2 (IOC) | `%list`, `in %list` | `match()` | `lookup` |
| Chart counts over time | Pattern 3 (Graph) | `match: $k by 5m` | `timeChart()` | `bin` + `stats` + `timechart` |
| N events in window | Pattern 4 (Threshold) | `match: $k over 10m` + `#e >= N` | `groupBy()` + count | `stats count() BY key` |
| A then B sequence | Pattern 5 (Sequence) | `match: $k over Xm after $a` | `defineTable()` + `match()` | `transaction` |
| Deviate from baseline | Pattern 6 (Baseline) | `metrics.*` / `window.*` | `streamstats` + `eventstats` | `eventstats` + `where` |
| Geo / IP reputation | Pattern 7 (Geo) | `net.ip_in_range_cidr` | `ipLocation()` | `lookup` + `cidrmatch` |
| Process parent-child | Pattern 8 (Lineage) | Separate event roles + keys | `selfJoinFilter()` | `autoregress` + `streamstats` |
| Unusual host for user | Pattern 9 (Lateral) | Reference list per user | `defineTable()` + `match()` | `lookup` + `stats values()` |
| Large outbound transfer | Pattern 10 (Exfil) | `sum()` outcome / `metrics.*` | `timeChart(sum(...))` | `stats sum()` + `where` |

**Cross-platform note**: All three platforms support the same detection logic; the syntax differs. Start from the investigation question (what key, what time window, what threshold), then pick the pattern and translate to your platform's syntax.

## MITRE ATT&CK Mapping — YARA-L Detection Techniques

Map YARA-L detection rules to MITRE ATT&CK Enterprise techniques. Use this table when authoring `meta.attack_technique` values or when reviewing rule coverage.

| ATT&CK Technique | ID | Detection Approach | YARA-L Pattern | Example Rule |
|------------------|-----|--------------------|----------------|--------------|
| Brute Force | T1110 | Multiple failed logons from one account | `match: $user over 10m` + `#fail >= 5` | R01 |
| Password Spraying | T1110.003 | Few failures across many accounts | `match: $ip over 10m` + `#user >= 5` | R02 |
| Valid Accounts | T1078 | Logon from unusual host or time | `not($host in %user_baseline_hosts[$user])` | Custom |
| Account Discovery | T1087 | Enumeration of user accounts | `metadata.event_type = "USER_DISCOVERY"` | Custom |
| Process Injection | T1055 | Unusual parent-child process | Separate `$parent`/`$child` roles over PID | R05 |
| Command and Scripting Interpreter | T1059 | PowerShell with encoded commands | `re.regex($cmd, `(?i)-enc\s+\w+`)` | Custom |
| Data from Cloud Storage | T1530 | Object download followed by deletion | `$download` then `$delete` on same object | R12 |
| Cloud Account Access | T1078.004 | Console login from new IP | `$ip != %known_ips[$user]` | Custom |
| Impair Defenses | T1562 | Disable or modify security tools | `security_result.action = "MODIFY"` on policy | Custom |
| Exfiltration Over Cloud Storage | T1567.002 | Large outbound object upload | `sum($e.network.sent_bytes)` over time bucket | S20 |

**How to use**: Set `meta.attack_technique = "T1110"` in your rule's `meta` section, and add `meta.attack_tactic = "credential-access"` when applicable. Verify the technique ID against [MITRE ATT&CK](https://attack.mitre.org/) before publishing.

<a id="c24"></a>

## 24 · Practice and answer key

**Type:** Practice

Use one short session per row. For each exercise, state the unit you are counting, write or change the query, predict a result and then check the explanation.

| Session | Work to do | Finish when you can… |
|---|---|---|
| 1 | Run S01 and S02, then adapt R01 | Name the exact fields for one known source |
| 2 | Run S03 and compare the buckets | Explain a boundary with the same six records |
| 3 | Compare R02 and R03 | Distinguish event counts from unique user counts |
| 4 | Build S04 and R04 | Explain the role that connects two different keys |
| 5 | Test R05, R06 and R07 on paper | Predict reversed, missing and tied events |
| 6 | Check R08, R09 and R10 | Explain a multiplied sum and an incorrect exception |
| 7 | Compare S05–S07 with R11, R12 and R15 | Find which field or step loses the match |
| 8 | Build S08–S12 and inspect R13–R14 | Choose between a chart, a rule, history and previous detections |
| 9 | Recreate S13 and review chapter 22 | Explain how to test and safely release your own rule |
| 10 | Try S14–S16 and R16–R18 | Compare an empty capture, a repeated value and a grouped output |
| 11 | Compare S17, S18 and S19 | Sort rows and explain why their order differs from event order |
| 12 | Try R19, S20–S22 and the chapter 13 exercise | Explain the difference between active periods and every period |

### Twenty checks without looking up the code

1. How many fixed five-minute groups contain failures in chapter 07? How many reach five?
2. What changes if the success occurs at 10:05:10?
3. Why does grouping by IP and user break a “five users from an IP” detection?
4. You have A at 10:00, B at 10:18 and C at 10:07. All share a key. Is `after $a` sufficient for A → B → C?
5. A and B share only the same country and occur one second apart. Can that prove they belong to the same session?
6. Two failures join with three successes. When might a row count be six?
7. Which test keeps a login when there is no matching logout? Which also keeps it when there is a logout?
8. Which query would you use for quarterly totals by month and which rule would you use for five failures before success?
9. Two events have the same whole second. What is lost by changing `<` to `<=`?
10. You see a policy change and a bucket creation, but no object write. What evidence should you check?
11. Why can R15 match when R12 cannot?
12. A Test returns a detection but no alert reaches the analyst. What have you actually verified?
13. A filter uses `re.capture` on `localadmin` and checks that the result differs from `lab.example`. Why does it pass?
14. What happens if `$domain = strings.to_lower($e.target.user.userid)` is followed by `$domain = $e.target.user.userid`?
15. You added a match window and `$reported = $raw` stopped working. Give two ways to return names.
16. In S19, what changes if you replace `order: $attempts desc` with `order: $block asc`?
17. Daily counts are 2, 4, 6 and 27 zeros. What do `agg:avg` and `agg:num_metric_periods` return after `filter:event_count_sum >= 3`?
18. Can a five-minute custom failure count be averaged with `period:5m, window:30d` in one metric call?
19. A rule contains `$domain over 5m`. Does that ensure that the first event of type A precedes type B? Does sorting the report help?
20. One login has only a `BLOCK` action. Does it qualify for an explicit `FAIL` test and for `metrics.auth_attempts_fail`?

### Answer key

1. Two groups with counts of 2 and 3. Zero groups reach five.
2. Three failures precede the success. R05 falls below its threshold.
3. Each group contains only one user. Group by IP and count the other values.
4. No. Both later actions follow A. Require B < C as well.
5. No. A broad value can link unrelated activity. Find an actual session key or stronger combination.
6. When every failure links to every success in one group. Count distinct failure IDs to get two.
7. `$start and !$end` for missing only. `$start and #end >= 0` for optional.
8. Group a Search over the quarter by month and sum the intended measure. Use R05 for a success-anchored rule.
9. You admit ties with unknown order. Compare reliable fractions, or record the limitation.
10. Check `DATA_WRITE` logging, routing, arrival time, method spelling and original resource path.
11. R12 requires bucket creation within the same overall window. R15 starts with a write into any qualifying bucket.
12. The test produced a match on stored data. Test does not send alerts. Check live state, scheduling, suppression and routing separately.
13. A failed extraction returns empty text. Empty text differs from the excluded domain. Test that it is nonempty as well.
14. Both must be equal. An input with upper-case letters will fail. Use two names to keep both spellings.
15. Collect `array_distinct($raw)` or return `window.first($e.metadata.event_timestamp.seconds, $raw)` for the earliest name. Decide how to handle ties.
16. The two same qualifying rows appear in time order. The earlier row with 3 attempts comes first.
17. The active values are 4 and 6, giving a mean of 5 and two periods.
18. No. Use S22 in Search. Its first stage defines your bins and its final stage computes their average.
19. Neither orders the event roles. Add an equality key and explicit event-time comparisons. Use an anchor when the question needs one.
20. It fails the explicit test. It meets the metric’s no-ALLOW action test for login records, subject to valid dimensions and available history.

### Independent project

Choose a familiar source such as ADFS, a WAF [web application firewall] or a cloud audit feed. Write a search for one behavior, a chart by time, a two-role rule and an ordered three-role rule. For each, keep a record that should match, one that should fail because the key differs and one that should fail because the order differs where order matters.

| Check | Record your answer |
|---|---|
| Behavior | What exactly happened, and what cannot be inferred? |
| Evidence | What is the raw path, UDM field, type and sample value for each test? |
| Scope | What prevents collisions across accounts, hosts, projects or customers? |
| Time | Which clock, window, strictness and boundary apply? |
| Counts | Are you counting rows, events, distinct values or time blocks? |
| Review | What ordinary workflow resembles this? Who can confirm it? |
| Test | Which examples matched, which were missed, and which checks are pending? |

The companion lab files contain invented rows and an offline checker. They show how the example logic behaves with changed inputs. They cannot model Google’s exact window alignment, parser behavior, scheduler, duplicate handling or alert delivery.

**Read further**  
[Apply YARA-L 2.0 windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic) · [Condition section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) · [YARA-L 2.0 known issues](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-issues) · [Edit rules in the Rules Editor](https://docs.cloud.google.com/chronicle/docs/detection/manage-all-rules) · [Cloud Audit Logs with Cloud Storage](https://docs.cloud.google.com/storage/docs/audit-logging)

<a id="c25"></a>

## 25 · Function index

**Type:** Reference

The tables cover the 71 headings on Google’s main YARA-L functions page at the review date, including the metrics family. Additional operations documented on separate pages follow the tables. This index is a guide to choosing a function. Replace `t` with event seconds, `x` with a numeric field and other plain argument names with your actual data. These expressions belong inside queries.

**R** means Rules, **S** means Search and **D** means Dashboards where explicitly listed on that page. A missing D does not by itself rule out Dashboard support. Check the dashboard reference and your editor. Availability can also depend on the section and field type.



> **Reference:** [All functions](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) · [Dashboard functions](https://docs.cloud.google.com/chronicle/docs/reference/yaral-functions-native-dashboards) · [Preview functions](https://docs.cloud.google.com/chronicle/docs/preview/detection-engine/yara-l-2-0-functions/window-percentile)

### Arrays and repeated fields

| Example expression | Area | Purpose and limits | Reference |
|---|---|---|---|
| `arrays.concat(["x"], ["y"])` | R+S | Combine two lists of strings to get ["x","y"]. | | [arrays.concat](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `arrays.index_to_float(["1.5"], 0)` | R+S | Read item zero as a decimal number. | | [arrays.index_to_float](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `arrays.index_to_int(["42"], 0)` | R+S | Read item zero as an integer. A conversion failure can become zero. | | [arrays.index_to_int](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `arrays.index_to_str(["a","b"], 1)` | R+S | Read item one as text, giving b. An invalid index can yield empty text. | | [arrays.index_to_str](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `arrays.join_string(["a","b"], ",")` | R+S | Produce a,b for display. | | [arrays.join_string](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `arrays.length($e.principal.ip)` | R+S | Count entries in a repeated UDM field. | | [arrays.length](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `arrays.max([2,7,4])` | R+S | Return the largest number, 7. | | [arrays.max](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `arrays.min([0,4,7], true)` | R+S | Ignore zeros in this call, giving 4. | | [arrays.min](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `arrays.size(["a","a"])` | R+S | Count entries in a computed array, including duplicates. | | [arrays.size](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)

### Conversions, grouping and hashing

| Example expression | Area | Purpose and limits | Reference |
|---|---|---|---|
| `bytes.to_base64($e.metadata.id)` | R+S | Encode bytes as printable Base64 text. Useful for reviewing an event ID. | | [bytes.to_base64](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `cast.as_bool("true")` | R+S | Convert to true. Check which input forms the source uses. | | [cast.as_bool](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `cast.as_float("2.75")` | R+S | Convert numeric text for a decimal calculation. | | [cast.as_float](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `cast.as_int("120")` | R+S | Convert numeric text to an integer. A bad conversion can produce zero. | | [cast.as_int](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `cast.as_string(443)` | R+S | Turn an integer into text for a label. | | [cast.as_string](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `hash.fingerprint2011("host-a")` | R | Compute an unsigned numeric fingerprint [compact identifier]. Avoid using it for security verification. | | [hash.fingerprint2011](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `group(principal.ip, target.ip)` | S | Build a Search placeholder across similar fields. Use it in event filtering. | | [group](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `hash.sha256("host-a")` | R | Calculate a SHA-256 digest [fixed-length result of a hash function] from a string. | | [hash.sha256](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)

### Math and geography

| Example expression | Area | Purpose and limits | Reference |
|---|---|---|---|
| `math.abs(3 - 8)` | R+S | Distance from zero, giving 5. | | [math.abs](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `math.ceil(1.1)` | R+S | Round up to 2. | | [math.ceil](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `math.floor(1.9)` | R+S | Round down to 1. | | [math.floor](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `math.geo_distance(lon1, lat1, lon2, lat2)` | R | Distance in metres. Longitude comes first. Invalid coordinates can yield -1. | | [math.geo_distance](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `math.is_increasing(2, 4, 8)` | R+S | Test strictly increasing numbers. Equal values fail. Use event equality links separately. | | [math.is_increasing](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `math.log(1)` | R+S | Natural logarithm [power of the number e giving the input], here 0. | | [math.log](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `math.pow(2, 10)` | R+S | Raise 2 to the tenth power, giving 1,024. | | [math.pow](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `math.random()` | R+S | Produce a value from 0 up to but excluding 1. Avoid for reproducible decisions. | | [math.random](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `math.round(1.236, 2)` | S | Round to two decimal places, giving 1.24. | | [math.round](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `math.sqrt(81)` | R+S | Square root, giving 9. | | [math.sqrt](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)

### History, network and patterns

| Example expression | Area | Purpose and limits | Reference |
|---|---|---|---|
| `metrics.auth_attempts_fail(…)` | R+S | Use a supported historical measure with period, window, metric, calculation and entity filters. See chapter 13 for the 22 functions, S20–S22 and R13 in chapter 21. | | [metrics.auth_attempts_fail](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions)
| `net.ip_in_range_cidr(ip, "192.0.2.0/24")` | R+S | Check whether an IP belongs to one network. | | [net.ip_in_range_cidr](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `re.regex(host, "^api-")` | R+S | Test for a prefix. RE2 [the pattern engine] omits lookahead and lookbehind, which test surrounding text. | | [re.regex](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-regex)
| `re.capture(user, "@([^@]+)$")` | R+S | Return the first captured domain, or empty text when unmatched. At most one group. | | [re.capture](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-capture)
| `re.capture_all(text, "[0-9]+")` | R+S+D | Collect separate runs of digits as an array. At most one capture group. | | [re.capture_all](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-capture_all)
| `re.replace(name, "^user:", "")` | R+S | Remove a user prefix. A general pattern can replace several occurrences. | | [re.replace](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-replace)
| `optimization.sample_rate(id, 1, 10)` | R | Keep a repeatable fraction based on the input ID. Unsuitable for exact event counts. | | [optimization.sample_rate](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)

### Text and encoded values

| Example expression | Area | Purpose and limits | Reference |
|---|---|---|---|
| `strings.base64_decode("SGk=")` | R+S | Decode to the text Hi. Invalid input may pass through unchanged. | | [strings.base64_decode](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `strings.coalesce("", "maya")` | R+S | Choose the first nonempty string, giving maya. | | [strings.coalesce](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `strings.concat("lab-", 7)` | R+S | Join pieces into the text lab-7. | | [strings.concat](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `strings.contains("lab-7", "ab")` | R+S | True if the shorter text occurs anywhere. | | [strings.contains](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `strings.count_substrings("abab", "ab")` | R+S | Count non-overlapping matches, giving 2. | | [strings.count_substrings](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `strings.starts_with("lab-7", "lab-")` | R+S | Check a nonempty prefix. | | [strings.starts_with](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `strings.ends_with("log.csv", ".csv")` | R+S | Check a suffix [text at the end]. | | [strings.ends_with](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `strings.extract_domain("https://a.example.org")` | R+S | Get the main registered domain, example.org. | | [strings.extract_domain](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `strings.extract_hostname("https://a.example.org")` | R+S | Keep the full host, a.example.org. | | [strings.extract_hostname](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `strings.from_base64("SGk=")` | R+S | Decode Base64 to bytes. The return type differs from base64_decode. | | [strings.from_base64](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `strings.from_hex("4142")` | R+S | Decode hexadecimal [base 16] text into bytes. | | [strings.from_hex](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `strings.length("abc")` | R+S | Count characters, giving 3. | | [strings.length](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `strings.ltrim("--lab", "-")` | R+S | Remove selected characters from the left. | | [strings.ltrim](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `strings.reverse("abc")` | R+S | Return cba. | | [strings.reverse](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `strings.rtrim("lab--", "-")` | R+S | Remove selected characters from the right. | | [strings.rtrim](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `strings.split("a/b", "/")` | R+S | Create a list containing a and b. | | [strings.split](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `strings.to_lower("Lab")` | R+S | Convert to lab. | | [strings.to_lower](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `strings.to_upper("Lab")` | R+S | Convert to LAB. | | [strings.to_upper](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `strings.trim("-lab-", "-")` | R+S | Remove the selected characters from both ends. | | [strings.trim](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `strings.url_decode("a%20b")` | R+S | Turn a URL escape into its character, giving a space between a and b. |

### Date and time

| Example expression | Area | Purpose and limits | Reference |
|---|---|---|---|
| `timestamp.as_unix_seconds("2026-01-01 00:00:00", "UTC")` | R+S | Turn a formatted date and time into seconds since 1970-01-01 UTC. | | [timestamp.as_unix_seconds](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `timestamp.current_seconds()` | R+S | Execution time in seconds. This can differ from historical event time. | | [timestamp.current_seconds](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `timestamp.get_date(t, "Asia/Kolkata")` | R+S | Calendar date as a year-month-day string. | | [timestamp.get_date](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `timestamp.get_minute(t, "UTC")` | R+S | Minute within the hour, 0–59. Keep the hour and date for a unique bucket. | | [timestamp.get_minute](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `timestamp.get_hour(t, "Asia/Kolkata")` | R+S | Hour of the local day, 0–23. | | [timestamp.get_hour](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `timestamp.get_day_of_week(t, "UTC")` | R+S | Sunday is 1 and Saturday is 7. | | [timestamp.get_day_of_week](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `timestamp.get_timestamp(t, "%F %T", "UTC")` | R+S | Format seconds as a readable date and time. | | [timestamp.get_timestamp](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `timestamp.get_week(t, "UTC")` | R+S | Sunday-based week number, 0–53. Include a year when grouping. | | [timestamp.get_week](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `timestamp.now()` | R+S | Another name for timestamp.current_seconds(). | | [timestamp.now](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)

### Window calculations

| Example expression | Area | Purpose and limits | Reference |
|---|---|---|---|
| `window.avg(x, true)` | R | Mean of the matched values, ignoring zero in this example. Omit the second argument to include zero. | | [window.avg](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `window.first(t, text)` | R | Text from the record with the lowest integer sort value. | | [window.first](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `window.last(t, text)` | R | Text from the record with the highest integer sort value. | | [window.last](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `window.median(x, false)` | R | Middle value. With two middle values Google documents that either may be chosen. | | [window.median](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `window.mode(x)` | R | A value that appears most often. | | [window.mode](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `window.range(x, false)` | R+S | Return the smallest and largest values as a pair. | | [window.range](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `window.stddev(x)` | R | Standard deviation [how spread out the numbers are, in the original unit]. | | [window.stddev](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| `window.variance(x)` | R | Variance [a measure of spread in squared units]. | | [window.variance](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)

### Functions documented in other sections

| Where to look | Other operations | Use | Reference |
|---|---|---|---|
| Outcomes | `count`, `count_distinct`, `min`, `max`, `sum`, `array`, `array_distinct` | See chapter 08 for complete examples | | [Outcome syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/outcome-syntax)
| Conditions | `arrays.contains($names, "maya")` | Check a supported list outcome | | [Condition syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax)
| Calculations | `if(test, yes, no)` | Select a result from two branches | | [Calculations](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| Statistical Search | `avg`, `stddev`, `earliest`, `latest` | Compute measures in Search without the Rules window prefix | | [Statistics](https://docs.cloud.google.com/chronicle/docs/investigation/statistics-aggregations-in-udm-search)
| Window calculation guide | `window.percentile`, `window.variance_pop`, `window.last_non_null` | Extra entries in a separate guide. Check feature availability before using | | [Window percentile](https://docs.cloud.google.com/chronicle/docs/preview/detection-engine/yara-l-2-0-functions/window-percentile)
| Numeric field issues | `cast.as_uint` | Convert supported values to an unsigned integer when required | | [cast.as_uint](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
| Historical metrics | `metrics.auth_attempts_success`, `metrics.network_bytes_outbound` and other documented measures | Check permitted time periods, filters and data coverage | | [Metrics functions](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions)

**Read further**  
[Functions](https://docs.cloud.google.com/chronicle/docs/yara-l/functions) · [Outcome section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/outcome-syntax) · [Use aggregations in YARA-L queries](https://docs.cloud.google.com/chronicle/docs/investigation/use-aggregations-in-yaral-detection-rules) · [Condition section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax) · [window.percentile • preview](https://docs.cloud.google.com/chronicle/docs/preview/detection-engine/yara-l-2-0-functions/window-percentile) · [Use metrics functions for Risk Analytics rules](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions) · [Historical metrics in Search](https://docs.cloud.google.com/chronicle/docs/investigation/yara-l-2-0-metrics-search) · [YARA-L 2.0 known issues](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-issues) · [YARA-L 2.0 functions for dashboards](https://docs.cloud.google.com/chronicle/docs/reference/yaral-functions-native-dashboards) · [Analyze search data with statistics](https://docs.cloud.google.com/chronicle/docs/investigation/statistics-aggregations-in-udm-search)

<a id="c26"></a>

## 26 · Sources and verification notes

**Type:** Reference

**Review date** 12 December 2026. This is an independent learning guide to Google SecOps YARA-L 2.0. It explains the official material in practical terms and adds original examples. The linked pages remain the authority for new releases and account-specific features.

### What was checked

- Primary Google pages were used for syntax, window support, join behavior, data types, known issues and rule testing.
- The Chronicle community example supplied an independent check on placing ordered time comparisons alongside identity links. Sigma’s ordered example helped distinguish event count from event order. Neither was imported as a template.
- The first 47 checks passed on invented records in the local practice model. The additional checks cover patterns, sample values, grouping, sorting and the hand-calculated daily examples. See [Chapter 24 · Practice and answer key](#c24) for the individual exercises. It tests reasoning about keys, ordering, time and counts. It does not load YARA-L or contact a tenant [your organization’s SecOps environment]. Source mappings, syntax acceptance, production timing, existing rule overlap and alert routing remain unverified.

### When references differ

| Topic | Practical choice |
|---|---|
| `over` and `condition` in Search | The general statistics page lists older restrictions. The dedicated match and Search condition pages show support. Use the dedicated examples in the relevant editor. If needed for inspection, remove `condition` and read the outcome columns. Changing `over` to `by` also changes window behavior |
| `by` in a rule | Use fixed Search buckets for charts. Confirm that rule preview support is available before using `by` in a rule |
| `before` and `after` outside Rules | Follow the dedicated window guide for ordinary Search. Use pairwise timestamp filters in Search and test pivots in Rules |
| Timestamp comparisons | Full rule examples put comparisons in `events` alongside joins. Follow that pattern for record-level ordering |
| Window maximum | Use the relevant match, scheduling and product-specific limits. Avoid one universal maximum |
| Missing event | Keep a required starting event for ordinary absence rules. Check fixed zero-count features independently |
| Field mapping | A real original record paired with its UDM version decides which field and value to use locally |

### Reading list

The links below are grouped by the task they help with. The page titles lead to live documentation, which may change after this review.

### Core language

- [Get started with YARA-L](https://docs.cloud.google.com/chronicle/docs/yara-l/getting-started)
- [Meta section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/meta-syntax)
- [Events section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/events-syntax)
- [Expressions, operators, and other constructs](https://docs.cloud.google.com/chronicle/docs/yara-l/expressions)
- [Repeated fields](https://docs.cloud.google.com/chronicle/docs/yara-l/repeated-fields)
- [Functions](https://docs.cloud.google.com/chronicle/docs/yara-l/functions)
- [Match section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/match-syntax)
- [Apply YARA-L 2.0 windowing logic](https://docs.cloud.google.com/chronicle/docs/yara-l/windowing-logic)
- [Outcome section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/outcome-syntax)
- [Condition section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/condition-syntax)
- [Options section syntax](https://docs.cloud.google.com/chronicle/docs/yara-l/options-syntax)
- [Use reference lists and data tables in YARA-L 2.0](https://docs.cloud.google.com/chronicle/docs/yara-l/reference-list-syntax)
- [Single and multiple event rules in YARA-L](https://docs.cloud.google.com/chronicle/docs/yara-l/yara-l-2-0-examples)
- [Use aggregations in YARA-L queries](https://docs.cloud.google.com/chronicle/docs/investigation/use-aggregations-in-yaral-detection-rules)
- [YARA-L 2.0 known issues](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-issues)
- [Apply YARA-L 2.0 rule best practices](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-best-practices)
- [re.regex](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-regex)
- [re.capture](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-capture)
- [re.capture_all](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-capture_all)
- [re.replace](https://docs.cloud.google.com/chronicle/docs/detection/yara-l-2-0-functions/re-replace)
- [RE2 pattern syntax](https://github.com/google/re2/wiki/Syntax)

### Fields, Search and Dashboards

- [Unified Data Model field list](https://docs.cloud.google.com/chronicle/docs/reference/udm-field-list)
- [UDM usage guide](https://docs.cloud.google.com/chronicle/docs/unified-data-model/udm-usage)
- [UDM resource types](https://docs.cloud.google.com/chronicle/docs/reference/rest/v1alpha/Noun)
- [Timestamp definitions](https://docs.cloud.google.com/chronicle/docs/detection/timestamp-definitions)
- [Analyze search data with statistics](https://docs.cloud.google.com/chronicle/docs/investigation/statistics-aggregations-in-udm-search)
- [Apply joins in search and dashboards](https://docs.cloud.google.com/chronicle/docs/investigation/search-joins)
- [Correlate data using outer joins](https://docs.cloud.google.com/chronicle/docs/investigation/outer-joins)
- [Control columns with select and unselect keywords](https://docs.cloud.google.com/chronicle/docs/investigation/select-unselect)
- [Search data tables](https://docs.cloud.google.com/chronicle/docs/investigation/data-tables)
- [Create multi-stage queries](https://docs.cloud.google.com/chronicle/docs/investigation/multi-stage-yaral)
- [Transition from SPL to YARA-L 2.0](https://docs.cloud.google.com/chronicle/docs/yara-l/transition_spl_yaral)
- [YARA-L 2.0 functions for dashboards](https://docs.cloud.google.com/chronicle/docs/reference/yaral-functions-native-dashboards)
- [window.percentile • preview](https://docs.cloud.google.com/chronicle/docs/preview/detection-engine/yara-l-2-0-functions/window-percentile)
- [Search conditions and N of X](https://docs.cloud.google.com/chronicle/docs/investigation/yara-l-2-0-conditions)
- [Remove duplicate results](https://docs.cloud.google.com/chronicle/docs/investigation/deduplication-yaral)
- [Historical metrics in Search](https://docs.cloud.google.com/chronicle/docs/investigation/yara-l-2-0-metrics-search)

### Rule operation and testing

- [Construct composite detection rules](https://docs.cloud.google.com/chronicle/docs/yara-l/composite-detection-rules)
- [Use metrics functions for Risk Analytics rules](https://docs.cloud.google.com/chronicle/docs/detection/metrics-functions)
- [Understand rule quotas](https://docs.cloud.google.com/chronicle/docs/detection/rule-quotas)
- [Understand rule run scheduling](https://docs.cloud.google.com/chronicle/docs/detection/rule-execution-frequency)
- [Understand rule detection delays](https://docs.cloud.google.com/chronicle/docs/detection/detection-delays)
- [Edit rules in the Rules Editor](https://docs.cloud.google.com/chronicle/docs/detection/manage-all-rules)
- [Run a rule against historical data](https://docs.cloud.google.com/chronicle/docs/detection/run-rule-historical-data)
- [Apply a rule to live data](https://docs.cloud.google.com/chronicle/docs/detection/run-rule-live-data)
- [UDM search compared with Rule results](https://docs.cloud.google.com/chronicle/docs/investigation/udm-search-vs-rules-results)
- [VerifyRule (V2) parity mapping](https://docs.cloud.google.com/chronicle/docs/reference/parity/rule/verify-rule)

### Google Cloud examples

- [Collect Google Cloud Audit Logs](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/gcp-cloudaudit)
- [Cloud Audit Logs with Cloud Storage](https://docs.cloud.google.com/storage/docs/audit-logging)
- [Sample queries](https://docs.cloud.google.com/logging/docs/view/query-library)
- [Public access prevention](https://docs.cloud.google.com/storage/docs/public-access-prevention)
- [IAM roles for Cloud Storage](https://docs.cloud.google.com/storage/docs/access-control/iam-roles)
- [Roles for service account authentication](https://docs.cloud.google.com/iam/docs/service-account-permissions)
- [Method: projects.serviceAccounts.keys.create](https://docs.cloud.google.com/iam/docs/reference/rest/v1/projects.serviceAccounts.keys/create)
- [BigQuery audit logs overview](https://docs.cloud.google.com/bigquery/docs/reference/auditlogs)
- [Method: jobs.getQueryResults](https://docs.cloud.google.com/bigquery/docs/reference/rest/v2/jobs/getQueryResults)

### Independent examples

- [Chronicle community rule • suspicious login and Drive download](https://github.com/chronicle/detection-rules/blob/main/rules/community/workspace/google_workspace_suspicious_login_and_google_drive_file_download.yaral)
- [Sigma • ordered correlation example](https://github.com/SigmaHQ/sigma-specification/blob/main/specification/sigma-correlation-rules-specification.md)
- [Google community • grouping and outcomes](https://security.googlecloudcommunity.com/tuesday-s-tip-of-the-week-93/tuesday-s-tip-of-the-week-match-windows-and-outcomes-controlling-when-and-what-your-rules-report-8049)

**Version note.** Recheck preview features, function support, parser mappings and scheduling before reusing these examples with new data. Last guide review on 12 December 2026.

## Glossary

| Term | Meaning |
|------|---------|
| **Placeholder** | A reusable name for a value taken from an event field (e.g., `$user`, `$ip`) |
| **Event variable** | A name for a set of candidate events (e.g., `$e`, `$write`, `$grant`) |
| **Match key** | The value used to connect or group related records |
| **Outcome** | A calculated or returned value from a rule or search |
| **Condition** | The final test that decides whether a detection fires |
| **Suppression key** | The field(s) that determine whether findings are treated as repeats |
| **Window** | A time bucket or sliding period used to group events (`by`, `over`, `before`, `after`) |
| **Cardinality** | The number of distinct values in a field or group |
| **IOC** | Indicator of Compromise — a known-bad IP, domain, hash, or URL |
| **ATT&CK** | MITRE Adversarial Tactics, Techniques & Common Knowledge — a framework for categorizing adversary behavior |
| **UDM** | Unified Data Model — Google SecOps' common field structure |

## Contributing

This is a community learning guide. Issues and pull requests are welcome for:

- New detection patterns with working examples
- Corrections to YARA-L syntax or function references
- Additional MITRE ATT&CK technique mappings
- Improved explanations or clearer examples
- Cross-platform translations (CQL / SPL → YARA-L)

**Contribution requirements:**

1. Provide a reproducible example (tested against Google SecOps where possible)
2. Identify the product and version (Google SecOps / Chronicle, YARA-L 2.0)
3. Show expected output or behavior
4. Cite the official Google documentation supporting the claim

**Official documentation is the authority.** Community examples are useful for learning patterns but must not override current product documentation.

# Chapter 27 — Rule Operations and Lifecycle

**Part:** VI — Lifecycle  
**Type:** Procedure

**Why this exists:** Writing a detection rule is only the beginning. Rules must be deployed, tested, monitored, and maintained. A rule that works in test may fail in production due to different data volumes, field extractions, or scheduling behavior.

**What it is:** Real-time vs scheduled rules, rule run frequency, enable/disable/archive, rule labels and ownership, rule replay and retrohunt, quotas and limits.

**How to use it:** Write your rule, test it against known-bad and known-good data, then schedule it with appropriate triggers and actions. Monitor alert volume and tune as needed.

**What can go wrong:** Scheduled rules consume search head resources. Poorly designed rules fire too often (alert fatigue) or too rarely (missed detections). Live queries are expensive for long time ranges.

---

## 27.1 Real-Time vs Scheduled Rules

| Aspect | Scheduled Rule | Live Rule |
|--------|-------------|-----------|
| Execution | Runs on a schedule | Runs continuously |
| Cost | Predictable | Higher (continuous) |
| Use case | Routine detections | Critical real-time alerting |
| Alerting | Yes, with suppression | Yes, immediate |
| Time range | Fixed (e.g., last 1 hour) | Sliding window |

**Skepticism:** Live rules on high-volume log types can be expensive. Use scheduled rules for routine detections, live rules only for critical real-time alerting.

---

## 27.2 Rule Run Frequency

| Frequency | Use Case | Considerations |
|-----------|----------|----------------|
| Every 5 minutes | Critical real-time detections | Highest frequency, most resource usage |
| Every 15 minutes | Most detection rules | Good balance for most detections |
| Every 30 minutes | Less critical detections | Lower resource usage |
| Every hour | Historical/daily detections | Lowest resource usage |
| Every 4 hours | Historical data, batch detections | Lowest resource usage |

**Skepticism:** Google SecOps does not support 1-minute rule frequency. The minimum scheduling interval is typically 5 minutes. More frequent = faster detection but higher cost. Less frequent = cheaper but slower detection. Match frequency to the detection's urgency and your account's quota limits.

**Skepticism:** More frequent = faster detection but higher cost. Less frequent = cheaper but slower detection. Match frequency to the detection's urgency.

---

## 27.3 Enable, Disable, Archive

| Action | Purpose | When to Use |
|--------|---------|-------------|
| Enable | Activate rule for production | After testing and validation |
| Disable | Temporarily stop rule | During tuning or incidents |
| Archive | Remove from active rules | When rule is obsolete |

**Skepticism:** Disabled rules still exist but don't fire. Archived rules are preserved for reference but don't run. Don't forget to re-enable disabled rules after tuning.

---

## 27.4 Rule Labels and Ownership

| Label | Purpose | Example |
|-------|---------|---------|
| `owner` | Who maintains the rule | `soc-team-lead` |
| `severity` | Expected impact | `HIGH`, `MEDIUM`, `LOW` |
| `category` | Detection category | `Authentication`, `Network` |
| `tactic` | MITRE ATT&CK tactic | `credential-access` |
| `technique` | MITRE ATT&CK technique | `T1110` |

**Skepticism:** Labels don't affect rule behavior — they're for organization and filtering. Keep them accurate and up to date.

---

## 27.5 Rule Replay and Retrohunt

**Rule Replay:** Re-run a rule against historical data to see what it would have detected.

**Retrohunt:** Run a new or modified rule against historical data to find past incidents.

**Skepticism:** Retrohunt on large time ranges can be expensive. Limit the time range and source. Retrohunt results show what the rule *would* have caught, not what it *did* catch.

---

## 27.6 Rule Quotas and Limits

| Limit | Description | Typical Value |
|-------|-------------|---------------|
| Concurrent rules | Rules running at once | Typically 50-100, varies by tier |
| Rule run frequency | How often a rule runs | Minimum 5 minutes, varies by tier |
| Rule lookback | How far back a rule can look | Typically up to 30 days |
| Alert volume | Alerts per rule per day | Typically 10,000+, varies by tier |

**Skepticism:** Quota exhaustion delays or rejects rules. Monitor rule usage and tier limits.

---

# Chapter 28 — Curated Detections and Exclusions

**Part:** IV — Advanced Detection Patterns  
**Type:** Reference

**Why this exists:** Google SecOps provides curated detections — pre-built rules from Google's security team. Understanding them helps you avoid duplicating effort and know when to use exclusions.

**What it is:** Curated detections are Google-authored YARA-L rules covering common threats. Rule exclusions let you suppress specific detections without disabling the entire rule.

**How to use it:** Review curated detections for your industry. Enable relevant ones. Use exclusions to suppress false positives from known-good activity.

**What can go wrong:** Curated detections may not match your environment. Over-excluding can hide real attacks. Under-excluding creates alert fatigue.

---

## 28.1 What Are Curated Detections?

Curated detections are pre-built YARA-L rules provided by Google's security researchers. They cover:

- Common attack patterns (brute force, lateral movement, exfiltration)
- Known-bad indicators (malicious IPs, domains, hashes)
- Misconfigurations (public buckets, overly permissive IAM)

**Skepticism:** Curated detections are generic — they may not match your specific environment. Test before enabling in production.

---

## 28.2 Reviewing Curated Detections

| Review Step | What to Check |
|-------------|---------------|
| Rule logic | Does it match your environment? |
| Thresholds | Are they appropriate for your volume? |
| Field mappings | Do UDM fields match your parsers? |
| Severity | Is it appropriate for your risk tolerance? |

**Skepticism:** Curated detections are a starting point, not a final answer. Always validate against your data.

---

## 28.3 Rule Exclusions

Rule exclusions let you suppress specific detections without disabling the entire rule. Exclusions are configured in the Google SecOps Rules Editor, not in YARA-L rule syntax. When you exclude a detection, matching events are still evaluated by the rule but do not produce alerts.

**How to use rule exclusions:**

1. Open your rule in the Rules Editor
2. Click "Add exclusion" or "Exclusion"
3. Specify which fields and values should be excluded from triggering alerts
4. Save the exclusion

**Example scenario:** Your rule detects login failures from any IP, but you want to exclude known-good service accounts:

```yaral
rule Learn_BruteForce_WithExclusion {
  meta:
    author = "Detection Lab"
    description = "Detect brute force attempts, excluding known service accounts"
    severity = "MEDIUM"

  events:
    $e.metadata.event_type = "USER_LOGIN"
    $e.security_result.action = "FAIL"
    $user = $e.target.user.userid
    $user != ""

  match:
    $user, $e.principal.ip over 10m

  outcome:
    $failures = count_distinct($e.metadata.id)

  condition:
    $failures >= 5
}
```

**Exclusion configuration (in Rules Editor UI):**

| Field | Value | Purpose |
|-------|-------|---------|
| Field | `target.user.userid` | The field to match against |
| Operator | `in` | Match if value is in list |
| Values | `svc-account-1, svc-account-2, svc-account-3` | Known-good service accounts |

**Skepticism:** Exclusions are a blunt instrument. Document why each exclusion exists. Review exclusions regularly — they can become outdated and hide real attacks.

**Reference lists vs rule exclusions:** Use reference lists (`%list`) for dynamic, frequently-changing allow/deny lists evaluated at rule evaluation time. Use rule exclusions for stable, infrequently-changing exclusions managed in the UI.

---

## 28.4 Exclusion Best Practices

| Practice | Reason |
|----------|--------|
| Document why | Future editors need context |
| Review regularly | Exclusions can become outdated |
| Scope narrowly | Don't exclude more than necessary |
| Test after changes | Ensure exclusion doesn't hide real attacks |

---

# Chapter 29 — Tuning and False Positives

**Part:** IV — Advanced Detection Patterns  
**Type:** Procedure

**Why this exists:** A detection that fires too often is ignored. A detection that never fires is useless. Tuning balances sensitivity with specificity.

**What it is:** False-positive tuning, allowlists, threshold adjustment, testing with YARA-L Rule Editor test, validating ATT&CK mappings.

**How to use it:** Test each detection against known-bad and known-good data. Tune thresholds based on your environment's baseline. Document false positives and adjust.

**What can go wrong:** Untuned detections create alert fatigue. Untested detections fail in production. Undocumented detections become orphaned when the author leaves.

---

## 29.1 False-Positive Tuning

| Technique | When to Use | Example |
|-----------|-------------|---------|
| Allowlist | Known-good IPs, users, hosts | Exclude `10.0.1.10` (admin workstation) |
| Threshold adjustment | Reduce noise from normal activity | Raise threshold from 3 to 5 failures |
| Time window | Account for normal burstiness | Expand from 5m to 15m window |
| Additional field | Require more specific conditions | Add `ImageFileName=powershell.exe` |

**Skepticism:** Each tuning adjustment reduces false positives but may also reduce true positives. Balance carefully.

---

## 29.2 Testing a Rule Draft

**Why this exists:** A rule that compiles but doesn't match any events is useless. A rule that matches too many events creates alert fatigue. Testing before release catches both problems.

**What it is:** Testing a YARA-L rule against actual or synthetic records to verify it fires when expected and stays silent when it shouldn't.

**How to use it:** There are two ways to test a YARA-L rule:

**1. Rule Editor Test (recommended for development)**
Open your rule in the Rules Editor, click "Test", and provide a sample event or time range. The editor compiles and runs the rule against your data and shows whether it fires, what outcome values are produced, and any compilation errors.

**2. Run against historical data (for release readiness)**
Use "Run rule against historical data" to test the rule over a past time window. This validates the rule against real historical data before enabling it for live detection.

**3. Retrohunt (for existing rules)**
Use Retrohunt to run an existing rule over historical data to find past incidents that the rule would have caught.

**Skepticism:** Testing against invented records verifies syntax and basic logic, but does not guarantee the rule will fire on real production data. Always verify with real data before enabling for live detection.

---

## 29.3 Testing with Rule Editor

**Why this exists:** The Rules Editor test interface lets you validate rule syntax and logic without deploying to production.

**What it is:** A built-in test interface in the Rules Editor that runs your rule against selected events and shows match results, outcome values, and any compilation errors.

**How to use it:**

1. Open your rule in the Rules Editor
2. Click "Test" 
3. Provide sample event data or select a time range
4. Run the test and inspect results
5. Check that outcomes return expected values

```yaral
rule Learn_BruteForce_Test {
  meta:
    author = "Detection Lab"
    description = "Test brute force detection with 5 failures"
    severity = "MEDIUM"

  events:
    $e.metadata.event_type = "USER_LOGIN"
    $e.security_result.action = "FAIL"
    $user = $e.target.user.userid
    $ip = $e.principal.ip
    $user != ""
    $ip != ""

  match:
    $user, $ip over 10m

  outcome:
    $failures = count_distinct($e.metadata.id)

  condition:
    $failures >= 5
}
```

**Expected output:** The rule fires when 5 or more distinct failure events occur from the same account/IP within 10 minutes.

**Skepticism:** Testing in the editor uses invented or selected records. A rule that passes test may still miss events or fire on unexpected data in production. Always verify with historical data before enabling.

---

## 29.4 Testing with Historical Data

**Why this exists:** Testing against historical data validates that the rule works on real production data, not just invented examples.

**What it is:** Running a rule against historical data over a selected time window to verify it produces expected detections without excessive false positives.

**How to use it:**

1. Save your rule in the Rules Editor
2. Click "Run rule against historical data"
3. Select a time range (e.g., last 7 days)
4. Review the detections produced
5. Compare against expected results

**Skepticism:** Historical testing shows what the rule *would* have caught, not what it *will* catch. Future data may differ from historical patterns.

---

  "@timestamp=2026-09-23T10:01:00Z, metadata.event_type=USER_LOGIN, security_result.action=FAIL, target.user.userid=admin, principal.ip=10.0.1.10",
  "@timestamp=2026-09-23T10:01:30Z, metadata.event_type=USER_LOGIN, security_result.action=FAIL, target.user.userid=admin, principal.ip=10.0.1.10",
  "@timestamp=2026-09-23T10:02:00Z, metadata.event_type=USER_LOGIN, security_result.action=FAIL, target.user.userid=admin, principal.ip=10.0.1.10"
])
```

**Expected output:** Detection fires — 5 failures from one account/IP in 10 minutes.

---

## 29.3 Validating ATT&CK Mappings

| ATT&CK Technique | YARA-L Detection | Validation |
|-----------------|---------------|------------|
| T1110 Brute Force | `match: $user, $ip over 10m` + `#fail >= 5` | Test with 5+ failures from one IP |
| T1059 PowerShell | `re.regex($cmd, "(?i)-enc\s+\w+")` | Test with encoded PowerShell |
| T1071 Standard Web Protocol | `re.regex($url, "https?://.*")` + external IP | Test with external HTTPS connections |

**Skepticism:** ATT&CK mappings are guidelines, not guarantees. A technique mapping doesn't mean your detection catches all variants of that technique.

---

## 29.4 Detection Quality Checklist

- [ ] Tested with YARA-L Rule Editor test against known-bad data
- [ ] Tested against known-good data (no false positives)
- [ ] Threshold tuned to environment baseline
- [ ] ATT&CK mapping documented
- [ ] Owner assigned
- [ ] Review schedule established
- [ ] Suppression/throttling configured
- [ ] Alert action configured (email, webhook, etc.)

---

# Chapter 30 — After-Detection Response

**Part:** IV — Advanced Detection Patterns  
**Type:** Procedure

**Why this exists:** A detection that fires is only the beginning. What happens next — alert triage, investigation, response — determines whether the detection provides value.

**What it is:** Alert state, case creation, SOAR playbooks, webhooks, incident response integration.

**How to use it:** When a rule fires, investigate the alert, create a case if needed, and trigger automated response where appropriate.

**What can go wrong:** Alerts without response are noise. Slow response allows attacks to succeed. Poor documentation means lessons aren't learned.

---

## 30.1 Alert State Lifecycle

| State | Meaning | Next Action |
|-------|---------|-------------|
| New | Just fired, not yet reviewed | Triage and investigate |
| In Progress | Analyst is investigating | Continue investigation or resolve |
| Resolved | Investigation complete | Document findings |
| Closed | False positive or resolved incident | Archive for reference |
| Reopened | New evidence found | Re-investigate |

**Skepticism:** Alert state changes should be documented. An alert resolved without documentation loses its investigative value.

---

## 30.2 Case Creation

When an alert requires investigation, create a case with:

- Alert details (rule name, severity, time, source)
- Affected entities (user, host, IP)
- Investigation steps and findings
- Resolution and lessons learned

**Skepticism:** Cases without documentation are useless for future reference. Always document what you found and what you did.

---

## 30.3 SOAR Playbooks

SOAR (Security Orchestration, Automation, and Response) playbooks automate common response actions:

| Playbook | Trigger | Actions |
|----------|---------|---------|
| Brute Force | Failed login alert | Disable account, block IP, notify admin |
| Malware Detection | Malware alert | Isolate host, collect forensics, block hash |
| Phishing | Phishing email alert | Block sender, delete email, warn users |

**Skepticism:** SOAR playbooks require integration setup and testing. Don't automate destructive actions without manual approval.

---

## 30.4 Webhooks

Webhooks send alert data to external systems:

```yaral
rule Learn_WebhookAlert {
  meta:
    author = "Detection Lab"
    description = "Send alert to SOAR via webhook"
    severity = "HIGH"

  events:
    $e.metadata.event_type = "USER_LOGIN"
    $e.security_result.action = "FAIL"
    $user = $e.target.user.userid
    $user != ""

  match:
    $user over 10m

  outcome:
    $failures = count_distinct($e.metadata.id)

  condition:
    $failures >= 5
}
```

**Skepticism:** Webhooks require endpoint configuration and authentication. Test delivery before relying on them.

---

# Chapter 31 — Parsers and UDM Mapping

**Part:** I — Foundations  
**Type:** Procedure

**Why this exists:** You can't write YARA-L rules against data that hasn't been parsed into UDM fields. Understanding how parsers work helps you choose the right fields and troubleshoot missing data.

**What it is:** Parser structure, UDM mapping, timestamp handling, field naming conventions, testing parsers against sample data.

**How to use it:** When a field is missing from your rule results, check whether it exists in the raw event and whether the parser extracts it.

**What can go wrong:** Fields not extracted by the parser are unavailable at rule time. Timestamps in the wrong format break time-based rules. Case-sensitive field names cause missed matches.

---

## 31.1 One Raw Log Line to UDM

**Raw Log (Google Cloud Audit):**
```json
{
  "protoPayload": {
    "serviceName": "storage.googleapis.com",
    "methodName": "storage.objects.create",
    "authenticationInfo": {
      "principalEmail": "user@example.com"
    },
    "resourceName": "projects/_/buckets/my-bucket/objects/file.txt",
    "status": {}
  },
  "receiveTimestamp": "2026-09-23T10:15:22Z"
}
```

**UDM Mapping:**
| UDM Field | Source | Example Value |
|-----------|--------|---------------|
| `metadata.event_type` | `methodName` | `STORAGE_OBJECTS_CREATE` |
| `target.resource.name` | `resourceName` | `projects/_/buckets/my-bucket/objects/file.txt` |
| `principal.user.email_addresses` | `authenticationInfo.principalEmail` | `user@example.com` |
| `security_result.action` | `status` | `ALLOW` |
| `metadata.event_timestamp` | `receiveTimestamp` | `2026-09-23T10:15:22Z` |

**Skepticism:** Parser mappings vary by log source and parser version. Always verify against your actual events.

---

## 31.2 Testing Parser Mappings

```yaral
rule Learn_ParserTest {
  meta:
    author = "Detection Lab"
    description = "Test parser field extraction"
    severity = "INFO"

  events:
    $e.metadata.event_type = "STORAGE_OBJECTS_CREATE"
    $e.target.resource.name = $path
    $path != ""

  match:
    $path

  outcome:
    $count = count_distinct($e.metadata.id)

  condition:
    #e >= 1
}
```

**Skepticism:** If the rule returns zero results, check whether the parser extracts `target.resource.name` correctly. Use Search to inspect actual UDM fields.

---

# Chapter 32 — Entity Context (Worked Example)

**Part:** IV — Advanced Detection Patterns  
**Type:** Procedure

**Why this exists:** Raw events often lack context — is this IP known-bad? Is this user on the watchlist? Is this host a critical asset? Entity context adds that information.

**What it is:** Reference lists, data tables, entity context, and how to use them in detections.

**How to use it:** Create a reference list of known-bad IPs. Use `in %list` to check event fields against it. Create data tables for entity context (asset criticality, user risk scores).

**What can go wrong:** Reference lists become stale. Entity context can be wrong (hostname reused by different machine). Always verify before acting.

---

## 32.1 Reference Lists

```yaral
rule Learn_DenylistIPs {
  meta:
    author = "Detection Lab"
    description = "Flag connections to known-bad IPs"
    severity = "HIGH"

  events:
    $e.metadata.event_type = "NETWORK_CONNECTION"
    $e.principal.ip != ""
    $e.principal.ip in %denylist_ips

  match:
    $e.principal.ip over 10m

  outcome:
    $hit_ips = array_distinct($e.principal.ip)

  condition:
    $e
}
```

**Skepticism:** Reference lists require maintenance. Add new bad IPs, remove false positives, remove obsolete entries.

---

## 32.2 Data Tables for Entity Context

```
| userid | hostname | criticality | owner |
|--------|----------|-------------|-------|
| admin | app-01 | critical | alice |
| devops | app-02 | high | bob |
| jdoe | wkstn-05 | medium | charlie |
```

```yaral
rule Learn_AssetContext {
  meta:
    author = "Detection Lab"
    description = "Detect activity on critical assets"
    severity = "MEDIUM"

  events:
    $e.metadata.event_type = "NETWORK_CONNECTION"
    $e.principal.hostname = $host
    $host != ""

  match:
    $host over 10m

  outcome:
    $destinations = array_distinct($e.target.ip)

  condition:
    $e
}
```

**Skepticism:** Data tables require maintenance. Hostnames can be reused by different machines. Verify asset identifier stability.

---

## 32.3 Entity Risk Scoring

Combine multiple signals into a risk score:

```yaral
rule Learn_EntityRisk {
  meta:
    author = "Detection Lab"
    description = "Calculate entity risk score"
    severity = "INFO"

  events:
    $e.metadata.event_type = "USER_LOGIN"
    $e.security_result.action = "FAIL"
    $user = $e.target.user.userid
    $user != ""

  match:
    $user over 10m

  outcome:
    $failures = count_distinct($e.metadata.id)
    $risk_score = if($failures >= 10, 80, if($failures >= 5, 50, 20))

  condition:
    $failures >= 3
}
```

**Skepticism:** Risk scores are relative — calibrate them to your environment. A score of 80 may be critical in one environment and normal in another.

---

# Chapter 33 — AI-Assisted Authoring

**Part:** VII — Reference and Practice  
**Type:** Reference

**Why this exists:** AI can help draft detection rules faster, but AI-generated rules need verification. Understanding how to use AI effectively — and when to trust it — improves detection quality.

**What it is:** Using AI for rule drafting, with a validation checklist.

**How to use it:** Ask AI to draft a rule, then verify every section against official documentation. Test with YARA-L Rule Editor test before deploying.

**What can go wrong:** AI can hallucinate function names, sections, or syntax. AI-generated rules may not match your environment. Always verify.

---

## 33.1 AI Drafting Checklist

| Check | What to Verify |
|-------|---------------|
| Rule sections | `meta`, `events`, `match`, `outcome`, `condition`, `options` present |
| Section order | `meta` first, then `events`, then `match`, then `outcome`, then `condition`, then `options` |
| Field names | UDM fields match your parser's schema |
| Placeholder binding | Every `$name` assigned before use |
| Condition logic | Correct event roles and counts |
| Options | `suppression_window` appropriate for detection frequency |

**Skepticism:** AI can hallucinate — it may invent functions, sections, or syntax that don't exist. Always verify against official documentation.

---

## 33.2 AI Prompt Template

```
Write a YARA-L 2.0 detection rule for [detection description].

Requirements:
- Use UDM field names from Google SecOps documentation
- Include meta, events, match, outcome, condition sections
- Add appropriate suppression options
- Include severity and description
- Test with YARA-L Rule Editor test example
```

**Skepticism:** AI prompts produce generic rules. Adapt to your environment's field names, event types, and thresholds.

---

## 33.3 Validating AI-Generated Rules

1. Copy the AI-generated rule into Rules Editor
2. Check for syntax errors
3. Test with YARA-L Rule Editor test synthetic data
4. Test against known-good data (no false positives)
5. Verify field names against your parser schema
6. Adjust thresholds based on your environment

**Skepticism:** AI-generated rules are a starting point, not a final answer. Always validate against your data.

---

## Chapter 34 — Cross-Platform Detection Scenarios

**Part:** VII — Reference and Practice  
**Type:** Reference

**Why this exists:** The same detection logic can be written in YARA-L, CQL, and SPL. This chapter shows all ten detection patterns side-by-side so you can translate between platforms and understand which tool is best for each scenario.

**What it is:** Ten detection scenarios (allowlist/denylist, IOC matching, time-series charts, threshold/burst, sequence/correlation, baseline/anomaly, geolocation, process lineage, lateral movement, data exfiltration) written in all three query languages against the same sample events.

**How to use it:** Read the scenario, understand the question, then see how each platform expresses it. Use this as a reference when translating detections between platforms.

**What can go wrong:** Each platform has different syntax, function names, and limitations. A direct line-by-line translation may not work — you must adapt to each platform's capabilities and limitations.

---

### Pattern 1 — Allowlist / Denylist Filtering

**Question:** Block known-bad IPs and allow known-good service accounts.

| Platform | Query |
|----------|-------|
| **YARA-L** | `re.capture(...)` + `not($ip in %denylist)` |
| **CQL** | `match(file="denylist.csv", column="ip", field=src_ip, strict=false)` + `not(field=*)` for allowlist |
| **SPL** | `| lookup denylist.csv ip AS src_ip OUTPUT threat_type \| where isnull(threat_type)` |

---

### Pattern 2 — IOC Matching (Threat Intelligence)

**Question:** Match event fields against threat-intel indicators (IPs, domains, file hashes).

| Platform | Query |
|----------|-------|
| **YARA-L** | `$e.target.ip in %threat_intel_ips` |
| **CQL** | `match(file="ioc_feed.csv", column="indicator", field=RemoteAddressIP4, include=["threat_type"], strict=false)` |
| **SPL** | `| lookup ioc_feed.csv indicator AS dest_ip OUTPUT threat_type \| where isnull(threat_type) == false` |

---

### Pattern 3 — Time Series Graphs & Charts

**Question:** Plot event counts over time buckets.

| Platform | Query |
|----------|-------|
| **YARA-L** | `match: $user by 5m` + `outcome: $failures = count_distinct(metadata.id)` |
| **CQL** | `timeChart(span=5m, function=count(), series=User, timezone=UTC)` |
| **SPL** | `bin _time span=5m \| stats count() AS failures BY _time, user` |

---

### Pattern 4 — Threshold / Burst Detection

**Question:** Fire when N events occur within a time window, grouped by a key.

| Platform | Query |
|----------|-------|
| **YARA-L** | `match: $user over 10m` + `condition: $failures >= 5` |
| **CQL** | `groupBy([User], function=[count(as=failures)], limit=10000) \| failures >= 5` |
| **SPL** | `stats count() AS failures BY user \| where failures >= 5` |

---

### Pattern 5 — Sequence / Correlation (A → B)

**Question:** Detect event A followed by event B within a time window, linked by a shared key.

| Platform | Query |
|----------|-------|
| **YARA-L** | Separate event roles (`$write`, `$grant`) + `match: $bucket_path over 30m after $write` |
| **CQL** | `defineTable()` + `match(table=...)` with timestamp comparison |
| **SPL** | `transaction bucket_path maxspan=30m startswith="..." endswith="..."` |

---

### Pattern 6 — Baseline / Anomaly Detection

**Question:** Compare current activity to historical baseline.

| Platform | Query |
|----------|-------|
| **YARA-L** | `metrics.*` functions (e.g., `metrics.auth_attempts_success`) in Search |
| **CQL** | `timeChart()` + `streamstats` + `eventstats` |
| **SPL** | `eventstats avg(hourly_count) AS baseline_avg BY user \| where hourly_count > (baseline_avg * 2)` |

---

### Pattern 7 — Geolocation & IP Intelligence

**Question:** Flag connections from unexpected countries or networks.

| Platform | Query |
|----------|-------|
| **YARA-L** | `net.ip_in_range_cidr($e.principal.ip, "10.0.0.0/8")` + reference list |
| **CQL** | `ipLocation(RemoteAddressIP4)` + `not(cidr(...))` |
| **SPL** | `lookup geo_ips.csv ip AS dest_ip OUTPUT country, asn` + `cidrmatch()` |

---

### Pattern 8 — Process Lineage (Parent-Child)

**Question:** Trace a process tree: parent launched child.

| Platform | Query |
|----------|-------|
| **YARA-L** | Separate event roles (`$parent`, `$child`) linked by PID over time window |
| **CQL** | `selfJoinFilter(field=ProcessId, where=[...])` |
| **SPL** | `autoregress process_name AS parent_name \| where parent_pid = ProcessId` |

---

### Pattern 9 — Lateral Movement

**Question:** Detect account authenticating to unusual host.

| Platform | Query |
|----------|-------|
| **YARA-L** | `not($host in %user_baseline_hosts[$user])` per-user reference list |
| **CQL** | `defineTable(name="user_host_baseline", ...)` + `match()` |
| **SPL** | `stats values(dest) AS hosts BY user` + `lookup user_host_baseline.csv` |

---

### Pattern 10 — Data Exfiltration

**Question:** Detect large outbound data transfers.

| Platform | Query |
|----------|-------|
| **YARA-L** | `outcome: $outbound_bytes = sum($e.network.sent_bytes)` + threshold condition |
| **CQL** | `timeChart(span=1h, function=sum(BytesOut), series=User) \| sum > (baseline_avg * 5)` |
| **SPL** | `stats sum(bytes_out) AS total_out BY user \| where total_out > 10000000` |

---

## File Inventory

| File | Purpose |
|------|---------|
| `README.md` | Overview, contents by Part + Type, prerequisites, related resources, sister repos |
| `YARA-L.md` | Complete 34-chapter YARA-L 2.0 guide including detection patterns, MITRE ATT&CK mapping, glossary, cross-platform scenarios, and reference tables |
