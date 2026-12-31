# ETW, WPR and WPA: from event provider to timing analysis

**Chapter 16 · Further study 16.09 — Diagnostic tools**

[Main lesson](system-and-performance.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](socket-packet-tools.md) · [Next →](autoruns-integrity.md)

> Draft · disposable Windows VM · Windows Performance Toolkit (WPA and optional WPR UI) may require Windows ADK install; inbox WPR CLI availability varies. Elevated short capture only. Live test pending.

## 1. ETW is a subsystem, not a log file

```mermaid
flowchart TD
    P["User-mode and kernel ETW providers"] -->|"Enabled event level and keyword"| S["Trace session"]
    C["Controller: WPR / logman / API"] -->|"Start, enable, buffer, stop"| S
    S --> B["Per-session trace buffers"]
    B --> E["ETL trace file"]
    B --> R["Realtime consumer"]
    E --> W["WPA / tracerpt / approved decoder"]
    P --> H["Selected Windows Event Log channels"]
    H --> V["EVTX / Get-WinEvent / WEF"]
```

ETW (Event Tracing for Windows) is a general tracing infrastructure for kernel and applications. Provider registers with name/GUID, emits specific event payload, level/keyword and metadata (manifest, TraceLogging or other schema). A controller starts a trace session and enables providers, sets buffer size/count, mode and output. Buffers avoid writing every event synchronously, but events can be lost if consumption/storage can't keep up. Consumer reads live/session data or ETL. Event Log subscriptions and channels use event-provider infrastructure for selected events, but an arbitrary ETW session does not automatically create EVTX records or forward to SIEM.

| Parameter | Meaning |
|---|---|
| Provider GUID/name | source and schema, not Windows service name |
| Event ID/version/opcode/task | provider-specific interpretation |
| Level | severity/detail threshold according to provider |
| Keyword bitmask | provider-defined event categories |
| Activity/Related Activity ID | optional request correlation |
| Timestamp/clock | timebase depends on session, analyzer translates |
| Buffers/events lost | trace completeness; inspect session/analysis statistics |
| ETL | binary trace; decoding needs event metadata and sometimes symbols |
| EVTX | Event Log channel file with provider event records |
| BLG | sampled performance counter log |

ETW providers can be enabled by more than one session. Real-time and file sessions are different. A missing trace event may be disabled keyword/level, wrong provider, capture window, drop or decoding problem. Auditpol does not turn on arbitrary ETW providers; it controls Security audit generation. Do not stop built-in sessions such as system logging.

## 2. Inspect installed providers and sessions

```powershell
logman.exe query providers
logman.exe query -ets
Get-WinEvent -ListProvider '*TCPIP*' -ErrorAction SilentlyContinue | Select Name,Id,LogLinks
Get-WinEvent -ListLog '*TCPIP*' -ErrorAction SilentlyContinue | Select LogName,IsEnabled,RecordCount
Get-Command wpr.exe,wpa.exe,tracerpt.exe -ErrorAction SilentlyContinue
wpr.exe -profiles
wpr.exe -status
```

logman query lists persistent Data Collector Sets; -ets queries trace sessions. logman query providers enumerates available ETW provider metadata; Get-WinEvent provider inventory is not exhaustive for arbitrary ETW instrumentation. wpr -profiles enumerates built-in profile names; -profiledetails NAME (check help) explains scope. WPR is controller/recorder; WPA is analyzer. Install Windows Performance Toolkit from matching supported ADK only if needed.

## 3. Minimal WPR CPU timing lab

Run on approved quiet isolated VM, output private folder, confirm wpr -status doesn't show ongoing capture. WPR profiles determine kernel flags, stacks and providers. Memory mode circular buffers capture latest events, suitable short bounded repro; file mode records to disk and may grow fast. Do not leave unattended. Use CPU profile if listed; otherwise use appropriate installed profile in WPR UI. Avoid broad heap/network/boot tracing by default.

