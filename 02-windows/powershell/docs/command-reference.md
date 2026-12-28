# Windows PowerShell command reference and automation cookbook

**Chapter 03 · Further study 03.02 — PowerShell**

[Main lesson](powershell-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous further study](language-and-engine.md) · [Next further study →](dsc.md)

> Draft; Windows PowerShell 5.1 base, Windows Server 2022 and Windows 11. Optional roles, RSAT, editions, module versions and PowerShell 7 affect availability. Read [engine and language](language-and-engine.md) before running unfamiliar commands.

## 1. Find every command available to your Windows installation

There is no universal finite PowerShell command list. Windows, RSAT, installed modules, profile functions, aliases, optional roles and PATH determine the actual set. Microsoft's core and role-module references list the authoritative parameter sets. Use the engine itself to generate the catalog, including where a command comes from, rather than memorizing only a list.

```powershell
$PSVersionTable
Get-Module -ListAvailable | Sort-Object Name,Version | Select Name,Version,Path
Get-Command -Name * -All | Group-Object CommandType
Get-Command -Name * -All | Group-Object Source | Sort-Object Count -Descending
Get-Command -Module Microsoft.PowerShell.Management,Microsoft.PowerShell.Utility
Get-Command -Noun '*Event*' -All
Get-Command Get-WinEvent -Syntax
Get-Help Get-WinEvent -Full
Get-Help Get-WinEvent -Examples
Get-Help about_*
```

Use [Get-CommandInventory.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/powershell/scripts/Get-CommandInventory.ps1) on the installed host to generate catalog rows. This queries discovered command metadata; it never invokes a discovered command, installs modules or changes configuration. Store the results privately because paths can reveal user/system details. Compare catalogs from CL01, DC01, CA01 and ADFS01; note gaps due to feature or edition. Get-Help -Online uses official web help; Update-Help downloads supported help only when approved and online. Module help may be absent locally.

```powershell
$catalog = & .\02-windows\powershell\scripts\Get-CommandInventory.ps1
$catalog | Group-Object CommandType | Sort-Object Count -Descending
$catalog | Where-Object Name -eq 'Get-WinEvent' | Format-List
# Save only to your approved private folder; do not commit:
$catalog | Export-Csv (Join-Path $env:LOCALAPPDATA 'Handbook-CommandInventory.csv') -NoTypeInformation -Encoding UTF8
```

## 2. Core commands and operations

These are families of operations, not instructions to execute destructive commands. Get-Help NAME -Full and module-specific docs provide all parameter sets. For mutating commands use the matching role lab, narrow scope, reviewed before-state, -WhatIf when implemented, and verification.

| Family | Commands to learn | Practice |
|---|---|---|
| Command discovery | Get-Command, Get-Help, Get-Verb, Get-Alias, New-Alias, Set-Alias, Get-History, Invoke-History, Clear-History | find command/alias, view history privately; avoid rerunning a command blindly |
| Object inspection | Get-Member, Select-Object, Where-Object, ForEach-Object, Sort-Object, Group-Object, Measure-Object, Compare-Object, Tee-Object | compare small process/service samples |
| Output | Write-Output, Write-Error, Write-Warning, Write-Verbose, Write-Debug, Write-Information, Write-Host, Write-Progress, Out-Default, Out-Host, Out-Null, Out-String, Out-File, Format-Table, Format-List, Format-Wide, Format-Custom | keep data vs formatting separate |
| Variables | Get-Variable, Set-Variable, New-Variable, Clear-Variable, Remove-Variable | use private test variable |
| Text | Select-String, Format-Hex, Get-Content, Set-Content, Add-Content, Clear-Content, ConvertFrom-StringData | inspect copies, not original evidence |
| Date and math | Get-Date, New-TimeSpan, Get-Random, Get-FileHash, [math] static functions | UTC time, SHA256, numeric calculations |
| Files | Get-Item, Get-ChildItem, New-Item, Copy-Item, Move-Item, Rename-Item, Remove-Item, Test-Path, Resolve-Path, Join-Path, Split-Path | use GUID lab folder |
| Location | Get-Location, Set-Location, Push-Location, Pop-Location, Get-PSDrive, New-PSDrive, Remove-PSDrive, Get-PSProvider | compare provider drives |
| Properties | Get-ItemProperty, Get-ItemPropertyValue, New-ItemProperty, Set-ItemProperty, Remove-ItemProperty, Rename-ItemProperty | lab Registry value |
| Data | Import-Csv, Export-Csv, ConvertFrom-Csv, ConvertTo-Csv, ConvertFrom-Json, ConvertTo-Json, Import-Clixml, Export-Clixml, ConvertTo-Html, ConvertTo-Xml, Select-Xml | round trip synthetic data |
| Compression | Compress-Archive, Expand-Archive | copy files to dedicated archive, check limitations |
| Modules | Get-Module, Import-Module, Remove-Module, New-Module, New-ModuleManifest, Test-ModuleManifest, Export-ModuleMember, Get-InstalledModule (PowerShellGet), Find-Module, Install-Module, Update-Module | inspect approved installed versions |
| Scripts | Get-AuthenticodeSignature, Set-AuthenticodeSignature, Get-ExecutionPolicy, Set-ExecutionPolicy, Start-Transcript, Stop-Transcript | observe signing/status; change only approved settings |
| Debug | Get-PSCallStack, Set-PSBreakpoint, Get-PSBreakpoint, Enable-PSBreakpoint, Disable-PSBreakpoint, Remove-PSBreakpoint, Trace-Command | debug own test code |

