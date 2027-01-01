# Find a missing Windows event: evidence, diagnosis and automation

**Chapter 17 · Further study 17.10**

[Main book](logging.md) · [← Retention lab](channel-retention-lab.md) · [Next → 18 Collection](../../collection/docs/collection-complete.md) · [18.01 Source-to-collector architecture](../../collection/docs/collection-architecture.md)

> Read-only first, live validation pending. Use restricted evidence storage. Never disable protections, clear logs or enable wide high-volume tracing as a first response.

## 1. A missing event is not one problem

```mermaid
flowchart TD
    A[Known operation and expected schema] --> B{Performed on correct host?}
    B -->|No or unknown| C[Identify authority, endpoint and UTC]
    B -->|Yes| D{Qualifies for producer / policy?}
    D -->|No or unknown| E[Check effective policy, role, outcome, SACL]
    D -->|Yes| F{Present in source channel?}
    F -->|No| G[Check enabled, retention, permissions, provider and time]
    F -->|Yes| H{Visible to collection identity?}
    H -->|No| I[Check access and subscription filter]
    H -->|Yes| J{Received raw?}
    J -->|No| K[Check bookmark, queue, transport and rejected records]
    J -->|Yes| L[Check parser, time fields, normalized mappings and query]
```

| Boundary | What to check | What does not prove it |
|---|---|---|
| Operation | Actual host, identity, time and outcome | An attempted command alone |
| Producer | Installed role/provider, schema and effective conditions | Turning on unrelated audit category |
| Channel | Enabled state, oldest/newest records, access | EventLog service Running |
| Query | Provider, ID, time, XML fields, permissions, filter limits | Empty GUI filtered view |
| Collector | Reader identity, filters, backlog/queue, subscription health | Agent process Running |
| Receiver | Raw arrival, reject/decode status, duplicate behavior | Open TCP port |
| Parser | Raw field compared with normalized fields | Matching title/description only |
| Detection | Correct time range, aggregation, exclusions and join keys | No alert means no activity |

For file logs, check the producer's path/format and rotation instead of assuming there is EVTX. For ETW, check the particular diagnostic session. For account logon distinguish DC authority and target session host. For object access determine where the object lives and the SACL matching exact access. Check host UTC, offset and time sync without changing time.

## 2. Read-only snapshot script

[Get-LoggingEvidenceSnapshot.ps1](../scripts/Get-LoggingEvidenceSnapshot.ps1) collects bounded local metadata and optional effective audit policy. It does not export raw event messages, use remote access, enable auditing, clear logs, change policy or contact a SIEM. It returns one PowerShell object; caller may save to approved restricted path if required. Use Windows PowerShell 5.1, elevated if authorized for Security. A nonadmin access failure is evidence of a read boundary, not absence of events.

```powershell
# From 02-windows/logging directory
$s = .\scripts\Get-LoggingEvidenceSnapshot.ps1 -LogName Security,System -Minutes 30 -Id 4688,7045 -MaxRows 30 -IncludeAuditPolicy
$s.Channels | Select LogName,Status,Enabled,Mode,MaximumSizeBytes,RecordCount,OldestRecordNumber,Detail
$s.Channels | ForEach-Object { $_.Records } | Format-Table -AutoSize
$s.AuditPolicy
# Optional: caller exports this bounded metadata to a restricted directory
# $s | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $approvedPath -Encoding UTF8
```

| Status | Meaning |
|---|---|
| OK | Up to cap matching metadata rows, not proof an entire history was intact |
| Truncated | More matching results than cap; narrow time or fields |
| NoEvents | Native query reported no matches for those conditions |
| NotPresent | Native configuration query reported no matching log |
| ChannelDisabled | Channel currently disabled; historical data may remain |
| ConfigurationQueryFailed | Configuration retrieval failed; inspect error and access |
| QueryFailed | Query failed for reason other than known no-match status |

The script uses exact channel names and a common filter for all selected logs. A provider restricted to one log may be invalid for another, reported separately. For targeted evidence specify a single appropriate channel and provider. It samples newest-first and cannot certify total EPS from a truncated sample. Audit policy report is raw localized CSV output; no assumed English CSV header names, and optional report can fail separately. Inspect role-specific collector subscriptions and per-user policies manually. See [Get-EventLogHealth.ps1](../scripts/Get-EventLogHealth.ps1) for existing health checks and [Export-LabEvent.ps1](../scripts/Export-LabEvent.ps1) for authorized event exports.

## 3. Prove one record end to end

Use the harmless marker from [17.03](event-log-architecture.md) in an authorized isolated lab, or an actual already existing source event. A custom private channel has to be explicitly included in a collector configuration. Record:

- Source machine, channel, provider, event ID/version/record ID and UTC.
- Actual operation and required policy/role.
- Authorized reader's local query result and filter.
- Collector receipt time and bookmark or progress, queue status and transport result.
- Destination receipt versus event time and decoded raw event.
- Parser mapping of actor, affected object, source computer, event ID and outcome.

A synthetic Application event proves only the configured delivery route for that source. It does not prove Security access, all subcategories, every service log, or parser correctness. Compare the same record in raw input before evaluating SIEM normalized fields. For SOC work, preserve actual event IDs and provider, not only vendor-normalized labels; do not equate a generic user field with actor/target without verifying mapping. If event processing is delayed, time-window rules may miss it even when it arrives.

## 4. Close the investigation

State which boundary was proved, what remains unknown and whether loss is recoverable from export/queue/archive. Do not silently change live audit settings to solve a delivery problem. Test one reversible change at a time with previous value and rollback. Re-run the same source and target query after restoration. Move to [18 — Log collection](../../collection/docs/collection-complete.md) for WEF, agents, Sysmon and SIEM handoff, [20 — Detections](../../detections/docs/detections-complete.md) for rule tests, and [21 — Forensics](../../forensics/docs/forensics-complete.md) for preserved records.

References: [Get-WinEvent](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent?view=powershell-5.1) · [Windows Event Log errors](https://learn.microsoft.com/en-us/windows/win32/wes/windows-event-log-error-constants) · [Windows Event Collector](https://learn.microsoft.com/en-us/windows/win32/wec/windows-event-collector).
