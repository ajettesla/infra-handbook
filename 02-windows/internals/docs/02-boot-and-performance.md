# Boot and performance

[Processes](03-processes-and-startup.md) · [Performance tests](../../recovery/docs/02-performance.md)

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Locate a startup problem and connect a running service to its process, CPU, memory and disk activity.

## Prerequisites

- One VM with a working console and access to system events.
- [Windows lab overview](../../overview/docs/00-index.md) and [Server editions and first lab](../../basics/docs/01-server-basics.md).

## Steps

A guest VM starts twice in a sense. The host allocates CPU, memory and a virtual disk. The guest firmware then sees hardware and chooses a boot device. When a console says “no bootable device”, the Windows Event Log service has yet to run. Checking a SIEM [central system for security events] at that stage will miss the cause.

### 1. Locate the last successful stage

| Stage | Work performed | Evidence or first check |
|---|---|---|
| Firmware | UEFI [modern firmware interface] initializes devices and finds an EFI boot entry. Older BIOS installations use a different path. | Check VM firmware, boot order, disk attachment and controller type. Switching existing installations between BIOS and UEFI can break boot. |
| Boot manager | On UEFI, `bootmgfw.efi` reads BCD [boot configuration database] and chooses an OS loader or recovery path. | In a working elevated shell inspect `bcdedit /enum`. A missing boot entry differs from an unreadable Windows volume. |
| OS loader | `winload.efi` loads the Windows kernel, hardware support, SYSTEM configuration and boot drivers into memory. | A change of disk controller can leave the loader without a usable storage driver. Review recent driver changes. |
| Kernel | `ntoskrnl.exe` initializes memory, scheduling, devices and the executive [core system services]. Session Manager `smss.exe` starts early user-mode work. | A stop code and dump are valuable here. Note the first error before repeated attempts. |
| Service session | Session 0 runs service work. `wininit.exe` starts key processes including `services.exe` and `lsass.exe`. | Check System events from Service Control Manager, dependencies and service sign-in rights. |
| Interactive session | `winlogon.exe` coordinates sign-in. LogonUI loads credential providers. LSASS processes authentication. A profile is loaded and the configured shell usually starts through Userinit. | Separate credential rejection from profile load errors, logon script delays and an Explorer crash. |

Secure Boot checks trusted startup signatures. Trusted Boot continues validation inside Windows. ELAM [early-launch antimalware] classifies early drivers. Measured Boot records measurements in the TPM [protected hardware or virtual security component] so another system can evaluate the startup state. Recording a measurement and blocking an untrusted component are separate actions. BitLocker can depend on those measurements. Before planned firmware changes, confirm the recovery key is available outside the VM.

**Read-only lab.** Open `msinfo32` and record BIOS Mode, Secure Boot State and installed memory. In an administrator console compare `Get-Tpm`, `Get-Disk` and `reagentc /info`. The last command checks Windows Recovery Environment registration. If a normal boot fails, use Startup Repair from recovery first, review recent updates and drivers, and confirm volume letters inside recovery. Safe Mode loads fewer drivers and services. A successful Safe Mode start narrows the cause without identifying a particular driver. Avoid changing BCD on the only working copy.

### 2. Inside a process

An executable is a file. Starting it creates a process with a private virtual address space, handles [references to open objects], a security token and at least one thread. Windows schedules threads on logical processors. Two processes can map the same read-only DLL [library of shared code], while keeping private data separate. A service host can contain several services. Counting host processes will therefore give the wrong service count.

User-mode code requests OS operations through APIs [programming interfaces]. For a file open, Windows resolves the path, checks the caller's token against security rules, and returns a handle with allowed operations. Reads can be served from memory or sent through file system and storage drivers. Kernel-mode drivers share privileged system memory. A driver defect can affect the whole OS. A normal user process crash usually remains local to that process. A SYSTEM service can still run in user mode. Processor mode and account privilege answer different questions.

| Name | How to interpret it |
|---|---|
| System, usually PID 4 | Kernel threads and system I/O. Trace the underlying driver before blaming one application. |
| `csrss.exe` | Core user-mode session infrastructure. Multiple sessions can mean multiple instances. |
| `lsass.exe` | Local Security Authority, authentication packages and policy. Treat its memory as sensitive. |
| `services.exe`, `svchost.exe` | Service manager and shared service host. Map PID to service name before investigation. |
| `WmiPrvSE.exe`, `dllhost.exe` | Hosts for management providers and COM components [reusable Windows software objects]. Find the requesting client. |
| `explorer.exe`, `dwm.exe` | User shell and desktop composition. Server Core can lack the normal Explorer shell. |
| `conhost.exe`, Windows Terminal | Console support and terminal interface. The shell interpreting a command may be PowerShell or cmd. |
| `spoolsv.exe`, `MsMpEng.exe` | Printing and Defender Antivirus. Expected presence depends on installed features and security configuration. |

