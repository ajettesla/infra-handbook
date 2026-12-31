# PerfMon, PDH and Data Collector Sets: time-series diagnosis and automation

**Chapter 16 · Further study 16.06 — Diagnostic tools**

[Main lesson](system-and-performance.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](resource-memory.md) · [Next →](procmon-file-registry.md)

> Draft · Server 2022/2025, Windows 11 · isolated lab. English counter names in examples; discover actual locale and installed sets first.

## 1. What a performance counter is

```mermaid
flowchart LR
    A["Kernel / service / application measures"] --> P["Performance counter provider"]
    P --> R["Raw counters and instance metadata"]
    R --> D["PDH / performance counter APIs"]
    D --> V["PerfMon / Get-Counter / typeperf"]
    D --> C["Data Collector Set / logman"]
    C --> F["BLG, CSV or supported output"]
    F --> I["Import-Counter / relog / report"]
```

Performance Data Helper (PDH) calculates formatted values from provider raw data. A counter can be a current value (gauge), rate derived from two samples, average over operations, timer or fraction requiring a base counter. Do not treat every raw value as ready to graph. Counter path typically \\computer\Object(instance)\Counter or local \Object(instance)\Counter. Instance can be _Total, disk, NIC or process name with #n suffix; different PID can take same instance after process exit. Process(ID Process) identifies PID at sampling time; newer Process V2 where available avoids ambiguous instance naming differently. Counter names and availability depend on locale, hardware and roles.

| Counter path (English example) | Unit/interpretation |
|---|---|
| \Processor(_Total)\% Processor Time | percentage host logical CPU utilization |
| \Processor Information(_Total)\% Processor Utility | utility measure differs with processor frequency |
| \System\Processor Queue Length | ready threads waiting for CPU |
| \System\Context Switches/sec | schedule switches per second, not always a problem |
| \Memory\Available MBytes | available physical memory MiB |
| \Memory\Committed Bytes, \Memory\Commit Limit | compare committed charge versus limit |
| \Memory\Pages Input/sec | pages read to resolve hard faults |
| \Memory\Pool Nonpaged Bytes | nonpaged kernel pool |
| \Process(*)\% Processor Time | may exceed 100 for multiple cores |
| \Process(*)\Private Bytes, Working Set, Handle Count | memory commitment, residency, handle count |
| \PhysicalDisk(*)\Avg. Disk sec/Read, Avg. Disk sec/Write | seconds per read/write, convert to ms |
| \PhysicalDisk(*)\Disk Reads/sec, Disk Writes/sec | operations/sec |
| \PhysicalDisk(*)\Disk Read Bytes/sec, Disk Write Bytes/sec | bytes/sec |
| \PhysicalDisk(*)\Current Disk Queue Length | outstanding requests at sample |
| \Network Interface(*)\Bytes Total/sec | aggregate rate on interface |
| \TCPv4\Segments Retransmitted/sec | retransmissions, not automatically an attack |

Avoid universal thresholds; baseline similar workload/hardware, compare CPU demand and utilization, disk latency plus queue/operations, memory charge and paging, network rates plus drops and app latency.

## 2. Learn the commands

```powershell
Get-Command Get-Counter,Export-Counter,Import-Counter
Get-Counter -ListSet * | Select-Object CounterSetName,CounterSetType
(Get-Counter -ListSet 'Process').PathsWithInstances | Select-Object -First 20
Get-Counter -Counter '\Processor(_Total)\% Processor Time','\Memory\Available MBytes' -SampleInterval 2 -MaxSamples 5 |
    ForEach-Object {$_.CounterSamples} | Select Timestamp,Path,CookedValue,Status
typeperf.exe -q
typeperf.exe -qx Process
typeperf.exe "\Memory\Available MBytes" -si 2 -sc 5
```

Get-Counter returns sample set with CounterSamples, not formatted text; sample Timestamp, Path, InstanceName, CookedValue, RawValue and Status matter. Filtering on nonzero status needs counter-aware interpretation; don't treat errors or missing instances as zero. MaxSamples bounds duration; Continuous runs until cancelled. SampleInterval seconds. Export-Counter can write BLG/CSV/TSV and Import-Counter reads supported logs. typeperf -q lists counters without instances, -qx includes instances, -si interval, -sc sample count, -f output format and -o file for supported combinations. Always quote counter paths.

```powershell
$rows = Get-Counter '\Memory\Available MBytes' -SampleInterval 2 -MaxSamples 6 |
    ForEach-Object {$_.CounterSamples} | Where-Object Status -eq 0
$rows | Measure-Object -Property CookedValue -Average -Minimum -Maximum
```

