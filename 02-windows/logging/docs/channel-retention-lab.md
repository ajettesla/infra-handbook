# Event channel retention: measure overwriting, archives and capacity

**Chapter 17 · Further study 17.09**

[Main book](logging.md) · [← Audit exercises](audit-generation-labs.md) · [Next → Investigation](logging-investigation.md)

> Disposable VM only. Windows PowerShell 5.1 elevated. Live validation pending. Complete the private-channel exercise in [17.03](event-log-architecture.md) first in the same shell. Read [17.01](log-lifecycle.md) for application file rotation and archive scripts.

## 1. Full does not mean the same thing everywhere

```mermaid
flowchart TD
    A[New record arrives at full channel] --> B{Configured mode}
    B -->|Circular| C[Reuse oldest records]
    B -->|Retain| D[Do not overwrite old records]
    B -->|AutoBackup if supported| E[Archive full log and continue]
    C --> F[Reader misses overwritten unread records]
    D --> G[New records may be lost or audit failure policy invoked]
    E --> H[Archive consumes disk and needs separate management]
```

| Setting | Read with | Meaning |
|---|---|---|
| Maximum size | wevtutil gl; MaximumSizeInBytes | Configured limit, allocation may be rounded |
| Current file size | wevtutil gli; FileSize where supported | Physical allocation, not sum of rendered message lengths |
| RecordCount / OldestRecordNumber | wevtutil gli; Get-WinEvent -ListLog | Current retained range, subject to concurrent changes |
| Circular | /rt:false | Reuse storage; no guarantee unread records survive |
| Retain | /rt:true /ab:false | Retain existing records until intervention |
| AutoBackup | /rt:true /ab:true where supported | Automatic archive, dependent on channel and disk |

Never test a full Security log or modify CrashOnAuditFail on a real host. Do not enable AutoBackup without disk budget and archive lifecycle. A source log, archive, collector queue, SIEM retention and disaster-recovery copy are five different layers.

## 2. Reproducible private-channel lab

Use only the fresh lab log and source created in 17.03. Start with one confirmed marker. The guard below is an additional check, not proof of ownership; confirm the exact names and source created in this shell. Keep exports in an approved restricted directory.

```powershell
if ($labLog -notmatch '^HB[a-f0-9]{6}Lab$' -or
    $source -notmatch '^Handbook-Lab-[a-f0-9]{32}$' -or
    $labLog -ne ('HB'+$source.Substring(13,6)+'Lab')) {
    throw 'Require the exact private lab log and source'
}
if ([Diagnostics.EventLog]::LogNameFromSourceName($source,'.') -ne $labLog) {
    throw 'Unexpected source registration'
}
$first = Get-WinEvent -LogName $labLog -Oldest -MaxEvents 1 -ErrorAction Stop
if ($first.ProviderName -ne $source -or $first.Id -ne 901) { throw 'Unexpected log' }
$dir = Join-Path $env:TEMP ('HB-retention-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $dir -ErrorAction Stop | Out-Null
$before = Join-Path $dir 'before.evtx'
wevtutil.exe epl $labLog $before /ow:false
if ($LASTEXITCODE -ne 0) { throw 'Export failed' }
Limit-EventLog -LogName $labLog -MaximumSize 1MB -OverflowAction OverwriteAsNeeded -ErrorAction Stop
Get-WinEvent -ListLog $labLog | Select LogName,MaximumSizeInBytes,LogMode,RecordCount
wevtutil.exe gli $labLog
```

Write only synthetic records in batches, with a hard cap. A cap prevents an unbounded loop. Actual record size and default channel capacity may vary; this exercise may reach its limit before a rollover.

```powershell
$oldest = $first.RecordId
for ($i=1; $i -le 350; $i++) {
    $payload = ('HB-Rollover-{0:d4} ' -f $i) + ('x' * 4096)
    Write-EventLog -LogName $labLog -Source $source -EntryType Information -EventId 902 -Message $payload -ErrorAction Stop
    if ($i % 10 -eq 0) {
        $oldest = (Get-WinEvent -LogName $labLog -Oldest -MaxEvents 1 -ErrorAction Stop).RecordId
        if ($oldest -gt $first.RecordId) { break }
    }
}
$after = Join-Path $dir 'after.evtx'
wevtutil.exe epl $labLog $after /ow:false
if ($LASTEXITCODE -ne 0) { throw 'Export failed' }
Get-WinEvent -Path $before -Oldest -MaxEvents 1 | Select Id,RecordId,ProviderName
Get-WinEvent -Path $after -Oldest -MaxEvents 1 | Select Id,RecordId,ProviderName
Get-FileHash -Algorithm SHA256 -LiteralPath $before,$after
wevtutil.exe gli $labLog
```

If the oldest current RecordId exceeds the original and the before export still contains 901, we have evidence of circular reuse and of the separate exported copy. If the oldest has not advanced, report the result as not demonstrated; inspect configuration rather than increasing the cap. A hash identifies the exported bytes, not the completeness or authenticity of all historical events. Compare only this channel and this uninterrupted experiment. Keep exact hash and UTC, then remove the private channel via Remove-EventLog -LogName $labLog **only after reconfirming its ownership**. This deletes the private log; never clear production logs. Preserve or remove only the two synthetic files under your approved retention policy.

## 3. Capacity planning from measured workload

Measure arrivals (events per second, EPS) by source/provider and representative EVTX bytes per event, not Message length. A supported exported sample's file length divided by its event count is an approximation including headers and allocation; small samples distort it. Measure several representative full periods and estimate peak rates, largest messages and outages. On a busy circular channel, file size can be flat even as new events arrive.

Example: 35 EPS × 1,600 bytes × 48 hours × 1.5 reserve = 14,515,200,000 bytes (about 13.52 GiB). This is a sizing estimate, not a recommendation to blindly apply to Security. Check actual disk budget, maximum policy and measured retained window after rollout. Record oldest and newest UTC by channel. A large file may contain sparse history or high event volume.

If arrival is 35 EPS, and a collector can process 100 EPS sustainably, a 20-minute outage accumulates 42,000 events. After recovery net drain is 65 EPS; theoretical catch-up is about 646 seconds. This assumes all events are still available, no extra arrivals, retries or bottlenecks. Source retention must cover the outage plus recovery and safety margin. If consumer rate is less than or equal to arrival, backlog cannot drain.

## 4. Retention evidence and alerts

Inspect Security 1100 (event logging service shut down), 1101 (audit events dropped by transport), 1102 (audit log cleared), 1104 (Security log full), 1105 (automatic backup) and 1108 (event logging service error processing incoming event) where generated. These are not a complete loss detector; check provider and actual schema, source and destination, and support build-specific behavior. Clearing logs is not rotation; never perform a live clear to create detection data.

Record a manifest of archive path, byte length, source host/channel, export method, UTC range, first/last record ID where meaningful, SHA-256, and custodian. Query archive contents before deletion. Overlaps and replay are possible; do not promise exactly-once collection. Monitor source retained time, collector lag, disk occupancy, rejected events and missing source heartbeats. See [18 collection](../../collection/docs/collection-complete.md) for transport and buffering.

References: [wevtutil](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil) · [Limit-EventLog](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/limit-eventlog?view=powershell-5.1) · [EventLogConfiguration](https://learn.microsoft.com/en-us/dotnet/api/system.diagnostics.eventing.reader.eventlogconfiguration).
