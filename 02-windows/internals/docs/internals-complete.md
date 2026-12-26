# Windows Internals: Boot, Processes and Performance

**Chapter 02 — Windows internals**

[← 01 Installation and Windows basics](../../basics/docs/01-server-basics.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [03 PowerShell →](../../powershell/docs/powershell-complete.md)

**Further study:** [Drivers, kernel diagnostics and memory](kernel-drivers-memory.md). See the course map for prerequisites; complete the main path first if these labs require later chapters.

> **Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

This chapter provides a complete guide to Windows internals, from boot through process life cycle to performance monitoring. Follow one realistic problem from power-on to a running service, understanding every stage along the way.

## 0. The operating system beneath services and authentication

An operating system manages CPU execution, memory, devices, files, users, security and communication. Windows separates privileged kernel code from ordinary user-mode programs. Even an elevated administrator application remains a user-mode process; it requests kernel operations through documented interfaces.

**User-mode and kernel-mode responsibilities.**

```mermaid
flowchart TD
    subgraph U["User mode"]
        A["Application, PowerShell, service or LSASS"]
        A --> B["Win32 APIs, RPC and system libraries"]
    end
    B -->|"System call for kernel work"| K["Kernel executive"]
    subgraph M["Kernel mode"]
        K --> S["Scheduler and memory manager"]
        K --> O["Object manager and security reference monitor"]
        K --> I["I/O manager"]
        I --> F["File system, network and device drivers"]
    end
    F --> H["Hardware or virtual devices"]
```

| Component | Responsibility |
|---|---|
| Kernel and scheduler | Schedule threads for CPU time, coordinate execution and interrupts |
| Memory manager | Virtual addresses, physical pages, mapping, paging and committed memory |
| Object manager | Represents OS objects (processes, files, events) and manages handles |
| Security reference monitor | Enforces relevant access checks in kernel; LSA manages user-mode security and login policy |
| I/O manager and drivers | Route read/write operations to file systems, devices and network drivers |
| Service Control Manager | User-mode service registration, control and status; not a kernel scheduler |
| LSASS | Hosts local security authority functions; not a directory database on every workstation |

A **process** is a running program with its own address space, handles and primary access token. A **thread** is an execution path inside a process; it may temporarily use an impersonation token [identity used on behalf of another caller]. A **handle** is a reference to an OS object with specified access rights. A PID identifies the running instance, not the executable forever.

When PowerShell reads a file, an API requests a file handle using the current effective security context. Windows checks requested rights against the file's security descriptor [metadata with the owner, access rules and audit/system rules], then routes approved I/O through the file system and storage stack. A network share adds SMB and a remote server access check. The program does not write directly to disk hardware.

### Memory and CPU interpretation

- Working set: memory pages currently resident in RAM for the process; shared pages can appear in more than one process's working set.
- Private bytes: committed private virtual memory, not necessarily currently resident in RAM.
- Commit: memory commitments supported by RAM or paging files; compare system commit charge with commit limit.
- Page fault: memory page lookup requiring resolution; many are resolved without disk access. Hard faults require retrieval from storage, which may be a mapped file or pagefile.
- CPU usage: time spent executing threads over a sampling interval. A thread waiting for I/O may be slow with little CPU usage.

```powershell
Get-Process -Id $PID | Select-Object Id,ProcessName,Handles,CPU,WorkingSet64,PrivateMemorySize64
(Get-Process -Id $PID).Threads | Select-Object -First 5 Id,ThreadState
Get-CimInstance Win32_OperatingSystem | Select-Object TotalVisibleMemorySize,FreePhysicalMemory
Get-CimInstance Win32_Service | Where-Object ProcessId -eq $PID
Get-Counter '\Memory\Committed Bytes','\Memory\Commit Limit','\Processor(_Total)\% Processor Time' -SampleInterval 2 -MaxSamples 3
```

Performance counter paths are localized on non-English installations; browse available sets with `Get-Counter -ListSet *`. CPU in Get-Process is accumulated processor seconds, not the same measure as sampled percentage. The last CIM service query can legitimately return nothing: the PowerShell process is not necessarily a registered service.

### From operation to log

An operation is not automatically an event. A provider [component publishing diagnostic data] emits an event when its instrumentation and settings permit it. ETW (Event Tracing for Windows) provides event infrastructure; event logs store selected provider events in configured channels. Security auditing also requires relevant policy and sometimes an object's SACL. See [Windows logging](../../logging/docs/logging.md). Correlate PID plus host, process start time and event time; PIDs can be reused.

## 1. From Power-On to the First Desktop

**Modern UEFI Windows boot path.**

```mermaid
flowchart TD
    F["UEFI firmware and boot entry"] --> B["Windows Boot Manager and BCD"]
    B --> L["Windows OS loader"]
    L --> K["Kernel, HAL and boot drivers"]
    K --> S["Session Manager"]
    S --> W["Wininit and system processes"]
    W --> M["Service Control Manager and LSA"]
    S --> G["Interactive session and Winlogon"]
    G --> A["Authentication"]
    A --> D["User shell or desktop"]
```

### Goal

Locate a startup problem and connect a running service to its process, CPU, memory and disk activity. Build a startup timeline and separate a planned restart from an unexpected power loss.

### Record the OS and initial boot state

A Server Core guest can run a healthy directory service with no Explorer desktop. Its boot, service session and interactive logon are separate milestones. For the [initial installation](../../basics/docs/01-server-basics.md), record edition, installation type, build, activation and installed features independently. Use Windows 11 Pro for domain labs and Server 2022 for roles. Treat Windows 10, Server 2016/2019 and newer builds as compatibility cases. Check servicing status and installed capabilities before copying policy or expecting a channel.

```powershell
Get-ComputerInfo -Property WindowsProductName,WindowsInstallationType,OsBuildNumber
Get-CimInstance Win32_OperatingSystem | Select-Object Caption,Version,LastBootUpTime
cscript.exe //Nologo "$env:windir\system32\slmgr.vbs" /xpr
Get-ChildItem Env: | Where-Object Name -in 'SystemRoot','COMPUTERNAME','USERDOMAIN','PROCESSOR_ARCHITECTURE'
Get-WindowsFeature | Where-Object Installed
```

Use the last command on Server with ServerManager. Use `Get-WindowsOptionalFeature -Online` in an elevated client shell. A process inherits a copy of environment variables at launch. Compare the current shell with a fresh one after a change. Avoid exporting all environment variables because they may contain credentials.

### Localize a Boot Problem

| Stage | Mechanism and evidence | Next safe check |
|---|---|---|
| **Firmware** | BIOS starts legacy boot code. UEFI selects an EFI application. Secure Boot validates trusted boot components | Check VM firmware, boot disk order and `msinfo32.exe`. `Confirm-SecureBootUEFI` requires suitable firmware and elevation |
| **Boot manager** | Windows Boot Manager reads BCD [boot configuration data] and selects a loader. On UEFI this is normally winload.efi for a normal start | Read `bcdedit.exe /enum "{current}"`. A missing disk controller driver can make the system volume unavailable |
| **Loader and kernel** | Loader brings in the kernel and initial drivers. Trusted Boot verifies successive startup components. ELAM [early launch antimalware] evaluates boot drivers. Measured Boot records measurements using the TPM [trusted platform module] for later checking | Review `Get-Tpm` and boot/CodeIntegrity evidence. Record recovery key custody before considering firmware changes |
| **Services** | Session Manager starts system sessions. Service Control Manager evaluates service types, triggers and dependencies | Compare System 7000, 7001, 7009, 7031 and application logs. A timeout is a symptom |
| **User** | A credential provider gathers input, LSASS checks identity, a profile loads and the interactive shell starts | Compare Security 4624 with User Profile Service and GroupPolicy logs. A successful logon can precede a broken desktop |

Secure Boot checks trusted startup signatures. Trusted Boot continues validation inside Windows. ELAM [early-launch antimalware] classifies early drivers. Measured Boot records measurements in the TPM [protected hardware or virtual security component] so another system can evaluate the startup state. Recording a measurement and blocking an untrusted component are separate actions. BitLocker can depend on those measurements. Before planned firmware changes, confirm the recovery key is available outside the VM.

#### Read-Only Lab

Open `msinfo32` and record BIOS Mode, Secure Boot State and installed memory. In an administrator console compare `Get-Tpm`, `Get-Disk` and `reagentc /info`. The last command checks Windows Recovery Environment registration. If a normal boot fails, use Startup Repair from recovery first, review recent updates and drivers, and confirm volume letters inside recovery. Safe Mode loads fewer drivers and services. A successful Safe Mode start narrows the cause without identifying a particular driver. Avoid changing BCD on the only working copy.

### Follow an Ordinary File Open

A process supplies a virtual address space, executable image, handles [references to open objects] and a security token. Its threads execute instructions. An application calls a Windows API, often through a DLL [shared library]. A system call crosses into kernel mode. Windows Executive managers implement functions such as object naming, security, memory and I/O. The kernel schedules threads. The HAL [hardware abstraction layer] separates machine-specific details. Filesystem, filter and device drivers take part in an I/O request.

An allowed open returns a handle with a granted access mask [the permitted operations]. The effective process or thread token supplies SIDs [security identifiers] and privileges; the file's security descriptor supplies its owner and DACL [discretionary access control list, the ordered permission rules]; the SACL [system access control list] contains audit and other system rules. A later write uses the handle's granted rights. Changing the DACL generally does not revoke rights on an already-open handle. A new open is checked against the current permissions; operation-specific security checks and other restrictions may still apply. Read [the accounts permission check](../../accounts/docs/accounts-complete.md#3-read-a-security-descriptor) for the exact ACE [access control entry] order and token behavior.

```mermaid
flowchart LR
    A["Application asks to open file"] --> B["Token + requested rights"]
    D["File security descriptor"] --> C{"Access check"}
    B --> C
    C -->|Granted| H["Handle with granted rights"]
    C -->|Denied| X["Access denied"]
    H --> I["Read or write within handle rights"]
    D --> N["DACL later changes"]
    N --> R["New open uses current DACL"]
```
 A handle number can be reused. Compare host, process lifetime, logon ID, object and time across 4656, 4663 and 4658. A DLL loaded into the process shares that process's context. It has no separate PID simply because it is a distinct file.

Virtual address space may be backed by files, RAM or paging storage. Working set measures pages currently resident. Commit measures promised backing for committed memory. A page fault can be satisfied without disk access. Compare available memory, committed bytes, page reads and disk time before attributing slow response to the page file.

### Recognize the Process Family

| Process | Normal job and useful distinction |
|---|---|
| **System, smss.exe** | Kernel work and Session Manager. Some startup parents exit early |
| **csrss.exe, wininit.exe** | Windows subsystem work in sessions, then system-session initialization by wininit |
| **winlogon.exe, LogonUI.exe** | Interactive session and credential UI. Multiple interactive sessions can produce multiple instances |
| **lsass.exe, services.exe** | Local security and authentication, and service control. Use supported security logs and service queries |
| **svchost.exe, taskhostw.exe** | Host groups of services or task components. Identify hosted workload before attributing behavior |
| **explorer.exe, dwm.exe** | User shell and desktop composition. Check session owner |
| **spoolsv.exe, WmiPrvSE.exe** | Printing and WMI provider hosting. Check print queue or WMI Activity |
| **dllhost.exe, conhost.exe, RuntimeBroker.exe** | COM component host, console host and app permission broker. Check parent and session |
| **MsMpEng.exe** | Defender Antivirus engine where active. Protected process details can be inaccessible |

```powershell
Get-CimInstance Win32_Process |
    Where-Object Name -in 'explorer.exe','svchost.exe','WmiPrvSE.exe','powershell.exe' |
    Select-Object Name,ProcessId,ParentProcessId,SessionId,CreationDate,ExecutablePath
tasklist.exe /svc
Get-Process -Id $PID | Select-Object Id,Handles,WorkingSet64,PrivateMemorySize64
[Environment]::Is64BitOperatingSystem
[Environment]::Is64BitProcess
```

Find your own shell. Compare its start time to the supposed parent's. A newer parent with the same number indicates reuse. Use Security 4688 or Sysmon 1 for historical relationships. Check path, signature and account together. Missing path access or a familiar name cannot establish trust. WOW64 [the compatibility layer for 32-bit programs on 64-bit Windows] affects file and [Registry views](../../registry/docs/registry-complete.md).

For restart evidence, continue to [shutdown, updates and failures](#3-shutdown-updates-and-failures).

## 2. Memory, CPU and Disk Activity

### Working Set and Commit

The working set is the process's pages currently in RAM, including shared pages. Private bytes measure committed private virtual memory. Commit [memory Windows promises to back] is limited by physical memory and page files with system overhead. A page file supports commit and certain crash dumps. A hard fault is a page read from disk, sometimes from a mapped executable. It does not establish a failing disk. Keep page file management automatic until measurements justify changing it.

#### Performance Monitoring

1. In Task Manager → Details add PID, user name, command line and elevated status. Sort by CPU. A snapshot can miss a one-second spike.
2. Open `resmon.exe`. On CPU select one process. Check associated handles for an open test file. On Disk compare the path, read/write rate and response time. On Network compare the local port with the remote address. On Memory compare working set, private memory and hard faults per second.
3. Open `perfmon.msc` → Data Collector Sets → User Defined → New → Create manually → Performance counter. Add the counters below, use five-second samples for ten minutes, choose a restricted output directory, start and explicitly stop the set. Open the BLG [binary performance log] under Performance Monitor → Properties → Source → Log files.
4. Repeat under an identical test workload. Compare equivalent periods on the Ubuntu host and guest. A host competing for disk time can slow down a guest with low CPU use.

```powershell
$counters = @(
 '\Processor(_Total)\% Processor Time'
 '\Memory\Available MBytes'
 '\Memory\Committed Bytes'
 '\Memory\Commit Limit'
 '\PhysicalDisk(_Total)\Avg. Disk sec/Read'
 '\PhysicalDisk(_Total)\Avg. Disk sec/Write'
 '\PhysicalDisk(_Total)\Current Disk Queue Length'
)
Get-Counter -Counter $counters -SampleInterval 5 -MaxSamples 12
```

Counter names are localized. `Get-Counter -ListSet *` lists the installed sets. Multiply seconds per operation by 1,000 for milliseconds. A guest reporting 0.044 seconds per read reports 44 ms. Compare queue length, throughput and the host before deciding whether storage is limiting performance. For Splunk versus Bindplane record `Process(*)\ID Process` alongside CPU and working set. Classic per-process CPU counters can exceed 100% across cores. Divide by logical processor count only for a whole-machine percentage. Compare the same event rate and filters. A process working set sum can double-count shared memory.

## 3. Shutdown, Updates and Failures

Restart performs a full Windows restart. On eligible clients Fast Startup can preserve kernel state across shutdown. Use Restart for driver and boot comparisons.

### Reconstruct a Restart

```powershell
Get-WinEvent -FilterHashtable @{
    LogName='System'; Id=12,13,41,1001,1074,6005,6006,6008
    StartTime=(Get-Date).AddDays(-3)
} | Sort-Object TimeCreated | Select-Object TimeCreated,ProviderName,Id,Message
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl' |
    Select-Object CrashDumpEnabled,DumpFile,MinidumpDir
```

A planned shutdown often shows User32 1074 with a process, actor and reason. EventLog 6006/6005 refer to the event service. Kernel-Power 41 and EventLog 6008 can follow an unclean shutdown. Neither identifies the original fault. Check bugcheck reporting, dump availability, hypervisor logs and update history. A sudden loss of power may leave no dump. Keep memory images restricted.

Compare Reliability Monitor (`perfmon /rel` where installed), System and Application errors, WindowsUpdateClient events, `C:\Windows\Logs\CBS\CBS.log` for component servicing and `C:\Windows\Logs\DISM\dism.log` for image servicing. `DISM.exe /Online /Cleanup-Image /ScanHealth` examines the component store. `sfc.exe /verifyonly` checks protected files. Capture evidence before repair changes the machine. Crash dumps can contain private information. Store them with restricted access.

## 4. Windows diagnostics and deeper execution boundaries

**Choose diagnostic evidence by execution layer.**

```mermaid
flowchart TD
    A["Observed symptom"] --> B{"Layer?"}
    B -->|App or service| C["Process, service and specific logs"]
    B -->|CPU or memory| D["PerfMon counters and process data"]
    B -->|Disk or device| E["Device Manager, storage and driver logs"]
    B -->|Timing or kernel| F["ETW trace or authorized dump"]
    C --> V["Compare timestamp and independent evidence"]
    D --> V
    E --> V
    F --> V
```

A Windows thread transitions between user and kernel mode when needed; protected OS objects are referenced through handles and granted rights. User-mode service processes can have kernel-mode driver dependencies. Interrupts notify CPU of events; deferred procedure calls (DPCs) defer some interrupt-related work; sustained interrupt/DPC time may point to driver/device load, not a particular application. Context switches occur when scheduling moves execution between threads. Do not change scheduler or memory tuning before a baseline.

| Observable | Mechanism | Tool |
|---|---|---|
| Thread state and CPU | scheduler samples, CPU time | Task Manager Details, Process Explorer, PerfMon, WPR |
| Handles / modules | object references / loaded image sections | Resource Monitor, Process Explorer, Handle |
| Virtual/physical memory | address spaces, commit, working set, page faults | RAMMap, VMMap, Get-Counter |
| I/O | file/device requests, latency, throughput | Resource Monitor Disk, Procmon, WPR/WPA |
| Network endpoints | sockets, owning PID, local/remote ports | Resource Monitor Network, TCPView, Get-NetTCPConnection |
| Boot | firmware, loader, kernel, services, session | msinfo32, bcdedit read-only, System events |

Read [built-in tools](../../tools/docs/system-and-performance.md), [advanced diagnostics](../../tools/docs/sysinternals.md), and [network tools](../../tools/docs/network-diagnostics.md) for precise workflows. When examining an observed PID, obtain StartTime and scope to the same host and time. A snapshot of running processes is not historical evidence. If diagnosing boot, distinguish firmware/BitLocker recovery, loader, driver, SCM service and interactive session; do not casually edit boot settings or reset keys.

```powershell
Get-Process -Id $PID | Select Id,StartTime,Threads,Handles,CPU,WorkingSet64,PrivateMemorySize64
Get-CimInstance Win32_SystemDriver | Group-Object State
Get-Counter -ListSet System
Get-WinEvent -FilterHashtable @{LogName='System';StartTime=(Get-Date).AddHours(-1)} -MaxEvents 10 |
    Select TimeCreated,ProviderName,Id
```

Compare units and sampling windows. Inspect actual counter names on localized systems. Confirm suspected driver or kernel problems with approved trace and memory-dump analysis; do not dump sensitive process memory as practice.

## Advanced hands-on project

Continue to [drivers, kernel diagnostics and advanced memory management](kernel-drivers-memory.md) for PnP and driver stack inventory, bounded memory tests, ETW/WPR/WPA and WinDbg analysis with approved evidence.

## Verify

- Edition, installation type, build, activation and installed features are recorded independently.
- Each boot stage is localized with the appropriate evidence.
- A file open is traced through handle, rights and I/O path.
- Process family and session ownership are identified.
- Current shell resources and architecture are checked.
- A restart is reconstructed with event IDs, dump settings and timeline.
- A measured disk latency is converted from seconds to milliseconds.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| No bootable device | Firmware, boot order, or missing storage driver | Check `msinfo32`, VM firmware, boot disk order, `bcdedit /enum` |
| Safe Mode works but normal start fails | Third-party driver or service | Compare loaded drivers and services, check System 7000/7001/7009 |
| Logon succeeds but desktop is broken | Profile load error, shell policy, or Explorer crash | Compare Security 4624 with User Profile Service and GroupPolicy logs |
| Service host PID changes frequently | Multiple services in one svchost, or rapid restart | Map PID to service name with `tasklist /svc`, check 7031/7034 |
| Unexpected shutdown with no dump | Power loss, hardware fault, or dump disabled | Check `CrashDumpEnabled`, hypervisor logs, update history |
| Handle reuse confuses timeline | Handle number reused after close | Compare host, process lifetime, logon ID, object and time across 4656/4663/4658 |
| CPU exceeds 100 percent | Process counter spans multiple cores | Compare counter type and logical processor count. |
| No startup events | The guest failed before logging started | Check VM firmware, disk attachment and controller first. |

## References

- [User mode and kernel mode](https://learn.microsoft.com/en-us/windows-hardware/drivers/gettingstarted/user-mode-and-kernel-mode)
- [Virtual address spaces](https://learn.microsoft.com/en-us/windows-hardware/drivers/gettingstarted/virtual-address-spaces)
- [Windows authentication architecture](https://learn.microsoft.com/en-us/windows-server/security/windows-authentication/windows-authentication-architecture)


- [Processes and threads](https://learn.microsoft.com/en-us/windows/desktop/ProcThread/about-processes-and-threads) · Microsoft
- [Object handles](https://learn.microsoft.com/en-us/windows-hardware/drivers/kernel/object-handles) · Microsoft
- [Boot protection](https://learn.microsoft.com/en-us/windows/security/operating-system-security/system-security/secure-the-windows-10-boot-process) · Microsoft
- [Windows recovery environment](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/windows-recovery-environment--windows-re--technical-reference) · Microsoft
- [Troubleshoot performance problems in Windows - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/performance/troubleshoot-performance-problems-in-windows) · Microsoft
- [About Services - Win32 apps](https://learn.microsoft.com/en-us/windows/win32/Services/about-services) · Microsoft
- [Introduction to the page file - Windows Client](https://learn.microsoft.com/en-us/windows/client-management/introduction-page-file) · Microsoft
- [Event ID 41 The system has rebooted without cleanly shutting down first - Windows Client](https://learn.microsoft.com/en-us/windows/client-management/troubleshoot-event-id-41-restart) · Microsoft
- [Windows course map](../../overview/docs/overview-complete.md#windows-course-map) · [Windows logging book](../../logging/docs/logging.md)