One maximum is not percentile or cause. p95 requires sorted samples and an explicit method (nearest rank ceil(0.95×N)). Keep raw time sequence. Sampling can miss short spikes; use [ETW](etw-wpr-wpa.md) if event timing needed.

## 3. PerfMon GUI and collector architecture

perfmon.exe → Monitoring Tools → Performance Monitor → + → select object, instance and counter. Add small set, choose line/report/histogram view, inspect graph scale and actual numeric values. Counters have incompatible scales/units; log and compare numeric values rather than graph heights. Data Collector Sets (DCS) store counter/trace/config/alert definition, schedule, run identity, output path, stop condition and reports. They are not a Windows Event Log channel.

Data Collector Sets → User Defined → New → Data Collector Set → Create manually → Performance counter → select 3 counters, 5-second interval, protected output directory → finish. Properties → Stop Condition set 60 seconds and size policy; inspect Data Manager retention and service account permissions. Start, run harmless workload, stop, open Reports → User Defined or Performance Monitor → View Log Data → file. Delete only lab DCS after export if needed. The Performance Logs & Alerts (PLA) service and scheduled collector tasks can run background collection; no foreground PowerShell window required. Don't change unrelated scheduled tasks.

## 4. CLI lab: bounded background collection and analysis

In elevated lab shell run after verifying counter names and approved local directory. logman create counter configures DCS, start activates, query reads state, stop stops, delete removes definition (not guaranteed output removal). -f bincirc circular binary overwrites old samples at max size; use regular bin for non-overwriting short test with -max size. -rf total run duration, -si sample interval, -o output prefix, -v file naming optional. -cf counter file one path per line, -cnf file rollover as supported. Check native exit codes.

```powershell
$name = 'HBPerf-' + [guid]::NewGuid().ToString('N')
$dir = Join-Path $env:LOCALAPPDATA $name
New-Item -ItemType Directory $dir | Out-Null
$counterFile = Join-Path $dir 'counters.txt'
@('\Processor(_Total)\% Processor Time','\Memory\Available MBytes','\PhysicalDisk(_Total)\Avg. Disk sec/Transfer') |
    Set-Content -LiteralPath $counterFile -Encoding ASCII
logman.exe create counter $name -cf $counterFile -si 00:00:05 -rf 00:01:00 -f bincirc -max 16 -o (Join-Path $dir 'perf.blg')
if ($LASTEXITCODE -ne 0) { throw 'Create failed; inspect counter names and permissions' }
try {
    logman.exe start $name
    if ($LASTEXITCODE -ne 0) { throw 'Start failed' }
    Start-Sleep -Seconds 65
    logman.exe query $name
} finally {
    # Collector may have already stopped at 60 seconds.
    logman.exe stop $name
    logman.exe delete $name
}
$blg = Get-ChildItem -LiteralPath $dir -Filter '*.blg' | Select-Object -First 1
if ($blg) {
    Import-Counter -Path $blg.FullName | ForEach-Object {$_.CounterSamples} |
        Select Timestamp,Path,CookedValue,Status
    relog.exe $blg.FullName -f csv -o (Join-Path $dir 'perf.csv')
}
```

Use regular directory with no secret files, no existing set. BLG can include machine and instance names. Verify sample counts and timestamps. relog -q inspects counters, -cf selects counters, -b/-e restrict time with locale format, -t selects every nth record. Convert to CSV only when needed, preserve original BLG. logman export/import transfer collector XML definitions; inspect before importing, especially schedule/output/identity. Do not use passwords in command-line arguments.

## 5. Diagnose the user's slow collector

Measure collector process (PID and ID Process), overall CPU utilization, process private bytes/working set, handle trend, disk read/write latency and network rate. Note whether bottleneck on source, gateway or SIEM destination. Record ingest events/sec and bytes/sec separately from adapter traffic (protocol overhead, compression, buffering and retries). CPU spike alone doesn't prove EPS spike; batching, compression, garbage collection, parsing, TLS reconnects, log rotation and retry backlog can cause bursts. In virtual machine compare host metrics. Align all clocks, capture 5–15 minute baseline and bounded incident window, then identify time ordering. Don't change thresholds until evidence supports it.

Validation: actual BLG, CSV, sample interval, baseline and workload window, collector removed, local disk bounded. Live test pending.

References: [logman create counter](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/logman-create-counter) · [Get-Counter](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-counter) · [typeperf](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/typeperf) · [relog](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/relog) · [PDH](https://learn.microsoft.com/en-us/windows/win32/perfctrs/performance-data-helper).