```powershell
Get-CimInstance Win32_Process |
    Select-Object Name, ProcessId, ParentProcessId, CreationDate, ExecutablePath
Get-CimInstance Win32_Service |
    Where-Object State -eq 'Running' |
    Sort-Object ProcessId | Select-Object Name, ProcessId, StartName
tasklist.exe /svc
```

Run once before and after opening Notepad. Record its new process ID (PID), creation time and parent. A parent can exit and its PID can be reused. The process currently holding that PID may have started **later** than the child. Compare creation times, path, signature, account and the creation event. Blank paths can mean restricted access. `System32` holds native 64-bit binaries on x64 Windows. `SysWOW64` holds 32-bit support binaries. A 32-bit process can see a redirected path.

### 3. Memory, CPU and disk activity

The working set is the process's pages currently in RAM, including shared pages. Private bytes measure committed private virtual memory. Commit [memory Windows promises to back] is limited by physical memory and page files with system overhead. A page file supports commit and certain crash dumps. A hard fault is a page read from disk, sometimes from a mapped executable. It does not establish a failing disk. Keep page file management automatic until measurements justify changing it.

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

### 4. Shutdown, updates and failures

Restart performs a full Windows restart. On eligible clients Fast Startup can preserve kernel state across shutdown. Use Restart for driver and boot comparisons. In System, User32 1074 often names the requester, EventLog 6005 and 6006 describe the logging service, 6008 indicates an unexpected previous shutdown and Kernel-Power 41 tells you the prior shutdown was incomplete. Event 41 alone cannot distinguish host power loss from a crash.

```powershell
Get-WinEvent -FilterHashtable @{
    LogName='System'
    Id=41, 1074, 6005, 6006, 6008
    StartTime=(Get-Date).AddDays(-7)
} -MaxEvents 30 | Select-Object TimeCreated, ProviderName, Id, Message
```

Compare Reliability Monitor (`perfmon /rel` where installed), System and Application errors, WindowsUpdateClient events, `C:\Windows\Logs\CBS\CBS.log` for component servicing and `C:\Windows\Logs\DISM\dism.log` for image servicing. `DISM.exe /Online /Cleanup-Image /ScanHealth` examines the component store. `sfc.exe /verifyonly` checks protected files. Capture evidence before repair changes the machine. Crash dumps can contain private information. Store them with restricted access.

## Verify

Compare process creation times with the parent, and convert a measured disk latency from seconds to milliseconds.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| No startup events | The guest failed before logging started | Check VM firmware, disk attachment and controller first. |
| CPU exceeds 100 percent | Process counter spans multiple cores | Compare counter type and logical processor count. |

## References

- Continue with [PowerShell and automation](../../powershell/docs/03-powershell.md).
- [Windows startup issues troubleshooting - Windows Client](https://learn.microsoft.com/en-us/windows/client-management/advanced-troubleshooting-boot-problems) · Microsoft
- [User Mode and Kernel Mode - Windows drivers](https://learn.microsoft.com/en-us/windows-hardware/drivers/gettingstarted/user-mode-and-kernel-mode) · Microsoft
- [About Processes and Threads - Win32 apps](https://learn.microsoft.com/en-us/windows/desktop/ProcThread/about-processes-and-threads) · Microsoft
- [Troubleshoot performance problems in Windows - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/performance/troubleshoot-performance-problems-in-windows) · Microsoft
- [About Services - Win32 apps](https://learn.microsoft.com/en-us/windows/win32/Services/about-services) · Microsoft
- [Secure the Windows boot process](https://learn.microsoft.com/en-us/windows/security/operating-system-security/system-security/secure-the-windows-10-boot-process) · Microsoft
- [Introduction to the page file - Windows Client](https://learn.microsoft.com/en-us/windows/client-management/introduction-page-file) · Microsoft
- [Event ID 41 The system has rebooted without cleanly shutting down first - Windows Client](https://learn.microsoft.com/en-us/windows/client-management/troubleshoot-event-id-41-restart) · Microsoft
