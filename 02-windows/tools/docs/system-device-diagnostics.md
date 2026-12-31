# System inventory, Device Manager, drivers, reliability and repair boundaries

**Chapter 16 · Further study 16.11 — Diagnostic tools**

[Main lesson](system-and-performance.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](autoruns-integrity.md) · [Next →](crash-dump-debugging.md)

> Draft · Server 2022/2025, Windows 11 · approved local lab. Default read-only. Some graphical consoles require Desktop Experience or client management station.

## 1. Device to driver to service

```mermaid
flowchart TD
    H["Physical or virtual device"] --> E["Bus enumeration / Plug and Play"]
    E --> I["Device instance and hardware IDs"]
    I --> D["Driver package selection from Driver Store"]
    D --> S["Device stack: function and filter drivers"]
    S --> K["Kernel / user-mode driver runtime"]
    K --> V["Device Manager / PnPUtil / CIM"]
    D --> L["SetupAPI device install log"]
    K --> C["System / provider diagnostic events"]
```

A device instance is an enumerated device with an instance ID; hardware/compatible IDs match suitable driver INF packages. Driver Store holds staged packages, not necessarily actively loaded drivers. Driver service registration is distinct from PnP instance, signed package, SYS file and loaded code. Filter drivers can sit above/below function driver. Do not delete .sys, INF or Driver Store folders manually. See [kernel and drivers](../../internals/docs/kernel-drivers-memory.md).

## 2. Native inventory

```powershell
systeminfo.exe
Get-ComputerInfo -Property WindowsProductName,OsBuildNumber,WindowsInstallationType,BiosFirmwareType
Get-CimInstance Win32_OperatingSystem | Select Caption,Version,BuildNumber,LastBootUpTime
Get-CimInstance Win32_ComputerSystem | Select Manufacturer,Model,NumberOfLogicalProcessors,TotalPhysicalMemory
Get-CimInstance Win32_BIOS | Select Manufacturer,SMBIOSBIOSVersion
Get-PnpDevice -PresentOnly | Group-Object Status
Get-PnpDevice -PresentOnly | Where-Object Status -ne 'OK' | Select Status,Class,FriendlyName,InstanceId
pnputil.exe /?
pnputil.exe /enum-devices /problem
pnputil.exe /enum-drivers
driverquery.exe /v /fo table
sc.exe query type= driver state= all
Get-CimInstance Win32_SystemDriver | Select Name,State,StartMode,ServiceType
```

Some commands need elevation and device modules may not be installed. sc.exe syntax uses spaces after equals. driverquery /si reports signing-related driver information in supported version; it is not full chain validation. PnPUtil /enum-drivers lists third-party Driver Store packages; /enum-devices enumerates instances with optional /connected, /class, /instanceid, /drivers and other build-dependent options. Use pnputil /? on target. Do not run /delete-driver, /disable-device, /remove-device or force changes in a routine inventory.

msinfo32.exe → System Summary (boot mode, model, Secure Boot/VBS where supported), Hardware Resources (IRQs, conflicts/sharing), Components (problem devices, storage, network), Software Environment (drivers/services/loaded modules). msinfo32 /nfo FILE.nfo or /report FILE.txt may capture extensive host details; only approved private reports. systeminfo output shows OS/hotfix/network info at that moment; Get-HotFix cannot enumerate every servicing package. dxdiag.exe for graphics/audio/driver troubleshooting; optional /t FILE output requires privacy review. Do not infer absent GPU from a Server Core UI.

## 3. Device Manager evidence and lab

