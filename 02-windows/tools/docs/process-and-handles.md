# Process diagnostics: Task Manager, tasklist, Process Explorer, Handle and PowerShell

**Chapter 16 · Further study 16.04 — Diagnostic tools**

[Main lesson](system-and-performance.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](netsh.md) · [Next →](resource-memory.md)

> Draft · Windows 11 / Server 2022/2025 · isolated Windows PowerShell 5.1 lab. Use your own test process. Read [Windows internals](../../internals/docs/internals-complete.md) before interpreting handles, threads and access tokens.

## 1. Where a process view comes from

```mermaid
flowchart TD
    A["Application starts"] --> B["Kernel creates process object, virtual address space and threads"]
    B --> C["Handle table and access token"]
    B --> D["Kernel accounting and system query APIs"]
    D --> T["Task Manager / tasklist"]
    D --> P["Get-Process / Win32_Process"]
    D --> X["Process Explorer / Handle"]
    B --> E["Optional process creation / termination audit"]
    E --> L["Security / Sysmon event history"]
```

A process owns resources; threads are the schedulable execution units. An executable on disk is not a process. A handle is a process-local reference to a kernel object with granted rights. Tools query the current objects, performance accounting or WMI/CIM providers; administrative rights may be needed, and protected processes can remain restricted. They do not necessarily obtain every field from one API. A PID can be reused after exit, so preserve hostname, PID and process creation time. A parent PID may point at a newer process after reuse; a tree is an approximation, not proof of causation.

Linux ps/top/lsof correspond approximately to tasklist/Get-Process, Task Manager/PerfMon and Handle/Process Explorer. Linux zombies are exited children awaiting a parent wait operation. Windows has different lifetime semantics: after termination kernel objects may remain referenced by handles, but an exited process does not execute threads and is not the Linux parent-reaping model. A suspended thread/process, deadlock [threads waiting indefinitely for one another], hung application, orphaned child and terminated process are different conditions.

## 2. Native commands before GUI

```powershell
tasklist.exe /?
tasklist.exe /fo table
tasklist.exe /v /fo csv
tasklist.exe /svc /fi "IMAGENAME eq svchost.exe"
tasklist.exe /fi "PID eq $PID"
Get-Process -Id $PID | Select-Object Id,ProcessName,StartTime,CPU,Handles,WorkingSet64,PrivateMemorySize64
Get-CimInstance Win32_Process -Filter "ProcessId=$PID" |
    Select-Object ProcessId,ParentProcessId,CreationDate,ExecutablePath
Get-CimInstance Win32_Service | Where-Object ProcessId -eq $PID |
    Select-Object Name,State,StartName
```

| tasklist option | Use / caveat |
|---|---|
| /fi "IMAGENAME eq ...", /fi "PID eq ..." | filter snapshots; inspect help for other fields |
| /fo table, list, csv; /nh | rendering, no header when supported; not PowerShell objects |
| /svc | service registrations associated with PID |
| /v | extra columns, including potentially sensitive user and window title |
| /m module.dll | loaded modules where permitted |
| /s server | remote query requires approved management access; prefer explicit secure remoting |

```powershell
Get-Process | Sort-Object CPU -Descending | Select-Object -First 10 Id,ProcessName,CPU
Get-Process | Sort-Object WorkingSet64 -Descending |
  Select-Object -First 10 Id,ProcessName,@{n='WorkingSetMiB';e={[math]::Round($_.WorkingSet64/1MB,1)}}
Get-Process -Id $PID -IncludeUserName
(Get-Process -Id $PID).Threads | Select-Object Id,ThreadState,TotalProcessorTime
```

CPU is cumulative processor seconds, not percentage. WorkingSet64 is present in RAM, not private committed memory. Thread WaitReason can throw if not waiting; avoid indiscriminate property expansion. To estimate CPU over an interval, match same process instance and calculate delta CPU seconds / elapsed wall seconds / number of logical processors × 100. A single saturated core on eight logical processors is about 12.5% normalized host capacity. [16.06 PerfMon](performance-counters.md) handles time-series and PDH semantics. Process owner may require elevation; command lines may contain secrets and are deliberately omitted from broad exports.