### Lab: file and object operations without touching existing data

```powershell
$root = Join-Path $env:TEMP ('Handbook-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root -ErrorAction Stop | Out-Null
try {
    $file = Join-Path $root 'input.txt'
    Set-Content -LiteralPath $file -Value @('Status: OK','Status: Unknown') -Encoding UTF8
    Get-Content -LiteralPath $file
    Select-String -LiteralPath $file -Pattern 'Unknown'
    $copy = Join-Path $root 'copy.txt'
    Copy-Item -LiteralPath $file -Destination $copy
    Get-FileHash -LiteralPath $file,$copy
    Get-ChildItem -LiteralPath $root -File | Select Name,Length,LastWriteTimeUtc
    Get-ChildItem -LiteralPath $root -File | Export-Csv (Join-Path $root 'inventory.csv') -NoTypeInformation
    Import-Csv (Join-Path $root 'inventory.csv')
    Remove-Item -LiteralPath $copy -WhatIf
} finally {
    # Newly created, uniquely named private directory only.
    Remove-Item -LiteralPath $root -Recurse -ErrorAction Stop
}
```

## 3. Windows command families — system and local administration

| Subsystem/module | Read and discover | Configure under the role lab |
|---|---|---|
| OS and hardware / CimCmdlets | Get-CimClass, Get-CimInstance, Get-CimSession, Get-ComputerInfo, Get-HotFix | Invoke-CimMethod, New-CimSession, Remove-CimSession |
| Process / Management | Get-Process, Wait-Process, Get-ComputerInfo | Start-Process, Stop-Process (exact owned process only), Debug-Process (authorized) |
| Services / Management | Get-Service, Get-CimInstance Win32_Service | New-Service, Set-Service, Start-Service, Stop-Service, Restart-Service, Suspend-Service, Resume-Service, Remove-Service (PS6+) |
| Counters / Diagnostics | Get-Counter, Import-Counter | Export-Counter, logman.exe (PerfMon collection) |
| LocalAccounts | Get-LocalUser, Get-LocalGroup, Get-LocalGroupMember | New-LocalUser, Set-LocalUser, Enable-LocalUser, Disable-LocalUser, Rename-LocalUser, Remove-LocalUser, New-LocalGroup, Add-LocalGroupMember, Remove-LocalGroupMember |
| Security / Management, Security | Get-Acl, Get-AuthenticodeSignature, Get-Credential | Set-Acl, Set-AuthenticodeSignature; obtain credentials only by approved process |
| Eventing / Diagnostics | Get-WinEvent, Get-EventLog (classic only, PS5.1) | New-EventLog, Write-EventLog (classic PS5.1 only), Limit-EventLog (classic); wevtutil for modern channels |
| Task Scheduler / ScheduledTasks | Get-ScheduledTask, Get-ScheduledTaskInfo, Export-ScheduledTask | New-ScheduledTaskAction/Trigger/Principal/SettingsSet, New-ScheduledTask, Register-ScheduledTask, Set-ScheduledTask, Start/Stop/Enable/Disable/Unregister-ScheduledTask |
| Storage | Get-Disk, Get-Partition, Get-Volume, Get-PhysicalDisk, Get-StoragePool, Get-VirtualDisk, Get-StorageJob | Initialize-Disk, New-Partition, Format-Volume, Resize-Partition, Set-Partition, Repair-Volume, New-StoragePool/New-VirtualDisk (disposable disk only) |
| SMB / SmbShare | Get-SmbShare, Get-SmbShareAccess, Get-SmbConnection, Get-SmbSession, Get-SmbOpenFile, Get-SmbServerConfiguration | New-SmbShare, Grant/Revoke-SmbShareAccess, Set-SmbShare, Remove-SmbShare, Set-SmbServerConfiguration |
| ServerManager | Get-WindowsFeature | Install-WindowsFeature, Uninstall-WindowsFeature |
| DISM | Get-WindowsOptionalFeature -Online, Get-WindowsCapability -Online, Get-WindowsPackage -Online | Enable/Disable-WindowsOptionalFeature, Add/Remove-WindowsCapability, Repair-WindowsImage (approved maintenance) |
| Windows updates | Get-HotFix, Get-WindowsPackage, Windows Update settings/WSUS | supported update policy and tooling; Get-HotFix is not complete update history |

