# Processes, sessions and startup failures

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Follow a file read from a process to the disk and identify the service host by ID. Build a startup timeline and separate a planned restart from an unexpected power loss.

## Prerequisites

- One Windows member server or workstation with an elevated console.
- [Windows lab overview](../../overview/docs/00-index.md) and [Server editions and first lab](../../basics/docs/01-server-basics.md).
- [Boot and performance](02-boot-and-performance.md) for firmware, boot manager and kernel stages.

## Steps

A Server Core guest can run a healthy directory service with no Explorer desktop. Its boot, service session and interactive logon are separate milestones. For the [initial installation](../../basics/docs/01-server-basics.md), record edition, installation type, build, activation and installed features independently. Use Windows 11 Pro for domain labs and Server 2022 for roles. Treat Windows 10, Server 2016/2019 and newer builds as compatibility cases. Check servicing status and installed capabilities before copying policy or expecting a channel.

### 1. Record the current state

```powershell
Get-ComputerInfo -Property WindowsProductName, WindowsInstallationType, OsBuildNumber
Get-CimInstance Win32_OperatingSystem | Select-Object Caption, Version, LastBootUpTime
cscript.exe //Nologo "$env:windir\system32\slmgr.vbs" /xpr
Get-ChildItem Env: | Where-Object Name -in 'SystemRoot', 'COMPUTERNAME', 'USERDOMAIN', 'PROCESSOR_ARCHITECTURE'
Get-WindowsFeature | Where-Object Installed
```

Use the last command on Server with ServerManager. Use `Get-WindowsOptionalFeature -Online` in an elevated client shell. A process inherits a copy of environment variables at launch. Compare the current shell with a fresh one after a change. Avoid exporting all environment variables because they may contain credentials.

### 2. Localize a boot problem

| Stage | Mechanism and evidence | Next safe check |
|---|---|---|
| Firmware | BIOS starts legacy boot code. UEFI selects an EFI application. Secure Boot validates trusted boot components | Check VM firmware, boot disk order and `msinfo32.exe`. `Confirm-SecureBootUEFI` requires suitable firmware and elevation |
| Boot manager | Windows Boot Manager reads BCD [boot configuration data] and selects a loader. On UEFI this is normally winload.efi for a normal start | Read `bcdedit.exe /enum "{current}"`. A missing disk controller driver can make the system volume unavailable |
| Loader and kernel | Loader brings in the kernel and initial drivers. Trusted Boot verifies successive startup components. ELAM [early launch antimalware] evaluates boot drivers. Measured Boot records measurements using the TPM [trusted platform module] for later checking | Review `Get-Tpm` and boot/CodeIntegrity evidence. Record recovery key custody before considering firmware changes |
| Services | Session Manager starts system sessions. Service Control Manager evaluates service types, triggers and dependencies | Compare System 7000, 7001, 7009, 7031 and application logs. A timeout is a symptom |
| User | A credential provider gathers input, LSASS checks identity, a profile loads and the interactive shell starts | Compare Security 4624 with User Profile Service and GroupPolicy logs. A successful logon can precede a broken desktop |

Safe Mode loads a reduced set of services and drivers. On an isolated client compare an ordinary start with Windows Recovery Environment (WinRE) → Troubleshoot → Advanced options → Startup Settings. Startup Repair targets startup faults. Check `reagentc.exe /info` and preserve evidence before repair. For a DC use the [directory recovery plan](../../recovery/docs/01-restore-drills.md). Safe Mode and Directory Services Restore Mode have different purposes.

### 3. Follow an ordinary file open

A process supplies a virtual address space, executable image, handles [references to open objects] and a security token. Its threads execute instructions. An application calls a Windows API, often through a DLL [shared library]. A system call crosses into kernel mode. Windows Executive managers implement functions such as object naming, security, memory and I/O. The kernel schedules threads. The HAL [hardware abstraction layer] separates machine-specific details. Filesystem, filter and device drivers take part in an I/O request.

An allowed open returns a handle with selected rights. A later write may use that handle. A handle number can be reused. Compare host, process lifetime, logon ID, object and time across 4656, 4663 and 4658. A DLL loaded into the process shares that process's context. It has no separate PID simply because it is a distinct file.

Virtual address space may be backed by files, RAM or paging storage. Working set measures pages currently resident. Commit measures promised backing for committed memory. A page fault can be satisfied without disk access. Compare available memory, committed bytes, page reads and disk time before attributing slow response to the page file.

### 4. Recognize the process family

