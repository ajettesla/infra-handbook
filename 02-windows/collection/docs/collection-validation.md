# Validate Windows collection end to end: raw XML, parsing, latency and coverage

**Chapter 18 · Further study 18.09**

[Main book](collection-complete.md) · [← Reliability](collection-reliability.md) · [Next → Host and domain protection](../../security/docs/security-complete.md)

> On-premises collection and generic SIEM acceptance. Live validation pending. Review [17.10 missing-event troubleshooting](../../logging/docs/logging-investigation.md) and [17.07 correlation](../../logging/docs/event-field-correlation.md).

## 1. One known event, many copies

```mermaid
flowchart TD
    A["Source operation, known marker"] --> B["Original source XML"]
    B --> C["WEC record or direct agent input"]
    C --> D["Agent exporter, queue / protocol"]
    D --> E["Receiver raw record"]
    E --> F["Parser: normalized typed fields"]
    F --> G["Search / detection"]
    B --> R["Compare origin, ID, version, time, marker"]
    C --> R
    E --> R
    F --> R
    R --> H["Observed / missing / duplicate / late / unverified"]
```

At source confirm the record first. Verify provider, channel, event ID, version, original Computer, event UTC and relevant fields. WEC local record number may differ. Parser may discard header or rendering information. Never assume two copies byte-identical; XML whitespace, locale, transport envelopes and rendered descriptions can differ. A raw hash proves same bytes, not same logical event across reserialization. A source record ID is channel-specific and can reset/reappear after clear/reinstall; stable dedup key needs source host identity, original channel, provider/ID, source record number where preserved, epoch and timestamp or payload. For controlled lab the unique run marker is primary key. Do not deduplicate unrelated records solely on timestamp, user or ID.

| Field | Original meaning | Destination check |
|---|---|---|
| Computer | Machine originating event | Distinct from gateway/agent host |
| Provider+ID+Version | Event definition | Avoid treating Security ID 1 as Sysmon ID 1 |
| TimeCreated/SystemTime | Source event UTC | Parsed event time ≠ receiver time |
| EventRecordID | Record identifier in scoped original context | Collector may assign own ID |
| SubjectUserSid / TargetUserSid | Acting and affected identities, schema-specific | Preserve different roles |
| NewProcessId / ProcessGuid | Process identifiers in respective provider | Version-aware, hex vs decimal |
| LogonType / Status | Numeric event-specific values | Type mapping, failure reason not severity |

## 2. Lab marker acceptance with PowerShell

Use [18.03](wef-subscriptions.md) positives/negative or [18.08](collection-reliability.md) before/during/after. Run [Get-CollectionMarkerEvidence.ps1](../scripts/Get-CollectionMarkerEvidence.ps1) separately on CL01 and WEC01 using same run ID, adequate lookback, and protected evidence directory. Does not create markers, configure anything, use remote access or return raw messages. It filters exact provider and IDs with bounded XPath; then searches only known synthetic markers in XML. Only run on approved lab.
```powershell
# On CL01 after creating markers in 18.03 (execute from collection directory):
$source = .\scripts\Get-CollectionMarkerEvidence.ps1 -RunId $run -LogName Application -Minutes 30
$source | Select QueryComputer,QueryChannel,RunId,Status,CandidateCount
$source.Matches | Format-Table -AutoSize
$source.Counts
# On WEC01 after delivery:
$run = Read-Host 'Exact source run ID'
$collector = .\scripts\Get-CollectionMarkerEvidence.ps1 -RunId $run -LogName ForwardedEvents -Minutes 30
$collector.Counts
# Optional caller writes to approved restricted path:
# $collector | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $approvedPath -Encoding UTF8
```

Script returns QueryUTC (observation time), not receipt timestamp; actual source/collector event UTC often same original timestamp. Time filter relative to local query clock and excludes future-dated events; check clock skew separately. Status OK = not truncated, marker matches observed; Truncated = cap exceeded, counts are lower bounds; NoMarker = matching provider candidates but none match run; NoCandidates = no matching events for query; QueryFailed = error, never absence proof. Record statuses for both queries. If cap exceeded, narrow lookback securely; no broad raw export. Script intentionally supports two channels and test suffixes only, not arbitrary production query. If other subscriptions send same event, duplicates are informative.

Transfer only bounded metadata through approved route to analysis workstation. Compare counts after deadline:

| Case | Source expected | Collector expected |
|---|---|---|
| Positive 901 | one | one |
| Negative 902 not in selector | one | zero where only scoped subscription active |
| Before, during, after outage | one each | one each after drain if recovery succeeds |
| Marker repeated | compare actual source count | copies beyond expected suggest duplication |
| Query failed/truncated | unknown coverage | no conclusion until fixed |

If target marker never appears, prove boundary: source generation → allowed subscription → local reader identity → source plugin → Wecsvc runtime → ForwardedEvents retained → agent → receiver → parser. If marker appears twice, compare source/collector route, replay, config history. If after deadline missing, label as missing after deadline, not permanent until recoverability checked.

## 3. Parser design and field tests

A collector transports records; parser turns original XML/JSON/text into fields and types. A forwarder may parse XML into structured data first; destination can then parse again and normalize to its own schema. Validate input format selected in destination parser. A syslog wrapper around XML must preserve payload boundaries. A raw sample may be retained separately from normalized fields; verify actual retention policies.