```powershell
Get-ComputerInfo -Property WindowsProductName,OsBuildNumber
Get-CimInstance Win32_OperatingSystem | Select Caption,LastBootUpTime
Get-Process -Id $PID | Select Id,ProcessName,Handles,WorkingSet64
Get-Service | Where-Object Status -eq Running | Select -First 10 Name,DisplayName
Get-WinEvent -ListLog System | Select LogName,RecordCount,LogMode,MaximumSizeInBytes
Get-ScheduledTask | Group-Object State
Get-Volume | Select DriveLetter,FileSystem,HealthStatus,SizeRemaining
Get-Acl -LiteralPath $env:TEMP | Select Owner,AccessToString
```

Links: [tools](../../tools/docs/system-and-performance.md), [accounts](../../accounts/docs/accounts-complete.md), [services](../../services/docs/services-complete.md), [storage](../../storage/docs/storage-complete.md), [registry](../../registry/docs/registry-complete.md), [scheduled tasks](../../scheduled-tasks/docs/task-scheduler-reference.md).

## 4. Network and identity command families

| Module / role | Observe | Configure only in authorized lab |
|---|---|---|
| NetTCPIP | Get-NetIPConfiguration, Get-NetIPAddress, Get-NetIPInterface, Get-NetRoute, Get-NetNeighbor, Get-NetTCPConnection, Get-NetUDPEndpoint, Test-NetConnection | New/Set/Remove-NetIPAddress, New/Set/Remove-NetRoute, Set-NetIPInterface |
| NetAdapter | Get-NetAdapter, Get-NetAdapterStatistics, Get-NetAdapterAdvancedProperty | Enable/Disable/Restart-NetAdapter, Set-NetAdapterAdvancedProperty |
| DnsClient | Resolve-DnsName, Get-DnsClient, Get-DnsClientServerAddress, Get-DnsClientCache | Set-DnsClient, Set-DnsClientServerAddress, Clear-DnsClientCache, Register-DnsClient |
| DnsServer | Get-DnsServerZone, Get-DnsServerResourceRecord, Get-DnsServerForwarder, Get-DnsServerDiagnostics | Add-DnsServerPrimaryZone, Add-DnsServerResourceRecordA, Set-DnsServerResourceRecord, Remove-DnsServerResourceRecord |
| DhcpServer | Get-DhcpServerv4Scope, Get-DhcpServerv4Lease, Get-DhcpServerv4OptionValue, Get-DhcpServerAuditLog | Add-DhcpServerv4Scope, Set-DhcpServerv4OptionValue, Add-DhcpServerv4Reservation, Backup-DhcpServer, Add-DhcpServerInDC |
| NetSecurity | Get-NetFirewallProfile, Get-NetFirewallRule, Get-NetFirewallPortFilter, Get-NetFirewallAddressFilter, Get-NetIPsecRule | New/Set/Enable/Disable/Remove-NetFirewallRule, Set-NetFirewallProfile |
| ActiveDirectory | Get-ADDomain, Get-ADForest, Get-ADDomainController, Get-ADUser, Get-ADComputer, Get-ADGroup, Get-ADGroupMember, Get-ADObject, Search-ADAccount, Get-ADReplicationPartnerMetadata | New/Set/Enable/Disable/Remove-ADUser, New-ADGroup, Add/Remove-ADGroupMember, New-ADOrganizationalUnit, Move-ADObject, Set-ADAccountPassword, Unlock-ADAccount |
| GroupPolicy | Get-GPO, Get-GPOReport, Get-GPInheritance, Get-GPPermission, Get-GPResultantSetOfPolicy | New-GPO, New-GPLink, Set-GPLink, Set-GPRegistryValue, Backup-GPO, Restore-GPO, Invoke-GPUpdate |
| ADDSDeployment | Test-ADDSForestInstallation, Test-ADDSDomainControllerInstallation | Install-ADDSForest, Install-ADDSDomainController, Uninstall-ADDSDomainController |
| PKI/ADCSAdministration | Get-ChildItem Cert:\LocalMachine\My, Get-CATemplate, Get-CACrlDistributionPoint | Get-Certificate (enrollment), Import-Certificate, Export-Certificate, approved private-key operations, role cmdlets |
| ADFS | Get-AdfsProperties, Get-AdfsRelyingPartyTrust, Get-AdfsCertificate, Get-AdfsEndpoint, Get-AdfsGlobalAuthenticationPolicy | Install-AdfsFarm, Add-AdfsRelyingPartyTrust, Set-AdfsRelyingPartyTrust, Set-AdfsProperties |
| Remoting | Test-WSMan, Get-PSSession, Get-PSSessionConfiguration, Get-CimSession | New/Enter/Exit/Remove-PSSession, Invoke-Command, Connect/Disconnect-PSSession, New-CimSession, Register-PSSessionConfiguration (approved) |

