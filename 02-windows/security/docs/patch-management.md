# Windows security updates, servicing and patch verification

**Chapter 19 · Further study 19.11**

[Main book](security-complete.md) · [Previous → Domain hardening](domain-hardening.md) · [Next → Baseline validation](baseline-validation.md)

> Windows 11 and Server 2022/2025. On-premises update management; no cloud enrollment. Use lab maintenance window and tested backup. Live validation pending. Read [Windows packaging and servicing](../../basics/docs/windows-packaging-servicing.md), [WSUS](../../server-roles/docs/wsus-update-management.md).

## 1. Understand the update chain

```mermaid
flowchart LR
    M["Microsoft signed updates / approved catalog"] --> W["WSUS (optional on-premises)"]
    W --> A["Windows Update Agent: scan and applicability"]
    M --> A
    A --> D["Download / Delivery Optimization or BITS as applicable"]
    D --> S["Servicing stack / CBS component store"]
    S --> R["Install / reboot / finalize"]
    R --> V["Build, package, event and workload verification"]
```

The Windows Update Agent (WUA) determines applicability and coordinates update operations. The Component-Based Servicing (CBS) infrastructure and servicing stack install OS components, track package state and finalize pending changes. Updates can be cumulative; servicing stack updates (SSUs) and latest cumulative updates (LCUs) may be combined depending on release. Feature updates move to a newer feature release; security/quality updates repair supported builds. Drivers and Defender intelligence/platform updates have separate applicability and reporting. MSU/CAB package names and KB numbers are not a complete map of installed state. Unified Update Platform (UUP) affects update packaging and delivery on supported clients.

WSUS offers centralized on-premises synchronization, approvals and reporting; it is deprecated [no longer being actively developed as a feature] but existing supported Windows Server deployments have their lifecycle. Follow the existing [WSUS implementation](../../server-roles/docs/wsus-update-management.md). Do not assume every endpoint should install every synchronized update.

## 2. Inspect and determine applicability

```powershell
Get-ComputerInfo | Select-Object WindowsProductName,WindowsVersion,OsBuildNumber
Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' |
    Select-Object DisplayVersion,CurrentBuild,UBR
Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 20
Get-WindowsPackage -Online | Select-Object PackageName,PackageState,ReleaseType,InstallTime
Get-Service wuauserv,bits,TrustedInstaller
DISM.exe /Online /Cleanup-Image /CheckHealth
```

Get-HotFix uses Win32_QuickFixEngineering and does not enumerate all updates. Compare OS build plus revision (UBR), package inventory and update history to the target release's documented KB. Service states can be trigger-started or stopped when idle; not every stopped service is a failure. CheckHealth reports whether component corruption is already flagged; it is not a full health scan/repair.

Read a bounded history through the Windows Update Agent COM interface:

```powershell
$session = New-Object -ComObject Microsoft.Update.Session
$searcher = $session.CreateUpdateSearcher()
$n = [Math]::Min(30,$searcher.GetTotalHistoryCount())
if ($n -gt 0) {
    $searcher.QueryHistory(0,$n) |
        Select-Object Date,Title,Operation,ResultCode,HResult
}
```

ResultCode 0 not started, 1 in progress, 2 succeeded, 3 succeeded with errors, 4 failed, 5 aborted. History represents past operations rather than reliable current installed state. Do not use undocumented UsoClient switches as a production automation interface.

## 3. Configure a staged on-premises deployment

1. Record supported product/build, approved KB, package prerequisites, affected workloads, backup/recovery and maintenance window. Test a representative lab VM first.
2. For WSUS, configure update classifications/products, synchronization, computer groups (pilot/production), storage and approvals from the WSUS console. See Chapter 15. Scope a dedicated GPO to lab clients: Computer Configuration > Administrative Templates > Windows Components > Windows Update. Depending on ADMX version, configure intranet Microsoft update service location under Manage updates offered from Windows Server Update Service; use the correct service and statistics URL from your lab's WSUS configuration. Configure automatic-update and restart behavior appropriate to the pilot. Do not point production machines at an unapproved source.
3. Check gpresult /scope computer /v, client status/reporting, expected target KB and approved download. Use the supported Windows Update settings UI or your authorized patch orchestration to install during the window. For offline packages choose the correct Microsoft-signed package and use supported WUSA/DISM procedure for its format and release; follow prerequisites and restart guidance.
4. Confirm completion and reboot when scheduled. Recheck build/revision, package state, normal standard-user sign-in, service health, network workload, Defender and WEF delivery. On DCs additionally check replication, DNS and Kerberos, and update redundant systems in a maintained sequence.
5. If failure occurs, record HRESULT [Windows result code], package name, phase, timestamps, CBS details and rollback/recovery decision. Do not indiscriminately reset Windows Update caches or remove packages; servicing stack components or combined updates may not be uninstallable.

## 4. Verify evidence and detect drift

```powershell
Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='Microsoft-Windows-WindowsUpdateClient';
    Id=19,20,21;StartTime=(Get-Date).AddDays(-7)} -MaxEvents 40
Get-WinEvent -ListLog '*WindowsUpdateClient*' | Select-Object LogName,IsEnabled
Get-WinEvent -FilterHashtable @{LogName='Setup';StartTime=(Get-Date).AddDays(-7)} -MaxEvents 30
```

System provider event 19 commonly reports successful installation; 20 failure; 21 reports restart required where emitted. Read events with provider and message. CBS logs in %windir%\Logs\CBS and DISM logs in %windir%\Logs\DISM give component-level detail. Get-WindowsUpdateLog reconstructs human-readable update logs from ETL on supported systems; keep logs in private approved storage. Compare update event, installed package/build, reboot and normal workload. A patch approval, attempted download or success event alone does not establish security coverage across a fleet.

**References:** [Windows Update client policies](https://learn.microsoft.com/en-us/windows/deployment/update/waas-wu-settings) · [WUA result codes](https://learn.microsoft.com/en-us/windows/win32/api/wuapi/ne-wuapi-operationresultcode) · [WSUS overview](https://learn.microsoft.com/en-us/windows-server/administration/windows-server-update-services/get-started/windows-server-update-services-wsus).
