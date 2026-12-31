# Windows advanced tools — Sysinternals, ETW and diagnostics

**Chapter 16 · Further study 16.02 — Diagnostic tools**

[Main lesson](system-and-performance.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous further study](network-diagnostics.md) · [Next further study →](netsh.md)

> Draft; optional Microsoft Sysinternals and Windows Performance Toolkit; install only from approved sources. Capture and dump data can be sensitive. Live testing pending.

## 1. Choose a tool and its evidence limits

Sysinternals tools are Microsoft's additional utilities, not necessarily built-in Windows features. Obtain them from [official Sysinternals downloads](https://learn.microsoft.com/sysinternals/downloads/), confirm publisher signature and approved versions before execution. Some tools install drivers or services, persist settings, require elevation or display license prompts. Do not run every utility simply to enumerate a machine.

| Tool | Purpose | What it does not prove |
|---|---|---|
| Process Explorer | process tree, token/account, parent, image signature, handles and modules | current tree may lack exited parent, signed binary not necessarily safe |
| Process Monitor (Procmon) | real-time filesystem, Registry, process/thread and DLL events; filters | not historical before capture, not full network packet payload |
| TCPView / Tcpvcon | local TCP/UDP endpoints and owning process | remote service authenticated or content transferred |
| Autoruns / Autorunsc | startup locations, scheduled tasks, services, logon, extensions | entry was executed successfully |
| RAMMap | physical memory use categories, file cache | one process's allocation history |
| VMMap | virtual/physical memory breakdown for selected process | full system memory or historical leak proof |
| Handle | open handles/objects per process | actual file writes; don't force close handles |
| ListDLLs | loaded modules | module executed malicious activity |
| Sigcheck | file metadata, signing and hash | reputation alone or authenticity of contents beyond signature scope |
| AccessChk / AccessEnum | effective/access-control inspection for supported objects | app-layer permissions or remote identity |
| PsList, PsInfo | process/system inventory | live network/credential verification |
| PsService | service status/configuration | actual application output |
| PsExec | authorized remote process execution | not required for normal inspection; sensitive administrative action |
| PsLoggedOn | observed logged-on sessions | complete sign-in history |
| PsPing | narrow TCP/latency test | application authentication |
| SDelete | specialized data destruction | do not use in evidence handling or training on production |
| Sysmon | persistent telemetry service/driver | not a scanner or real-time investigation console; config dictates events |
| WPR / WPA | bounded ETW traces and timeline analysis | not automatically persisted security audit |
| ProcDump / WinDbg | crash/dump diagnostics | dumps may contain secrets; only approved incident or app debugging |

Do not upload unknown binaries, logs, hashes or dump files to public reputation services by default; follow organization policy. Use read-only tools first. Sysmon configuration and audit belong in [collection](../../collection/docs/collection-complete.md).

### 1.1 Choose the dedicated guide

- [16.04 Process Explorer, Handle and native process control](process-and-handles.md)
- [16.05 Resource Monitor, RAMMap and VMMap](resource-memory.md)
- [16.07 Procmon](procmon-file-registry.md)
- [16.08 TCPView and native packet capture](socket-packet-tools.md)
- [16.09 ETW, WPR and WPA](etw-wpr-wpa.md)
- [16.10 Autoruns, Sigcheck and supporting Sysinternals utilities](autoruns-integrity.md)
- [16.12 ProcDump and WinDbg](crash-dump-debugging.md)

This overview introduces the distinction between tools. Use the corresponding dedicated lesson for the complete controlled lab; there is no need to repeat a capture.

## 2. Process Explorer and Process Monitor guided labs

**Process Explorer:** launch approved tool, View > Show Process Tree, locate current PowerShell by PID from $PID, double-click Properties to inspect image path, command line, parent, start time, user and applicable Security tab. Toggle lower pane (Handles or DLLs) to inspect known process. Compare Get-Process and Task Manager. Parent may have exited or PID reused; do not terminate, suspend or close handles. Avoid inspecting protected/security processes in a way that exposes credential material.

**Procmon:** start as approved elevated user on isolated host, pause capture (Ctrl+E), clear displayed buffered events (Ctrl+X; this clears the tool display, not Windows logs), set filter Process ID is your separate lab shell PID Include, then capture. In that shell create/read a GUID-named temporary file and query a harmless Registry key:

```powershell
$path = Join-Path $env:TEMP ('ProcmonLab-' + [guid]::NewGuid().ToString('N') + '.txt')
$PID
Set-Content -LiteralPath $path -Value 'lab only'
Get-Content -LiteralPath $path
Get-ItemProperty 'HKCU:\Environment'
Remove-Item -LiteralPath $path
```