```powershell
Get-NetIPConfiguration
Get-NetTCPConnection -State Listen | Select LocalAddress,LocalPort,OwningProcess
Resolve-DnsName fs01.lab.example  # lab after DNS setup
Test-NetConnection fs01.lab.example -Port 445
Get-NetFirewallRule -PolicyStore ActiveStore | Group-Object Enabled
# Only on AD management host:
# Get-ADUser priya -Properties Department,Enabled,PasswordLastSet
# Get-ADDomainController -Filter *
# Get-GPO -All | Select DisplayName,Id,GpoStatus
```

Learn the right account and server before running cmdlets: a DC, CA, AD FS node, DHCP server and local CL01 have different authorities. See [networking](../../networking/docs/networking.md), [AD DS](../../active-directory/docs/active-directory-complete.md), [authentication](../../authentication/docs/authentication-complete.md), [AD CS](../../certificates/docs/certificates-complete.md), [AD FS](../../ad-fs/docs/ad-fs-complete.md). Native tools klist, nltest, repadmin, dcdiag, setspn, certutil and wevtutil are executable commands, not PowerShell cmdlets; check exit and parse carefully.

## 5. Other roles, security and automation

| Area | Inspect | Change in separate approved lab |
|---|---|---|
| IIS WebAdministration | Get-Website, Get-WebAppPoolState, Get-WebBinding, Get-WebConfigurationProperty | New-Website, New-WebAppPool, New-WebBinding, Set-WebConfigurationProperty, Start/Stop-WebAppPool |
| Hyper-V | Get-VM, Get-VMHost, Get-VMSwitch, Get-VMNetworkAdapter, Get-VHD, Get-VMSnapshot | New-VM, New-VMSwitch, Set-VM, Start/Stop-VM, Checkpoint-VM, Remove-VMSnapshot |
| FailoverClusters | Get-Cluster, Get-ClusterNode, Get-ClusterGroup, Get-ClusterResource, Get-ClusterQuorum | Test-Cluster (some tests disruptive), New-Cluster, Move-ClusterGroup, Set-ClusterQuorum (approved) |
| PrintManagement | Get-Printer, Get-PrinterPort, Get-PrinterDriver, Get-PrintJob | Add-Printer, Add-PrinterPort, Set-Printer, Remove-Printer |
| Defender | Get-MpComputerStatus, Get-MpPreference, Get-MpThreatDetection | Start-MpScan, Update-MpSignature (approved); never weaken controls to troubleshoot |
| BitLocker | Get-BitLockerVolume | Enable-BitLocker, Resume-BitLocker, Add-BitLockerKeyProtector (key custody/change plan required) |
| Backup | Get-WBPolicy, Get-WBBackupSet, Get-WBJob (role installed) | Start-WBBackup, role-supported recovery operations |
| Jobs | Get-Job, Receive-Job, Wait-Job | Start-Job, Stop-Job, Remove-Job |
| Web client | Invoke-WebRequest, Invoke-RestMethod | HTTP method with approved on-premises API and explicit authorization |
| Package management | Get-Package, Get-PackageProvider, Get-InstalledModule | Install-Package, Install-Module, Uninstall-Module only from approved sources |
| Configuration as code | Get-DscConfiguration, Get-DscLocalConfigurationManager (Windows PowerShell DSC if present) | supported DSC configuration deployment after design and test |

