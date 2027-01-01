# Reliable collection: bookmarks, queue durability, throughput, HA and capacity

**Chapter 18 · Further study 18.08**

[Main book](collection-complete.md) · [← File input](file-log-collection.md) · [Next → End-to-end validation](collection-validation.md)

> Read [17.09 Event channel retention](../../logging/docs/channel-retention-lab.md). Quantitative examples are estimates, not production defaults. Lab only; live test pending.

## 1. Each buffer protects a different failure stage

```mermaid
flowchart TD
    S["Source EVTX / file retention"] --> R["Reader"]
    R --> B["Bookmark / byte offset"]
    R --> P["Processor / in-memory batch"]
    P --> Q["Persistent exporter queue if enabled"]
    Q --> N["Network transport"]
    N --> G["Gateway receiver"]
    G --> H["Gateway queue / exporter"]
    H --> I["Destination index/storage"]
    S -.->|May overwrite unread data| X["Irrecoverable from this source"]
    P -.->|Process crash| X
    Q -.->|Disk full / retry expired| X
    I -.->|Reject / retention / parser failure| Y["Destination missing"]
```

Bookmarks tell where to read; queue contains records already read and submitted to that queue. Neither ensures complete history alone. The exact point persisted and where acknowledgment occurs depends on implementation. Persistent queue cannot restore an in-memory batch lost before enqueuing. Temporary failure may retry with backoff, but permanent errors (bad payload, authorization), maximum elapsed time or disk exhaustion may drop. Retries can repeat events at receiver when remote accepted but reply lost. At-least-once delivery is a design goal with duplicates, not a blanket product guarantee; at-most-once can lose records; exactly-once requires coordinated transactional semantics and cannot be inferred from TCP.

| Failure | Which layer may recover | Evidence |
|---|---|---|
| Reader cannot open Security | Source only while retained | source query/access errors, oldest event |
| Source rotates before read | independent archive if exists | lost interval, archived copy |
| WEC unavailable | source forwarding can resume while history retained | per-source runtime, middle marker |
| Agent crashes after reading | saved bookmark and durable queue, depending on commit ordering | before/during/after marker |
| Gateway downstream unavailable | gateway queue until capacity/retry limit | queue occupancy, rejected records |
| Receiver accepts but ACK lost | resend possible | duplicate original record identity |
| Destination parser rejects | raw quarantine/replay only if implemented | raw rejected/error count |

Backpressure [downstream congestion slows or refuses upstream] can move the backlog toward source. Monitor every finite boundary. No one queue protects all hops.

## 2. Size using peak load and interruption budget

For 300 sources with sustained selected average 35 EPS each, total 10,500 EPS. Suppose representative serialized raw size 1,400 bytes/event (measure actual provider/format). This is 14.7 MB/s, 117.6 Mbit/s before protocol/compression. Daily 1.27008 TB raw decimal. A 30-minute downstream outage produces 18.9 million events, 26.46 GB payload. With 1.5 reserve, 39.69 GB estimate before storage overhead, index/WAL amplification and other consumers. WEC and local sources have separate retention budgets; do not size based on aggregate and apply to each endpoint.

| Formula | Example |
|---|---|
| Arrival rate A | 10,500 events/s |
| Bytes per second | A × measured average byte size |
| Outage backlog | A × outage seconds |
| Catch-up rate | Sustainable consumer rate C minus continuing A |
| Catch-up time | backlog / (C−A); if C≤A cannot drain |
| Source retained window | outage + catch-up + margin, under peak volume |

If consumer can sustainably handle 15,000 EPS while 10,500 arrive, net drain = 4,500 EPS; 18.9 million / 4,500 = 4,200 seconds (70 min), so retention should cover outage plus 70 min and headroom. Burst and reconnect storm can reduce throughput, CPU/rendering overhead, disk IOPS, memory and network saturation. Queue sizing in requests/batches ≠ EPS; if 100 events/request on average, 18.9m events roughly 189k requests, but batch size varies; inspect actual sizer and queue capacity instead of treating queue_size as records. Measure disk bytes consumed including queue metadata and free space. Do not configure unlimited retry without bounded storage and alerting. Separate OS disk, source log and queue storage where appropriate with capacity owners.

## 3. High availability and distribution