Stop capture immediately. Observe CreateFile, ReadFile, WriteFile and RegQueryValue where present. Result NAME NOT FOUND can be normal application probing. Filter further by Path for the unique file. Review duration, operation and result, and event properties/stack where available. Save only relevant events to protected PML/CSV if approved. Remove filters and exit; no system log was cleared.

**TCPView:** observe temporary loopback endpoints from [network tools lab](network-diagnostics.md). Turn off name resolution if appropriate; compare numeric endpoints and PID. Default refresh colors can distinguish new, changed and closed endpoints during observation. Do not use Close Connection.

## 3. RAMMap, VMMap, Autoruns and signatures

RAMMap's Use Counts groups physical memory by category; Processes, Physical Pages/File Summary (where applicable) answer different questions. Do not use empty standby-list commands as routine tuning; inspect Memory Available, commit and hard-fault trends first. VMMap shows process regions (image, mapped file, heap, stack, private data etc.) and committed/resident distribution. Use a disposable own process; compare before/after workload with Get-Process, not LSASS or other sensitive systems.

Autoruns maps multiple automatic launch locations to entries, signatures and paths. Read only; unchecking an entry changes startup behavior, and deleting can break software. Compare scheduled tasks, service definitions, user startup and Registry Run keys. Sigcheck /? shows local options; use only approved local signature/hash inspection, not external reputation lookups. Built-in equivalent:

```powershell
$own = Get-Process -Id $PID
if ($own.Path) {
    Get-AuthenticodeSignature -FilePath $own.Path
    Get-FileHash -LiteralPath $own.Path -Algorithm SHA256
}
Get-ScheduledTask | Select-Object -First 5 TaskPath,TaskName,State
```

A signed file can still be unwanted; an unsigned script can be legitimate. Correlate source, signature chain, expected path, hash, activity and authorization. Avoid exporting secrets or dumping memory.

## 4. ETW tracing versus counters and Event Log

**Choose diagnostic telemetry [recorded system activity] by question.**

```mermaid
flowchart TD
    A{"What must be explained?"}
    A -->|Current process tree or open handles| P["Process Explorer"]
    A -->|Registry and file operations| M["Process Monitor"]
    A -->|Startup entries| U["Autoruns"]
    A -->|CPU or memory trends| B["PerfMon, RAMMap or VMMap"]
    A -->|Detailed timing and kernel activity| E["ETW via WPR and WPA"]
    A -->|Recorded configured events| L["Event Viewer or Get-WinEvent"]
    P --> V["Correlate observations by time and host"]
    M --> V
    E --> V
    L --> V
```

ETW [Event Tracing for Windows] has providers, sessions/controllers, buffers and consumers. A provider can publish events to a real-time or file session; event channels expose selected logs. WPR starts selected ETW recording profiles; WPA analyzes ETL timeline (CPU sampling, disk I/O, waits, processes, networking depending on profile). PerfMon samples counters, Procmon records selected operations, Event Viewer reads persisted channel records. One does not replace the others.

On a disposable host, first inspect WPR help/status (if installed). Do not start a second capture if one exists. Select a minimal supported profile in WPR UI (or documented wpr.exe profile), choose file mode if appropriate, run a small known workload, stop to a restricted ETL path and open in WPA. Filter to process/thread and time range. Check dropped events, overhead, symbols and duration. Do not record user inputs or sensitive production workloads without approval. Use logman query for Data Collector Sets; distinguish active ETW sessions (logman query -ets). Never stop a session you did not start.

## 5. Diagnostic workflow

Start with Task Manager, Resource Monitor, and current system status. Use PerfMon for a measured time-series; choose Procmon for precise file or Registry access, TCPView for sockets, WPR/WPA for deeper timing. Match timestamps host/process start. Capture only the minimum needed, preserve hashes if evidence required, and stop your own trace. See [forensics](../../forensics/docs/forensics-complete.md) for provenance and [logging](../../logging/docs/logging.md) for durable event sources.

References: [Sysinternals utilities](https://learn.microsoft.com/sysinternals/), [Process Explorer](https://learn.microsoft.com/sysinternals/downloads/process-explorer), [Process Monitor](https://learn.microsoft.com/sysinternals/downloads/procmon), [TCPView](https://learn.microsoft.com/sysinternals/downloads/tcpview), [RAMMap](https://learn.microsoft.com/sysinternals/downloads/rammap), [Autoruns](https://learn.microsoft.com/sysinternals/downloads/autoruns), [Windows Performance Toolkit](https://learn.microsoft.com/windows-hardware/test/wpt/).