| Process | Normal job and useful distinction |
|---|---|
| System, smss.exe | Kernel work and Session Manager. Some startup parents exit early |
| csrss.exe, wininit.exe | Windows subsystem work in sessions, then system-session initialization by wininit |
| winlogon.exe, LogonUI.exe | Interactive session and credential UI. Multiple interactive sessions can produce multiple instances |
| lsass.exe, services.exe | Local security and authentication, and service control. Use supported security logs and service queries |
| svchost.exe, taskhostw.exe | Host groups of services or task components. Identify hosted workload before attributing behavior |
| explorer.exe, dwm.exe | User shell and desktop composition. Check session owner |
| spoolsv.exe, WmiPrvSE.exe | Printing and WMI provider hosting. Check print queue or WMI Activity |
| dllhost.exe, conhost.exe, RuntimeBroker.exe | COM component host, console host and app permission broker. Check parent and session |
| MsMpEng.exe | Defender Antivirus engine where active. Protected process details can be inaccessible |

Services normally occupy session 0. Interactive sessions have window stations [containers for desktops and input objects]. The secure desktop for an approval prompt differs from the user's normal desktop. A service that waits for interactive input can hang unseen.

### 5. Inspect processes and sessions

```powershell
# Check specific processes
Get-CimInstance Win32_Process |
    Where-Object Name -in 'explorer.exe', 'svchost.exe', 'WmiPrvSE.exe', 'powershell.exe' |
    Select-Object Name, ProcessId, ParentProcessId, SessionId, CreationDate, ExecutablePath

# Map services to PIDs
tasklist.exe /svc

# Check current shell resources
Get-Process -Id $PID | Select-Object Id, Handles, WorkingSet64, PrivateMemorySize64

# Check architecture
[Environment]::Is64BitOperatingSystem
[Environment]::Is64BitProcess
```

Find your own shell. Compare its start time to the supposed parent's. A newer parent with the same number indicates reuse. Use Security 4688 or Sysmon 1 for historical relationships. Check path, signature and account together. Missing path access or a familiar name cannot establish trust. WOW64 [the compatibility layer for 32-bit programs on 64-bit Windows] affects file and [Registry views](../../registry/docs/08-security-reference.md).

### 6. Reconstruct a restart

```powershell
Get-WinEvent -FilterHashtable @{
    LogName='System'; Id=12,13,41,1001,1074,6005,6006,6008
    StartTime=(Get-Date).AddDays(-3)
} | Sort-Object TimeCreated | Select-Object TimeCreated, ProviderName, Id, Message

Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl' |
    Select-Object CrashDumpEnabled, DumpFile, MinidumpDir
```

A planned shutdown often shows User32 1074 with a process, actor and reason. EventLog 6006/6005 refer to the event service. Kernel-Power 41 and EventLog 6008 can follow an unclean shutdown. Neither identifies the original fault. Check bugcheck reporting, dump availability, hypervisor logs and update history. A sudden loss of power may leave no dump. Keep memory images restricted.

## Verify

- Edition, installation type, build, activation and installed features are recorded independently.
- Each boot stage is localized with the appropriate evidence.
- A file open is traced through handle, rights and I/O path.
- Process family and session ownership are identified.
- Current shell resources and architecture are checked.
- A restart is reconstructed with event IDs, dump settings and timeline.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| No bootable device | Firmware, boot order, or missing storage driver | Check `msinfo32`, VM firmware, boot disk order, `bcdedit /enum` |
| Safe Mode works but normal start fails | Third-party driver or service | Compare loaded drivers and services, check System 7000/7001/7009 |
| Logon succeeds but desktop is broken | Profile load error, shell policy, or Explorer crash | Compare Security 4624 with User Profile Service and GroupPolicy logs |
| Service host PID changes frequently | Multiple services in one svchost, or rapid restart | Map PID to service name with `tasklist /svc`, check 7031/7034 |
| Unexpected shutdown with no dump | Power loss, hardware fault, or dump disabled | Check `CrashDumpEnabled`, hypervisor logs, update history |
| Handle reuse confuses timeline | Handle number reused after close | Compare host, process lifetime, logon ID, object and time across 4656/4663/4658 |

## References

- [Processes and threads](https://learn.microsoft.com/en-us/windows/desktop/ProcThread/about-processes-and-threads) · Microsoft
- [Object handles](https://learn.microsoft.com/en-us/windows-hardware/drivers/kernel/object-handles) · Microsoft
- [WOW64 internals](https://learn.microsoft.com/en-us/windows/desktop/WinProg64/wow64-implementation-details) · Microsoft
- [Boot protection](https://learn.microsoft.com/en-us/windows/security/operating-system-security/system-security/secure-the-windows-10-boot-process) · Microsoft
- [Windows recovery environment](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/windows-recovery-environment--windows-re--technical-reference) · Microsoft
- Continue with [Boot and performance](02-boot-and-performance.md).
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging book](../../logging/docs/00-index.md)