```mermaid
flowchart TD
    A["Site A sources"] --> C1["WEC-A"]
    B["Site B sources"] --> C2["WEC-B"]
    C1 --> G1["Gateway A"]
    C2 --> G2["Gateway B"]
    A -.->|Optional explicit second route| C2
    G1 --> D["Destination"]
    G2 --> D
    D --> M["Reconcile original source keys + duplicate/loss metrics"]
```

Separate computer groups/GPO by site or workload; each collector owns state and destination channel. Nailing a virtual IP in front of two WEC services does not magically share subscription bookmarks or machine authentication; assess supported deployment, SPN/cert identity, state and failure behavior. Two subscriptions may deliberately forward same data independently; downstream deduplication is then necessary, bandwidth and size double. Source initiates to each configured manager, not automatic active/passive on a list without validated policy semantics. Moving sources can change initial position/replay; document cutover. Gateways can be load-balanced only with correct protocol, TLS/auth, health and capacity; local queues/bookmarks do not automatically replicate. If a gateway is lost its local queue can be lost; redundant network alone doesn't protect state.

## 4. Controlled outage exercise (only isolated lab)

Use 18.06 local pair and Application 901 events. Save actual prior configs and state; start both. Record UTC and a unique run ID. Send marker A, confirm local and gateway. Stop only foreground gateway; leave source reader running, send marker B; verify source event and agent reports export retry/queue. Keep interruption 30–60 seconds (well inside sample retry/retention). Restart gateway, wait recovery, create C. Compare all three distinct records. Do not simulate production failure by disabling Security log, firewall, TLS verification or deleting bookmarks.

```powershell
# On lab source, eventcreate provider HB-WEF-Lab as in 18.03:
$run = [guid]::NewGuid().ToString('N')
# Generate at each step only, not all at once:
eventcreate.exe /L APPLICATION /SO HB-WEF-Lab /T INFORMATION /ID 901 /D "HB-WEF-$run-before"
# Stop only test gateway in its own foreground console, then:
# eventcreate.exe /L APPLICATION /SO HB-WEF-Lab /T INFORMATION /ID 901 /D "HB-WEF-$run-during"
# Restart gateway, allow drain, then:
# eventcreate.exe /L APPLICATION /SO HB-WEF-Lab /T INFORMATION /ID 901 /D "HB-WEF-$run-after"
```

Also test reader restart with same state directory separately. Repeat only one change, observe possible replay or gap. Do not remove state to test restart; use fresh lab for first-start behavior. WEF lab can disable exact test subscription temporarily only if testing subscription change (may change bookmark); prefer controlled isolated network/collector outage and record differences. If marker B missing after drain, identify where it disappeared. Query sample 18.09. On collector channel inspect retained oldest UTC, runtime and free disk. On pipeline inspect queue size/capacity, enqueue failures, retry failures, receiver accepted/refused, exporter sent/failed and parser rejected. Exact metric names/labels vary by distribution/version: inspect emitted internal telemetry, not assume counters indicate record versus request counts. Track per-instance restart/reset for monotonic counters.

## 5. Operational indicators and alert conditions

| Indicator | Scope and interpretation |
|---|---|
| Source heartbeat / last activity | Distinguish no new records from reader failure; source activity isn't a synthetic heartbeat unless designed |
| Queue utilization & slope | Rising while output below input suggests backlog; alert before disk full |
| Source retention remaining | Oldest available record age compared with reader lag |
| End-to-end delay | Receipt UTC minus original event UTC; time precision/clock skew |
| Rejected events | Nonretryable parser, authorization, schema; inspect reasons |
| Duplicate rate | Extra copies per stable source key; expected deliberate redundancy separate |
| CPU, memory, IO, connections | Use same workload/interval and service PID, not one random snapshot |
| Coverage by role | Expected host/channel list compared with last matching data and membership |

Use [18.09 validation](collection-validation.md) to reconcile source/collector/receiver and [16 tools](../../tools/docs/diagnostic-operations.md) to measure performance. Restore only own lab config after testing. Report "not tested", "late", "missing after deadline", "duplicate", "unknown due to truncated query" distinctly.

References: [WEF performance](https://learn.microsoft.com/en-us/troubleshoot/windows-server/admin-development/configure-eventlog-forwarding-performance) · [Collector resiliency](https://opentelemetry.io/docs/collector/resiliency/) · [Export queue](https://github.com/open-telemetry/opentelemetry-collector/tree/main/exporter/exporterhelper).