## 3. Task Manager versus Process Explorer

Task Manager → Details → Select columns (PID, CPU time, threads, handles, command line where approved, elevated, user, session, working set). Right-click a **lab** process → Analyze wait chain where available. A reported waiting thread is not automatically deadlocked. Services tab maps SCM registrations; one svchost may host multiple services. Startup apps is not an exhaustive startup registry.

Process Explorer is a Microsoft Sysinternals tool installed separately. Obtain signed binary from official source and validate signature; run appropriate architecture, elevate only if needed. Select View → Show Process Tree (or tree sorting), View → Show Lower Pane, Lower Pane View → Handles or DLLs. Double-click the lab PID: Image (path, arguments, start, parent), Performance, Threads, Security (token), TCP/IP and other supported tabs. A loaded module is not proof it executed malicious code. Thread stack symbols require matching symbols and approved access. Avoid enabling external reputation or symbol lookups without policy approval.

| Observation | Interpretation |
|---|---|
| Integrity level / token groups | authorization context; not all ACL decisions |
| Base priority / CPU | scheduling and accounting; not cgroup quotas |
| Handle count increasing across fixed workload | possible leak, measure repeated cycles |
| Thread in Wait | usually normal; identify wait object and owner |
| DLL path unexpected | check trusted source, signature, load event; do not delete live DLL |

## 4. Lab: observe an open file handle

In console A hold a unique harmless file open for 30 seconds. Output PID and exact path. Do not use sensitive files:
```powershell
$p = Join-Path $env:TEMP ('HBHandle-' + [guid]::NewGuid().ToString('N') + '.txt')
$stream = [IO.File]::Open($p,[IO.FileMode]::CreateNew,[IO.FileAccess]::ReadWrite,[IO.FileShare]::Read)
try {
    Write-Host "PID=$PID PATH=$p"
    Start-Sleep -Seconds 30
} finally {
    $stream.Dispose()
    Remove-Item -LiteralPath $p -ErrorAction Stop
}
```

Console B: substitute actual displayed PID and GUID path. Process Explorer Ctrl+F searches handle or DLL names; choose exact path, inspect owning process and lower pane. Handle CLI needs appropriate access:
```powershell
handle.exe -?
handle.exe -p 1234 HBHandle-
handle.exe -a -p 1234
```

-p filters process name/PID; -a includes other handle object types; a name substring can match several objects. Observe during hold, then after disposal. No longer visible may mean closed, inaccessible or process ended. Never use Handle -c or Process Explorer Close Handle to bypass file locks; this can corrupt application state. A file path is not proof of a specific I/O operation: [16.07 Procmon](procmon-file-registry.md).

## 5. Process control and evidence

Close your test console normally. For a disposable uniquely identified child process, Start-Process -PassThru returns a process object; Wait-Process waits for exit, Stop-Process -Id exactPID -WhatIf previews a supported change. taskkill /pid PID requests termination, /t includes children, /f forces termination. Never target an image name shared with production, critical service, credential or security process, or blindly use /f /t. Service-aware shutdown belongs to SCM, not arbitrary process kill. Inspect target start time again before action. The current process disappearing doesn't prove a normal exit.

Security 4688 (Process Creation success) and 4689 (Process Termination success) depend on audit policy; Sysmon 1/5 if configured supply richer identity. A process creation log is not a live snapshot; no event may mean policy disabled, logs overwritten or collection gap. Correlate [17 logging](../../logging/docs/logging.md) and [18 collection](../../collection/docs/collection-complete.md). Lab acceptance: identify file owner in two tools, release handle normally, show live state versus history.

References: [tasklist](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/tasklist) · [taskkill](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/taskkill) · [Process Explorer](https://learn.microsoft.com/en-us/sysinternals/downloads/process-explorer) · [Handle](https://learn.microsoft.com/en-us/sysinternals/downloads/handle).
