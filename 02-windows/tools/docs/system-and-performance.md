# Windows built-in tools — system, process, memory, disk and performance

**Chapter 16 — Diagnostic tools**

[← 15 Windows Server roles](../../server-roles/docs/server-roles-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [17 Windows logging and auditing →](../../logging/docs/logging.md)

For hands-on command practice, see [Chapter 03 — terminal process and service workflows](../../powershell/docs/powershell-complete.md#71-processes-services-and-background-work).

**Start the companion lessons in order:** [Numbered chapter index](../../16-tools/README.md). The following pages build from basic snapshots to deeper tracing: [16.01 Network diagnostics](network-diagnostics.md), [16.02 Sysinternals overview](sysinternals.md), [16.03 Netsh](netsh.md), [16.04 Processes and handles](process-and-handles.md), [16.05 Resource and memory analysis](resource-memory.md), [16.06 PerfMon](performance-counters.md), [16.07 Procmon](procmon-file-registry.md), [16.08 Socket and packet tools](socket-packet-tools.md), [16.09 ETW, WPR and WPA](etw-wpr-wpa.md), [16.10 Autoruns and signatures](autoruns-integrity.md), [16.11 Device diagnostics](system-device-diagnostics.md), [16.12 Crash dumps](crash-dump-debugging.md) and [16.13 Operations](diagnostic-operations.md).

> Draft; Windows Server 2022/2025 and Windows 11; desktop tools may need Desktop Experience or remote management computer. Read-only unless explicitly stated. Live Windows lab pending.

## 1. What tool answers what question?

**Built-in diagnostic tool selection.**

```mermaid
flowchart TD
    A["User reports a slow or failing system"] --> B{"First question"}
    B -->|Which process?| T["Task Manager"]
    B -->|Which connection or file?| R["Resource Monitor"]
    B -->|What changed over time?| P["Performance Monitor"]
    B -->|What error was recorded?| E["Event Viewer"]
    B -->|Which device or driver?| D["Device Manager"]
    B -->|What system build and hardware?| S["System Information"]
    T --> V["Verify specific symptom before changing system"]
    R --> V
    P --> V
    E --> V
    D --> V
    S --> V
```

A Windows administrative tool is a view into an operating-system subsystem. GUI, PowerShell and command-line views may use the same underlying API but display different time ranges. A snapshot of a running process is not a historical log. Start with one question, choose the correct view, record host, UTC time, PID plus process start time, and compare independent evidence.

| Tool / Run command | Purpose | Alternative / related evidence |
|---|---|---|
| Task Manager (taskmgr.exe) | current processes, utilization, startup apps, users, services, details | Get-Process, tasklist /svc |
| Resource Monitor (resmon.exe) | real-time CPU, memory, disk paths, network sockets by process | Get-Counter, Get-NetTCPConnection, Get-Process |
| Performance Monitor (perfmon.msc or perfmon.exe) | configurable time-series counters | Get-Counter, logman, typeperf, Import-Counter |
| Reliability Monitor (perfmon /rel) | timeline of reliability/failure reports on supported systems | Application log, Windows Error Reporting |
| System Information (msinfo32.exe) | hardware, firmware, OS, drivers and environment | Get-ComputerInfo, systeminfo |
| System Configuration (msconfig.exe) | diagnostic boot configuration | bcdedit read-only, boot logs; do not casually change boot |
| Device Manager (devmgmt.msc) | hardware/driver enumeration and status | Get-PnpDevice, pnputil /enum-devices, driverquery |
| Computer Management (compmgmt.msc) | local users, event viewer, shared folders, disks, tasks/services | relevant role cmdlets |
| Disk Management (diskmgmt.msc) | devices, volumes, partitions | Storage module |
| Event Viewer (eventvwr.msc) | persisted event channels, XML, filters, saved logs | Get-WinEvent, wevtutil |
| Services (services.msc) | registrations, start/stop, account, recovery | Get-Service, sc.exe |
| Task Scheduler (taskschd.msc) | trigger/action/principal/history | ScheduledTasks, schtasks.exe |
| Registry Editor (regedit.exe) | configuration keys/values/ACLs | reg.exe, Registry provider |
| MMC (mmc.exe) | host for management snap-ins | Add/remove snap-in; scope local or supported remote |
| System Properties (sysdm.cpl) | computer/domain name, advanced settings, environment | Get-CimInstance, approved management |
| Windows Security / wf.msc | endpoint protection / firewall | Get-MpComputerStatus, NetSecurity |
| Windows Memory Diagnostic (mdsched.exe) | memory diagnostic at reboot | planned standalone maintenance only |
| Windows Recovery Environment | startup repair, recovery console, restore workflows | approved recovery runbook; prepare keys and backups |
| Windows Admin Center (optional) | supported browser management of servers | Windows Admin Center must be installed/configured separately |
| WPR/WPA (optional Windows Performance Toolkit) | ETW recording and deep trace analysis | logman, tracerpt; WPA typically separate install |
| Sysinternals (optional) | deeper process, network, memory, registry inspection | [Sysinternals reference](sysinternals.md) |

Use Windows+R on Desktop Experience or run corresponding command in PowerShell. Server Core may not contain the GUI; use commands or approved remote management. MMC snap-ins may require RSAT installed on the management computer. Do not assume visibility of a button means authorization to modify production systems.

### 1.1 Native terminal equivalents for Linux learners

| Linux question / utility | Windows native or approved tool |
|---|---|
| ps, top, htop | tasklist, Get-Process, Task Manager, PerfMon |
| lsof, fuser | Process Explorer, Handle, Resource Monitor; do not force close |
| free, vmstat | Get-Counter Memory, Task Manager, RAMMap/VMMap |
| iostat, iotop | Get-Counter PhysicalDisk, Resource Monitor, WPR |
| ss, netstat | Get-NetTCPConnection, Get-NetUDPEndpoint, netstat, TCPView |
| ip, arp, route | NetTCPIP, Get-NetAdapter, Netsh |
| tcpdump | Pktmon, approved Npcap/Wireshark |
| strace (approximate) | Procmon file/registry/process operations; not all syscalls |
| perf / ftrace (approximate) | ETW, WPR and WPA |
| dmesg / journalctl | Event Viewer, Get-WinEvent, wevtutil (different architecture) |
| systemctl | Get-Service, sc.exe, role-specific commands |
| lspci, lsusb, lsmod | Device Manager, PnPUtil, driverquery, CIM (different device model) |
| gdb / core dump | WinDbg / ProcDump, supported dump formats |

These are equivalents by question, not identical kernel interfaces. Each dedicated lesson explains the observation point and command options.

## 2. Task Manager: first live work view

Open taskmgr.exe (Ctrl+Shift+Esc). Processes groups applications and background/system tasks; Details exposes PID, executable and optional columns such as user, command line, CPU time, handles, threads, platform and elevated. Performance graphs show aggregate CPU, memory, storage, network and GPU where available. Users summarizes sessions; Services maps service names to PIDs (one PID can host multiple). Startup apps lists supported user startup mechanisms, not every auto-start location.

### Exercise

1. Open a normal Windows PowerShell console and run the first block; record PID and StartTime.
2. In Task Manager Details sort by PID, locate the exact process, add relevant columns by right-clicking header and choosing Select columns. Verify name, user and PID. Inspect Performance for host memory and CPU.
3. Switch to Services and find W32Time (if running); Go to details sees the host PID, not necessarily a unique service process. Compare CIM.
4. Close the tool. Do not terminate an arbitrary process, analyze a wait chain on a sensitive workload or create dumps without explicit approval; dumps may contain credentials.

```powershell
Get-Process -Id $PID | Select Id,ProcessName,StartTime,CPU,Handles,WorkingSet64,PrivateMemorySize64
tasklist.exe /svc
Get-CimInstance Win32_Service -Filter "Name='W32Time'" | Select Name,State,ProcessId,StartName
```

Read [16.04 process and handle tools](process-and-handles.md) for deeper command parameters, token/handle inspection and wait states. CPU from Get-Process is cumulative processor-seconds, not instantaneous percentage. A process ID is reused; identify the instance by host, PID and start time.

## 3. Resource Monitor — find what a process actually does

Open resmon.exe. Overview shows CPU, Disk, Network and Memory together; expand panes or select a process checkbox to filter relevant views. Values refresh; some protected process details require elevation. Resource Monitor samples local live activity, not full packet capture and not a stored event history.

### CPU tab

Processes lists Image, PID, status, threads, CPU and average CPU; Services maps service name/PID to runtime. Associated Handles identifies named kernel objects (files, Registry objects etc. where visible); Associated Modules lists loaded DLLs. A file handle held open is not proof of reading/writing at that moment. A PID hosting several services cannot by itself attribute a particular request to one service.

### Memory tab

| Field | Meaning |
|---|---|
| Commit (KB) | committed virtual memory for a process |
| Working Set (KB) | pages resident in physical RAM |
| Shareable / Private | pages that can be shared vs private resident pages |
| Hard Faults/sec | retrieval of nonresident pages from backing storage; not necessarily hardware faults |
| Hardware Reserved, In Use, Modified, Standby, Free | different physical memory categories |

High working set alone is not a leak: compare repeated samples, commit trend, available memory and workload. Standby memory is usable cache. High hard faults with low available memory and disk delay can indicate pressure; confirm counters before changing pagefile or restarting.

### Disk tab

Processes with Disk Activity includes read/write/total bytes/sec. Disk Activity gives file path, PID, read/write rates, total and response time; Storage shows logical/physical activity and queue. A path is an observed disk I/O target, not a proof of user intent or complete file-access audit. Slow I/O may involve storage contention, network storage, cache or workload design. Filter the selected PowerShell PID, read a known lab file, and compare timestamps.

### Network tab

Processes with Network Activity shows Send/Receive/Total B/sec. Network Activity shows remote addresses associated with process traffic. TCP Connections shows local address/port, remote address/port, PID and where available latency and packet loss. Listening Ports includes local address, port and protocol, process and display of firewall status. A listening port is not a successful remote connection; UDP is connectionless and does not have TCP Established state. Loopback may not appear in all traffic-rate summaries. Use [network diagnostic tools](network-diagnostics.md) for a reproducible connection lab.

### Follow one small file and process

```powershell
$sample = Join-Path $env:TEMP ('HandbookResource-' + [guid]::NewGuid().ToString('N') + '.txt')
$pidForLab = $PID
Get-Process -Id $pidForLab | Select Id,ProcessName,StartTime
try {
    1..8 | ForEach-Object {
        Add-Content -LiteralPath $sample -Value ('row {0}' -f $_)
        $null = Get-Content -LiteralPath $sample
        Start-Sleep -Seconds 1
    }
} finally { Remove-Item -LiteralPath $sample -ErrorAction Stop }
```

While running observe the PowerShell PID and file path. Resource Monitor may not show every tiny cached I/O; absence is not proof no file operation occurred. Use Procmon in a separately authorized bounded trace for detailed per-operation evidence.

Read [16.05 memory and resources](resource-memory.md) for RAMMap, VMMap and a bounded allocation exercise.

## 4. Performance Monitor — samples over time

Performance counters describe a category/object, counter and instance. \Processor(_Total)\% Processor Time, \Memory\Available MBytes, \PhysicalDisk(_Total)\Avg. Disk sec/Transfer, \System\Processor Queue Length and \Network Interface(*)\Bytes Total/sec measure different resources and units. An average disk second value of 0.020 is 20 ms, not 20 seconds. Some names vary by language, hardware and Windows version. Use Get-Counter -ListSet first.

1. Open perfmon.msc → Monitoring Tools → Performance Monitor.
2. Click +, select local computer, add relevant counter, choose instance, observe legend/time scale. Use several correlated measures, not one spike.
3. Under Data Collector Sets → User Defined → New → Data Collector Set, choose Create manually, Performance counter, add a small group of counters, choose 5-second interval and approved private output folder. Review identity, stop condition and disk use. Start for one minute, stop, open Reports or saved BLG. Delete only the lab set after preserving results.
4. Compare normal vs workload period. Record sample interval, scale, unit and instance. Use a longer baseline for production. Do not leave an unrestricted collector running.

```powershell
Get-Counter -ListSet 'Memory','Processor','PhysicalDisk'
Get-Counter -Counter '\Memory\Available MBytes','\Processor(_Total)\% Processor Time' -SampleInterval 2 -MaxSamples 5
typeperf.exe "\Memory\Available MBytes" -sc 3
logman.exe query
```

English counter paths are examples; use localized displayed names. For a CLI collector use a unique lab set and existing approved output directory:

```powershell
$name = 'HandbookPerf-' + [guid]::NewGuid().ToString('N')
$dir = Join-Path $env:LOCALAPPDATA $name
New-Item -ItemType Directory -Path $dir | Out-Null
$out = Join-Path $dir 'sample.blg'
logman.exe create counter $name -c '\Memory\Available MBytes' '\Processor(_Total)\% Processor Time' -si 00:00:05 -rf 00:00:30 -f bin -o $out
if ($LASTEXITCODE -ne 0) { throw 'Create failed; inspect local counter names or rights' }
try {
    logman.exe start $name
    if ($LASTEXITCODE -ne 0) { throw 'Start failed' }
    Start-Sleep -Seconds 35
    logman.exe query $name
} finally {
    # Only the created collector; it may already be stopped by -rf.
    logman.exe stop $name
    logman.exe delete $name
}
Get-ChildItem -LiteralPath $dir -Filter '*.blg' | ForEach-Object {
    Import-Counter -Path $_.FullName | Select-Object -First 1
}
```

Requires supported collector permissions. BLG is counter data, not event log EVTX. Keep or remove private output per retention rules. For workload capture, use [WPR/WPA and Sysinternals](sysinternals.md) where aggregate metrics are insufficient.

Read [16.06 counter architecture and background Data Collector Sets](performance-counters.md) for command flags, data conversion, retention and measured diagnosis.

## 5. System inventory, reliability and devices

```powershell
Get-ComputerInfo -Property WindowsProductName,OsBuildNumber,WindowsInstallationType
Get-CimInstance Win32_OperatingSystem | Select Caption,Version,LastBootUpTime
Get-CimInstance Win32_Processor | Select Name,NumberOfCores,NumberOfLogicalProcessors
Get-CimInstance Win32_PhysicalMemory | Select Capacity,Speed
Get-PnpDevice -PresentOnly | Group-Object Status
driverquery.exe /v /fo table
pnputil.exe /enum-drivers
```

System Information can show UEFI, Secure Boot and virtualization-based security state where supported. Device Manager hardware ID, driver publisher/version and status code help localize failures; a driver in inventory may not be currently loaded. Check System and device-specific event channels before deciding to change drivers. Reliability Monitor correlates application failures and installations over dates; confirm actual events/time, not just graph score.

SFC /verifyonly and DISM /Online /Cleanup-Image /CheckHealth are supported inspection operations but can consume resources. Repair options, reboot diagnostics, firmware, driver changes and boot configuration belong in approved recovery windows. See [basics](../../basics/docs/01-server-basics.md), [internals](../../internals/docs/internals-complete.md) and [recovery](../../recovery/docs/recovery-complete.md).

Read [16.11 device diagnostics](system-device-diagnostics.md) and [16.12 crash debugging](crash-dump-debugging.md) for driver and dump evidence.

## 6. Administration consoles by role

| Console | Run command | Linked book |
|---|---|---|
| Local Users and Groups, Local Security Policy | lusrmgr.msc, secpol.msc | [accounts](../../accounts/docs/accounts-complete.md) |
| Group Policy Editor and Management | gpedit.msc, gpmc.msc (RSAT) | [AD DS](../../active-directory/docs/active-directory-complete.md) |
| AD Users and Computers / Sites and Services / Domains and Trusts | dsa.msc, dssite.msc, domain.msc | [AD DS](../../active-directory/docs/active-directory-complete.md) |
| AD Administrative Center, ADSI Edit | dsac.exe, adsiedit.msc | [AD DS](../../active-directory/docs/active-directory-complete.md) |
| DNS, DHCP | dnsmgmt.msc, dhcpmgmt.msc | [networking](../../networking/docs/networking.md) |
| Certificate stores, CA, templates, enterprise PKI | certmgr.msc, certlm.msc, certsrv.msc, certtmpl.msc, pkiview.msc | [AD CS](../../certificates/docs/certificates-complete.md) |
| AD FS management | adfsmgmt.msc | [AD FS](../../ad-fs/docs/ad-fs-complete.md) |
| IIS, NPS | inetmgr.exe, nps.msc | [server roles](../../server-roles/docs/roles-operations.md) |
| Hyper-V, cluster | virtmgmt.msc, cluadmin.msc | [server roles](../../server-roles/docs/roles-operations.md) |
| DFS, FSRM, print | dfsmgmt.msc, fsrm.msc, printmanagement.msc | [storage](../../storage/docs/storage-complete.md) |
| Windows Server Backup | wbadmin.msc | [recovery](../../recovery/docs/recovery-complete.md) |
| WSUS | wsus.msc (where installed) | [WSUS](../../server-roles/docs/wsus-update-management.md) |
| RRAS, WDS, Network Load Balancing | rrasmgmt.msc, wdsmgmt.msc, nlbmgr.exe | [15 Server roles](../../15-server-roles/README.md) |

Install only required role management tools with approved ServerManager/RSAT features. A DC does not have the same normal local user management as a member. For each tool record actual scope, current user, provider/role and proof. MMC can connect to remote nodes; verify the target before a change.

Next: [16.01 network diagnostic workflow](network-diagnostics.md), then [16.13 complete diagnostic workflow](diagnostic-operations.md) after all companions.

References: [Performance Monitor troubleshooting](https://learn.microsoft.com/troubleshoot/windows-server/performance/troubleshoot-performance-problems-in-windows), [Get-Counter](https://learn.microsoft.com/powershell/module/microsoft.powershell.diagnostics/get-counter), [logman](https://learn.microsoft.com/windows-server/administration/windows-commands/logman), [Windows commands](https://learn.microsoft.com/windows-server/administration/windows-commands/windows-commands).
