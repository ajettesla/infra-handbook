# Windows internals implementation: drivers, kernel diagnostics, memory and tracing

**Chapter 02 · Further study 02.01 — Windows internals**

[Main lesson](internals-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order)

**Implementation project** · disposable Windows Server/client VM · no intentionally induced kernel crash · live test pending

Read [boot and performance](internals-complete.md), especially [the ordinary file-open story](internals-complete.md#follow-an-ordinary-file-open), before this implementation project. This chapter builds on that model by investigating drivers, memory and tracing rather than repeating startup and account-access labs. The OS is a layered execution system; diagnose the layer producing evidence before changing another layer.

## 1. User mode and kernel mode

**Call path from application to hardware.**

```mermaid
flowchart TD
    subgraph U["User mode"]
        A["Application"] --> N["Win32, .NET and ntdll"]
    end
    N -->|"System call"| E["Executive managers"]
    subgraph K["Kernel mode"]
        E --> S["Kernel scheduling and synchronization"]
        E --> I["I/O manager"]
        I --> D["Driver stacks"]
        D --> H["HAL and hardware interfaces"]
    end
    H --> P["Physical or virtual hardware"]
```

User-mode process has private virtual address space, handles, primary token, one or more threads and modules. Threads may impersonate a different token temporarily. Kernel-mode code runs with elevated processor privilege and may affect whole system. The Hardware Abstraction Layer hides aspects of hardware interrupts/architecture. I/O manager translates operations into requests to driver stacks; kernel driver faults can cause a bugcheck, while most user-mode faults affect a process.

A handle is an access-checked reference to an OS object (file, process, event, registry key). A DLL is mapped into process address space; a service may run in its own process or shared service host. A driver can be loaded as a kernel service, but not every service is a driver and not every driver has a process in Task Manager. Use driverquery, Get-CimInstance Win32_SystemDriver and Device Manager for driver state, not only Get-Process.

## 2. Device discovery, driver store and driver stacks

**PnP driver package and I/O stack.**

```mermaid
flowchart TD
    A["Bus enumerates device and hardware IDs"] --> B["PnP ranks applicable signed packages"]
    B --> C["DriverStore staging and INF selection"]
    C --> D["Start device and load driver stack"]
    D --> I["Application I/O request"]
    I --> M["I/O manager and IRP"]
    M --> F["Optional upper filter"]
    F --> U["Function driver"]
    U --> L["Optional lower filter and bus driver"]
    L --> H["Device"]
    H -->|"Completion"| M
```

Plug and Play (PnP) enumerates bus devices using hardware and compatible IDs. Setup chooses a ranked signed driver package matching IDs and policy. INF describes install metadata, catalog signs package, SYS/DLL contains implementation; driver store stages trusted package before binding to device. A DriverStore package's published name oem42.inf is local to machine and not necessarily actual original INF name. SetupAPI logs installation decisions. Device may exist but have no suitable installed driver, be disabled, or have a failed device start.

WDM defines driver model interfaces; KMDF supports kernel drivers with framework, UMDF supports applicable user-mode driver classes. A device stack can include bus driver, functional driver, upper/lower filters. I/O Request Packets (IRPs) carry requests down stack, completion propagates up. Interrupt service routines (ISR) handle hardware events; deferred procedure calls (DPC) defer follow-up work. High DPC/ISR time can affect responsiveness without one obvious high-CPU user app. Driver signing/code integrity and supported architecture protect kernel trust; do not disable Secure Boot, HVCI or driver signing as workaround.

## 3. Driver inventory and troubleshooting lab

Use elevated PowerShell or Command Prompt on disposable guest:

```powershell
Get-PnpDevice -PresentOnly | Select Status,Class,FriendlyName,InstanceId
Get-PnpDevice -PresentOnly | Where-Object Status -ne 'OK'
pnputil /enum-devices /connected
pnputil /enum-drivers
driverquery /v /fo table
Get-CimInstance Win32_PnPSignedDriver |
    Select DeviceName,DriverVersion,DriverProviderName,InfName,IsSigned
Get-CimInstance Win32_SystemDriver |
    Select Name,State,StartMode,PathName
Get-WinEvent -ListLog '*Kernel-PnP*','*CodeIntegrity*' -ErrorAction SilentlyContinue
```

PnPUtil /enum-drivers enumerates third-party driver packages, not every inbox driver. Switch availability varies with build; pnputil /? first. Device Manager devmgmt.msc > View by connection > device Properties > General status, Driver version/signature, Details hardware IDs/instance ID, Events. Compare device ID and INF with %windir%\inf\setupapi.dev.log:

```powershell
Get-Item "$env:windir\inf\setupapi.dev.log"
Get-Content "$env:windir\inf\setupapi.dev.log" -Tail 100
Get-WinEvent -FilterHashtable @{LogName='System';StartTime=(Get-Date).AddHours(-1)} -ErrorAction SilentlyContinue |
    Where-Object ProviderName -match 'Kernel-PnP|Service Control Manager|Disk|stor'
```

If code 28/no driver, verify exact hardware ID, OS builds/architecture and vendor signed package. Code 10/start failure may be device/driver/resource/firmware. Use a known spare nonessential virtual device, not boot disk, host adapter or sole console adapter, for optional change. Obtain approved matching package and verify signatures/catalog through vendor procedure. Record old version and usable rollback, backup VM if appropriate. Stage a specific INF:

```powershell
# Optional only, replace path with approved matching signed package.
pnputil /add-driver C:\LabDrivers\approved.inf
# Installation binds eligible matching devices, not necessarily every staged driver.
# pnputil /add-driver C:\LabDrivers\approved.inf /install
```

Do not blindly install all drivers under a directory. Staging success is not device start. Verify signed driver version, PnP status, device functionality and SetupAPI. Roll back via Device Manager > Driver > Roll Back Driver if available and compatible; otherwise reinstall approved previous package with console and validated recovery. Removing published INF can affect multiple devices; do not use /force /uninstall or delete DriverStore contents manually. On production, coordinate reboot, maintenance and vendor support.

## 4. Virtual memory: the distinctions

**Virtual page residency and backing.**

```mermaid
flowchart TD
    A["Process virtual address space"] --> B{"Address mapped and committed?"}
    B -->|No| C["Reservation or invalid access"]
    B -->|Yes| D{"Page currently resident?"}
    D -->|Yes| E["Read or write physical memory"]
    D -->|No| F["Page fault handled by memory manager"]
    F --> G{"Does resolution require disk I/O?"}
    G -->|No| H["Soft fault, no disk read"]
    G -->|Yes| I["Hard fault from backing storage"]
    H --> E
    I --> E
```

| Measure | Meaning |
|---|---|
| Virtual address space | Range process can address, not actual RAM |
| Reserved memory | Address range reserved, not necessarily committed |
| Committed memory | Backing is promised by system (RAM/pagefile capacity) |
| Commit charge/limit | Total committed demand vs system commitment capacity |
| Working set | Pages currently resident for process, includes potentially shared pages |
| Private bytes | Process private committed virtual memory, not necessarily resident |
| Available memory | Memory usable without expensive reclaim, includes standby/free components |
| Standby list | Cached pages reclaimable for new use |
| Paged pool | Kernel allocations that can be paged when appropriate |
| Nonpaged pool | Kernel allocations must remain resident |
| Page fault | Referenced page not currently accessible in working set; not necessarily disk I/O |

A hard page fault needs data from disk-backed storage (pagefile or mapped file), soft fault can be resolved without disk read. Large file cache or working set alone is not a leak. Pagefile provides commitment and crash dump support subject to settings; disabling it to "improve RAM" can cause commit failures and impair diagnostics. Large virtual reservation doesn't imply physical allocation. Handle count growth, private bytes growth, nonpaged pool growth and I/O time tell different stories.

## 5. Safe memory experiment

Use a fresh nonadmin PowerShell process on lab VM with ample free memory. Record baseline and start process ID; allocate at most 32 MiB and touch one byte per page to encourage presence. Do not repeatedly allocate to exhaustion. In separate console inspect system memory and process stats; localized counter names vary.

```powershell
Get-CimInstance Win32_OperatingSystem | Select TotalVisibleMemorySize,FreePhysicalMemory,TotalVirtualMemorySize,FreeVirtualMemory
Get-Process -Id $PID | Select Id,WorkingSet64,PrivateMemorySize64,VirtualMemorySize64,Handles,CPU
Get-Counter -ListSet Memory | Select -ExpandProperty Paths
Get-Counter '\Memory\Available MBytes','\Memory\Committed Bytes','\Memory\Commit Limit' -SampleInterval 1 -MaxSamples 5
```

In first new console:

```powershell
$before = Get-Process -Id $PID
$before | Select Id,WorkingSet64,PrivateMemorySize64,VirtualMemorySize64
$buffer = [byte[]]::new(32MB)
for ($i=0; $i -lt $buffer.Length; $i+=4096) { $buffer[$i] = 1 }
Get-Process -Id $PID | Select Id,WorkingSet64,PrivateMemorySize64,VirtualMemorySize64
Read-Host 'Observe process working set and commit in second console, then Enter'
$buffer = $null
[GC]::Collect()
[GC]::WaitForPendingFinalizers()
Get-Process -Id $PID | Select Id,WorkingSet64,PrivateMemorySize64,VirtualMemorySize64
```

Garbage collection may keep managed heap committed and OS working set may not immediately shrink. Exiting this dedicated process is the definitive release of its private allocations. This proves accounting changes, not memory leak algorithm. Use Task Manager Details memory columns, Resource Monitor resmon.exe > Memory (commit, working set, hard faults/sec), Performance Monitor perfmon.exe with trend collection. VMMap shows process regions; RAMMap shows system physical memory usage; PoolMon (WDK tools) groups kernel pool tags. Obtain approved Microsoft Sysinternals/WDK tools and inspect licenses. Do not use RAMMap empty lists as routine tuning; it changes cache behavior and may hurt performance. For a suspected leak collect baseline and repeated samples under comparable workload, correlate private bytes/handle/pool tags and validate after appropriate app/driver fix.

```powershell
Get-Counter '\Memory\Pool Paged Bytes','\Memory\Pool Nonpaged Bytes','\Memory\Pages Input/sec' -SampleInterval 2 -MaxSamples 5
Get-Process | Sort-Object PrivateMemorySize64 -Descending |
    Select-Object -First 10 Name,Id,PrivateMemorySize64,WorkingSet64,Handles
```

Counters vary by language; Get-Counter -ListSet * enumerates exact names. Pages Input/sec is not a pure pagefile count. Compare trends, not arbitrary single thresholds.

## 6. ETW, WPR and WPA trace project

Event Tracing for Windows (ETW) providers emit typed events. Sessions collect buffers to real-time consumers or ETL files. Windows Event Log channels are one consumer/path; not all ETW events persist as event logs. WPR controls recording profiles, WPA analyzes ETL timeline and stacks. Kernel scheduling, disk I/O, DPC and process lifetime can be correlated with user events. Trace overhead and sensitive data require bounded collection.

On approved VM, install Windows Performance Toolkit (ADK option) for WPA if absent; wpr.exe may be inbox. Check existing sessions; don't stop another operator's trace. Collect 15-30 second benign workload only, dedicated folder and enough free disk.

```powershell
Get-Command wpr.exe -ErrorAction Stop
wpr -profiles
wpr -status
New-Item -ItemType Directory -Path C:\LabTrace -ErrorAction Stop
wpr -start GeneralProfile -filemode
```

Verify WPR started, if GeneralProfile not listed choose documented available profile. During trace, open Task Manager, read a known lab file or use controlled memory experiment, record time. Then:

```powershell
wpr -stop C:\LabTrace\baseline.etl
Get-Item C:\LabTrace\baseline.etl | Select Name,Length,LastWriteTime
wpr -status
```

If your own session must be aborted, use wpr -cancel only after verifying ownership. In WPA open ETL, use System Activity/Processes, CPU Usage (Sampled), Disk Usage and available DPC/ISR graphs; zoom to known time interval; group by process/thread/module/stack; load trusted symbols with matching builds where available. CPU sample count indicates sampled execution, not exact request latency; disk queue/read/write and stack correlate. Record hypothesis, evidence and independent follow-up test. Trace may contain paths, identifiers and content depending on providers, protect and clean according to policy.

## 7. Crash dumps and WinDbg (analysis only)

Bugcheck occurs when kernel cannot safely continue. Kernel dump types include small, kernel, automatic, active and complete depending on build/settings; dumps vary in data captured and backing requirements. User-mode dumps of a single process are different. Inspect system recovery configuration:

```powershell
Get-CimInstance Win32_OSRecoveryConfiguration | Format-List *
Get-Item "$env:windir\MEMORY.DMP" -ErrorAction SilentlyContinue
Get-ChildItem "$env:windir\Minidump" -ErrorAction SilentlyContinue
Get-WinEvent -FilterHashtable @{LogName='System';Id=1001} -MaxEvents 10 -ErrorAction SilentlyContinue |
    Select TimeCreated,ProviderName,Message
```

Event 1001 is used by multiple providers; verify provider and message. Event 41 Kernel-Power means prior shutdown wasn't clean, not proof defective PSU. System Properties > Advanced > Startup and Recovery controls dump settings; verify free disk, pagefile and type per documented support before altering. For this lab use an approved existing benign dump or an organization-authorized sanitized training dump; do not deliberately bugcheck computer. Treat full dumps as highly sensitive—they may contain secrets, application data and identifiers. Store secure, do not upload publicly.

Open dump in WinDbg File > Open dump file. Use trusted symbol source, store cache in approved folder, if offline use matching symbols. Debugger commands:

```text
.symfix
.reload
!analyze -v
.bugcheck
kv
lm
!thread
```

Some commands need kernel dump and data absent from small dumps. !analyze -v suggests a hypothesis, not proof a named driver is root cause. Compare stop code parameters, stack, module version/timestamp, hardware evidence and reproduction. For user-mode crash use .ecxr and stack when available; command semantics depend on dump type. Driver Verifier stresses drivers, can cause boot loops/bugcheck and is not a normal production diagnostic. Only a separate dedicated vendor-guided test with recovery console and backup, targeted drivers, verified disable plan; not enabled in this project.

## 8. Trouble-to-evidence map

| Symptom | Start with | Deeper |
|---|---|---|
| Peripheral absent | PnP IDs/status, SetupAPI | driver match, bus, firmware, code integrity |
| Driver load fails | System/CodeIntegrity logs, signature | driver stack/vendor compatibility |
| App unresponsive | Task Manager, wait chain, process counters | WPR/WPA, approved process dump |
| High system latency | CPU/DPC, disk latency | ETW timeline and driver stacks |
| Memory low | Available + commit + process private bytes | VMMap, RAMMap, pool tags |
| Bugcheck | Dump metadata, event provider | symbol-matched analysis and repeated evidence |

Cleanup: close memory test process, preserve approved ETL and notes, remove only lab trace files if permitted; roll back optional driver via supported tools and verify device. Do not alter dump policy, system caches or driver verification automatically.

**Acceptance:** inventory identifies exact driver, bounded allocation observed and released, short ETL captured and correlated with workload, optional existing dump classified. Live test pending.

References: [PnPUtil syntax](https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/pnputil-command-syntax) · [WPR introduction](https://learn.microsoft.com/en-us/windows-hardware/test/wpt/introduction-to-wpr) · [WinDbg kernel dump analysis](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/analyzing-a-kernel-mode-dump-file-with-windbg).