```xml
<Event xmlns="http://schemas.microsoft.com/win/2004/08/events/event">
  <System>
    <Provider Name="Microsoft-Windows-Security-Auditing"/>
    <EventID>4722</EventID>
    <Version>0</Version>
    <TimeCreated SystemTime="2026-12-31T10:00:00.0000000Z"/>
    <EventRecordID>421</EventRecordID>
    <Channel>Security</Channel>
    <Computer>dc01.lab.example</Computer>
  </System>
  <EventData>
    <Data Name="TargetUserName">Priya</Data>
    <Data Name="TargetSid">S-1-5-21-111-222-333-1105</Data>
    <Data Name="SubjectUserName">LabOperator</Data>
    <Data Name="SubjectUserSid">S-1-5-21-111-222-333-1107</Data>
    <Data Name="SubjectLogonId">0x12345</Data>
  </EventData>
</Event>
```

Illustrative incomplete sanitized XML (not a full real 4722 schema). Parser should select namespace-aware names, not field index. The actor is LabOperator and affected account Priya. If both names map into principal, detection correlation may assign action to wrong account. Preserve raw SID and values, record if field absent vs empty vs unknown. XML entities should decode safely; avoid unsafe external entity processing in custom parsers. New event versions can add/remove or reshape properties.

Test matrix before change: same event different version, missing optional field, Unicode account/path, IPv6/IPv4 and "-" values, hexadecimal ID, repeated named data, UserData instead of EventData, no rendered message, long command line, reordered fields, wrong provider same ID, duplicate/replay, older UTC timestamp. Keep positive and negative rules, compare per-field mapping and dropped/rejected data counts. Do not generate attack traffic just to test parser.

## 4. Destination-independent timing

```mermaid
sequenceDiagram
    participant S as Source event UTC t0
    participant W as WEC arrival t1 if measured
    participant A as Agent read/export t2
    participant D as Destination ingestion t3
    participant P as Parser/search visible t4
    S->>W: Subscription delivery
    W->>A: Reader selection
    A->>D: Queue and transport
    D->>P: Index/normalize
```

t1 is not normally equal to forwarded event's TimeCreated: that timestamp usually reflects source. Measure arrival with independent receiver observation/telemetry. Delay t3−t0 includes time skew, buffering and transport; t4−t0 includes indexing. Inter-arrival gap (arrival n minus previous arrival) measures sparsity, not latency. For epoch seconds + nanoseconds compute (ingestSeconds−eventSeconds)+(ingestNanos−eventNanos)/1e9 with adequate numeric precision. Do not subtract huge nanosecond epoch quantities in imprecise floats. Clock skew or second truncation can cause negative delays; investigate, don't drop negative samples blindly. Compare matched source events, not averages from different populations.

Example Splunk search (authorized index, no assumptions about add-on extracted fields; filter marker):
```spl
index=winlab "HB-WEF-"
| eval delay_s=_indextime-_time
| stats count min(delay_s) avg(delay_s) perc95(delay_s) max(delay_s) by host source
```

This is a scoped exploratory statistic, not distinct source coverage or exact fractional ingestion measurement. In Google SecOps use actual raw log type and product_event_type proven for tenant, compare event time and ingested metadata, verify UDM actor/target mapping and source identity. Keep cloud-specific config outside Windows course; [main collection book](collection-complete.md#4-google-secops-validation) links the separate SIEM guides. A normalized event does not prove rule fired; independently test conditions, time window and exclusions in [20 detection engineering](../../detections/docs/detections-complete.md).

## 5. Acceptance and operations

| Check | Pass condition |
|---|---|
| Inventory | All expected role/channel sources assigned to exact route, owner, auth, parser |
| Original event | Source XML verified for at least one fresh marker per role/channel |
| Authorization | actual service account read succeeds; no broad rights or insecure transport override |
| Selection | positive forwarded, scoped negative absent after deadline |
| Transport | correct listener/certificate/queue; before/during/after recovery demonstrated in lab |
| Parsing | raw fields match normalized types/roles; rejected input accounted for |
| Capacity | peak throughput, backlog, retained window and alert thresholds measured |
| Rollback | exact previous configuration preserved, restored under owner, evidence remains |

Build stale-source alert per expected host/channel, not only EPS chart; quiet endpoints require appropriate heartbeat or synthetic marker, avoid confusing inactivity with failure. Compare filtered source rate and delivered distinct keys in equivalent UTC interval. Health snapshot in [17.10](../../logging/docs/logging-investigation.md) reads current source metadata/audit policy. Use [16.13 diagnostic operations](../../tools/docs/diagnostic-operations.md) to correlate resource spikes and service health. Before any larger rollout get data handling, privacy, service owners and retention approvals. No collection is proven comprehensive simply because an agent is running.

Continue to [19.01 Protection architecture](../../security/docs/protection-architecture.md) to test how a security control generates the evidence this collection pipeline receives.

References: [Windows Event XML](https://learn.microsoft.com/en-us/windows/win32/wes/eventschema-eventtype-complextype) · [Windows Event Forwarding](https://learn.microsoft.com/en-us/windows/security/operating-system-security/device-management/use-windows-event-forwarding-to-assist-in-intrusion-detection) · [OpenTelemetry log data model](https://opentelemetry.io/docs/specs/otel/logs/data-model/).