devmgmt.msc → View Devices by type or connection → select permitted test NIC/virtual disk → Properties. General status/code; Driver provider/date/version/digital signer; Details → Device instance path, hardware IDs; Events installation timeline. View hidden devices reveals non-present entries; a ghost device is not necessarily malfunction. Choose a present known device, copy exact instance ID and query (read-only):
```powershell
$id = 'REPLACE_WITH_ACTUAL_INSTANCE_ID'
Get-PnpDevice -InstanceId $id
Get-PnpDeviceProperty -InstanceId $id |
    Where-Object KeyName -match 'HardwareIds|DriverVersion|DriverInfPath|ProblemCode'
pnputil.exe /enum-devices /instanceid $id
Get-Content "$env:windir\INF\setupapi.dev.log" -Tail 80
```

Driver staging/selection/install evidence appears in %windir%\INF\setupapi.dev.log; inspect matching time, instance ID and INF rather than tail alone. System Kernel-PnP, UserPnp, DriverFrameworks and device-specific logs vary; use provider listing. Common device problem codes (e.g. 28 no drivers installed, 10 cannot start, 43 device reported problems) are status, not definitive root cause. Driver update can break networking/console; only supported signed package and rollback plan. If migration/VM hardware change occurred inspect hypervisor integration tools.

## 4. System reliability and crash evidence

perfmon.exe /rel (where supported) shows Reliability Monitor timeline and stability index; select date and View technical details for failures/updates, then export only necessary evidence. Application provider Application Error event 1000 commonly describes crash; Windows Error Reporting 1001 may record report/bucket; Application Hang 1002 may record hang. System Kernel-Power 41 means previous shutdown not clean; does not prove power supply failure or attack. Check EventLog 6008, User32 1074 planned restart, BugCheck/WER 1001 with actual provider; different 1001 providers have different meanings.

```powershell
Get-WinEvent -FilterHashtable @{LogName='Application';Id=1000,1001,1002;StartTime=(Get-Date).AddDays(-1)} -MaxEvents 30 |
    Select TimeCreated,ProviderName,Id,RecordId,Message
Get-WinEvent -FilterHashtable @{LogName='System';Id=41,1074,6008,1001;StartTime=(Get-Date).AddDays(-1)} -MaxEvents 30 |
    Select TimeCreated,ProviderName,Id,RecordId,Message
Get-WinEvent -ListLog '*Kernel-PnP*','*DriverFrameworks*' -ErrorAction SilentlyContinue
```

No matching events or access denied are distinct. Read XML and role-specific paths; do not change audit policy or clear logs to troubleshoot.

## 5. Component store, boot and recovery tools

| Tool | Inspection | Write action boundary |
|---|---|---|
| SFC | sfc /verifyonly (elevated, can be resource-intensive) | /scannow repairs protected system files; approved window |
| DISM | DISM /Online /Cleanup-Image /CheckHealth or /ScanHealth | /RestoreHealth writes component store; matching supported repair source |
| CHKDSK | chkdsk C: (read-only flagless check can report transient states); /scan NTFS online scan under approval | /f or /r can require outage and write; backup first |
| bcdedit | bcdedit /enum all (elevated) | boot edits can break boot/BitLocker; recovery plan first |
| msconfig | view boot/startup configuration | do not disable services or change boot modes blindly |
| mdsched | Windows Memory Diagnostic requires restart | schedule console access, backup and maintenance window |
| reagentc | reagentc /info shows WinRE state | enabling/disabling changes recovery config |
| manage-bde | manage-bde -status | don't reveal recovery keys or disable encryption |

CBS.log and DISM.log are separate from Windows Update reporting; see [servicing](../../basics/docs/windows-packaging-servicing.md). Storage health check [08 Storage](../../storage/docs/storage-complete.md); backup and recovery [22 Recovery](../../recovery/docs/recovery-complete.md). Never run destructive or repair command just because a tool shows warning. Preserve evidence before repair. Acceptance: map test device to instance, INF/driver and supported state, capture relevant event and explain inspection versus remediation.

References: [PnPUtil examples](https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/pnputil-examples) · [driverquery](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/driverquery) · [SetupAPI logs](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/setupapi-device-installation-log-entries) · [Windows commands](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/windows-commands).