Desired State Configuration (DSC) has version-specific engines and resources: Windows PowerShell 5.1 LCM/MOF mechanisms differ from newer DSC versions. Do not mix syntax; check local modules and supported docs before designing. JEA is endpoint delegation, not an all-purpose unrestricted admin shell. For scheduled automation use [Task Scheduler](../../scheduled-tasks/docs/task-scheduler-reference.md), for roles see [role operations](../../server-roles/docs/roles-operations.md).

## 6. Native utilities that PowerShell calls

Start with the detailed [netsh network shell lesson](../../tools/docs/netsh.md), which demonstrates native command grammar, configuration, exit codes and the structured PowerShell equivalents. Other native utilities are queued in the [depth review](../../overview/docs/windows-depth-review.md).

| Task | Executable | PowerShell equivalent or complement |
|---|---|---|
| Identity / policy | whoami, gpresult, auditpol, secedit | Get-Acl, Get-GPOReport, Get-ADUser |
| Connectivity | ping, tracert, pathping, ipconfig, route, arp, netstat, nslookup, netsh | Test-NetConnection, Get-NetRoute, Resolve-DnsName |
| System / processes | systeminfo, tasklist, driverquery, msinfo32, perfmon, resmon | Get-ComputerInfo, Get-Process, Get-Counter |
| Filesystem | icacls, fsutil, robocopy, diskpart, chkdsk | Get-Acl, Storage, Copy-Item |
| Event logs | wevtutil, eventcreate, wecutil | Get-WinEvent, event provider APIs |
| Services / tasks | sc.exe, schtasks.exe | Get-Service, ScheduledTasks |
| Directory / certificates | nltest, dcdiag, repadmin, netdom, setspn, certutil, certreq, klist | AD/PKI cmdlets |
| Repair / updates | dism, sfc, wbadmin, manage-bde | DISM module, backup, BitLocker |

Use exe suffix where aliases collide (sc is Set-Content in Windows PowerShell). robocopy uses 0–7 for successful/no-failure conditions and 8+ for failures, unlike simple zero-only rules; interpret documented status. Diskpart, chkdsk repair, netdom reset, certutil configuration, wevtutil clear and sfc repair are not harmless inspection commands. See official [Windows command reference](https://learn.microsoft.com/windows-server/administration/windows-commands/windows-commands).

## 7. Build a repeatable administration pipeline

**Read, decide, act and verify.**

```mermaid
flowchart TD
    A["Discover command and installed version"] --> B["Inventory target state"]
    B --> C{"Change needed and approved?"}
    C -->|No| D["Report current state"]
    C -->|Yes| E["Validate target and preconditions"]
    E --> F["Execute bounded change"]
    F --> G{"Independent verification passes?"}
    G -->|Yes| H["Record result"]
    G -->|No| I["Capture error and use approved rollback"]
```

Read → validate → select exact target → preview/remediate only approved drift → verify actual state and evidence → log result → return status. Start with small data, request least privilege, preserve old state, design repeated executions to be safe.

```powershell
$services = 'EventLog','Schedule','W32Time'
$report = foreach ($name in $services) {
    try {
        $svc = Get-Service -Name $name -ErrorAction Stop
        [pscustomobject]@{Computer=$env:COMPUTERNAME;Utc=[datetime]::UtcNow.ToString('o');Name=$name;State=[string]$svc.Status;ReadStatus='OK'}
    } catch {
        [pscustomobject]@{Computer=$env:COMPUTERNAME;Utc=[datetime]::UtcNow.ToString('o');Name=$name;State=$null;ReadStatus='Unavailable'}
    }
}
$report | Format-Table
```

Read-only. A stopped service may be expected; do not automatically restart based on this report. Use explicit desired state per approved role, validate service conditions and dependencies, schedule separately and alert on stale output. Test with known running, valid stopped and nonexistent names. Use [log lifecycle](../../logging/docs/log-lifecycle.md) for a complete capacity/archive workflow.

References: [PowerShell modules](https://learn.microsoft.com/powershell/module/), [Windows Server PowerShell](https://learn.microsoft.com/powershell/windows/get-started), [PowerShell core about topics](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/).