```powershell
$dir = Join-Path $env:LOCALAPPDATA ('HB-WPR-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $dir | Out-Null
wpr.exe -status
wpr.exe -profiles
# Continue only if no other WPR capture and CPU is supported:
wpr.exe -start CPU
if ($LASTEXITCODE -ne 0) { throw 'WPR start failed' }
try {
    Write-Host "Lab PID=$PID"
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalSeconds -lt 5) { $null = [math]::Sqrt(12345) }
} finally {
    wpr.exe -stop (Join-Path $dir 'cpu.etl') 'Handbook bounded CPU lab'
}
```

If stop fails inspect status; only cancel using wpr -cancel for your own recording (discards it). For file mode use documented -filemode option and enforce duration/storage; profile choice and command support differ. WPR UI → More options → select CPU usage, detail level and Memory logging mode → Start → reproduce → Save, no reboot. Do not include sensitive user activities or raw payload unnecessarily.

## 4. WPA analysis

Open ETL in Windows Performance Analyzer (File → Open). Graph Explorer → Computation → CPU Usage (Sampled), drag graph/table into Analysis. Select time range around measured workload, zoom, filter known PID/process instance. Expand process/thread/stack; Weight (sampled CPU time estimate) and Count (samples) differ from total wall-clock latency. CPU Usage (Precise) where recorded uses context switch events, reveals running/ready/wait timing; if absent don't infer from sampled CPU. Storage → Disk Usage or File I/O where recorded, group by process and path, compare operation count/size/latency. System Activity → Processes/Generic Events where profile recorded. Check lost events and symbols; use approved matching symbol cache or server (external symbol lookup may reveal module names). No symbol doesn't mean no code execution. Compare timeline with PerfMon baseline, application logs and external client.

| Question | Preferred evidence |
|---|---|
| Which code consumed CPU? | sampled stacks with valid symbols |
| Why was thread not scheduled? | context-switch / ready events and precise CPU view |
| Why request latency high? | timeline of waits, I/O, application activity; not CPU alone |
| Which driver or disk? | driver/storage provider, stack + device identity |
| Why no event? | provider enabled, profile, keyword, lost events, decoding |

## 5. Provider-specific trace via logman

Use only approved provider in a short lab; provider name, keyword and level are provider-specific. Inspect:
```powershell
logman.exe query providers 'Microsoft-Windows-TCPIP'
logman.exe create trace /?
tracerpt.exe /?
```

A named ad-hoc ETW session commonly uses logman create trace NAME -p PROVIDER KEYWORD LEVEL -o FILE -f bincirc -max SIZE -ets, then logman stop NAME -ets. Substitute a documented narrow keyword/level from the installed provider; do not enable all keywords across production. The -ets option directly manages event trace sessions; don't confuse with persistent DCS. For this lesson prefer WPR CPU profile above; no unverified all-keyword trace command. tracerpt FILE.etl -o FILE.csv -of CSV can decode supported events; WPA is needed for richer performance analysis. Some events require provider schema/symbols.

## 6. Preserve evidence and compare tools

Record host/build, profile, timebase, start/end UTC, test PID+start, provider list, lost events and file hash. ETL may include paths, process arguments, addresses and stacks. Preserve original restricted; export only necessary aggregates. Do not upload raw traces to public services. Restore only sessions created for lab. Use [role audit](../../server-roles/docs/role-audit-operations.md) and [17 Windows logging](../../logging/docs/logging.md) for durable audit. Acceptance: one short recorded trace, bounded resource use, correct PID/time period, WPA interpretation and recording ended.

References: [ETW architecture](https://learn.microsoft.com/en-us/windows/win32/etw/about-event-tracing) · [WPR command line](https://learn.microsoft.com/en-us/windows-hardware/test/wpt/wpr-command-line-options) · [WPR/WPA troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-server/support-tools/support-tools-xperf-wpa-wpr) · [WPT](https://learn.microsoft.com/en-us/windows-hardware/test/wpt/) · [logman create trace](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/logman-create-trace).
