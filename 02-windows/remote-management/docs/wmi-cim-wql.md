# 14.02 — WMI, CIM, providers, WQL and remote queries

[14.01 RPC/DCOM](rpc-dcom-smb.md) · [Chapter guide](../../14-remote-management/README.md) · [14.03 WinRM →](winrm-wsman.md)

**Lab:** FS01 Windows member, CL01 domain workstation. Use Windows PowerShell 5.1 or installed PowerShell 7 on compatible Windows. Live validation pending.

## 1. Why WMI exists

Like Linux /proc, /sys and various management APIs, Windows must expose information about processes, disks, devices and services. CIM (Common Information Model) is the object model specification; WBEM (Web-Based Enterprise Management) describes management architecture; WMI (Windows Management Instrumentation) is the Windows infrastructure implementing management through providers. PowerShell CIM cmdlets retrieve objects through a supported local or remote transport. WQL (WMI Query Language) is a SQL-like language for requesting instance and event data.

```mermaid
flowchart TD
    C["Client: Get-CimInstance, wbemtest or application"] --> T["Local COM or remote WS-Man/DCOM"]
    T --> W["Winmgmt WMI service"]
    W --> N["Namespace and authorization"]
    N --> R["Repository: definitions and persistent data"]
    N --> P["Provider in WmiPrvSE or other host"]
    P --> O["Live OS, driver, registry or application data"]
    O --> P
    P --> C
```

The repository under %SystemRoot%\System32\wbem\Repository is not a process log. MOF (Managed Object Format) defines classes, qualifiers, properties and sometimes instance/provider registration. Providers implement actual retrieval or methods and can be dynamic. WmiPrvSE.exe is a legitimate provider host, sometimes with multiple instances. It is not necessarily the initiating client for every operation. A high-CPU provider may be servicing a busy remote or local client.

Do not delete/rebuild the repository because one query failed. Read-only check winmgmt /verifyrepository may reveal repository consistency, not correctness of every provider. Repair/reset procedures are last-resort supported troubleshooting with backup and change approval.

## 2. Understand the object hierarchy

| Term | Example |
|---|---|
| Namespace | root/cimv2, root/StandardCimv2, root/subscription |
| Class | Win32_Service |
| Instance | The EventLog service |
| Key property | Name for Win32_Service |
| Property | State, StartMode, ProcessId |
| Method | StartService, StopService, Change |
| Association | Relationship between a disk, partitions and logical drives |
| Qualifier | Metadata about a class, property or method |

```powershell
Get-Service Winmgmt
Get-CimInstance -Namespace root -ClassName __Namespace | Select-Object Name
Get-CimClass -Namespace root/cimv2 -ClassName 'Win32_*' |
    Select-Object -First 20 CimClassName
$cls = Get-CimClass -Namespace root/cimv2 -ClassName Win32_Service
$cls.CimClassProperties | Select-Object Name,CimType,Flags
$cls.CimClassMethods | Select-Object Name,ReturnType,Parameters
Get-CimInstance -ClassName Win32_Service -Filter "Name='EventLog'" |
    Format-List Name,State,StartMode,ProcessId,CimSystemProperties
```

Get-CimClass discovers the schema without enumerating every instance. Method discovery does not call methods. Win32_Service exposes start/stop methods; invoking them changes state. Use read-only queries first, service controls from Chapter 05 for approved changes.

## 3. WQL syntax — filtering at the source

```powershell
# Projection (specific columns) and equality
Get-CimInstance -Query "SELECT Name,State FROM Win32_Service WHERE Name='EventLog'"
# AND, OR, NOT, comparison, LIKE
Get-CimInstance -Query "SELECT Name,State,StartMode FROM Win32_Service WHERE State='Running' AND StartMode='Auto'"
Get-CimInstance -Query "SELECT Name,ProcessId FROM Win32_Process WHERE Name LIKE 'powershell%'"
Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3'
Get-CimInstance Win32_Service -Filter "Name='EventLog'" -Property Name,State,StartMode
```

| Operator/keyword | Meaning |
|---|---|
| SELECT | Properties to request |
| FROM | One WMI class |
| WHERE | Provider-side condition |
| =, != or <>, <, >, <=, >= | Comparisons |
| AND, OR, NOT, parentheses | Combine conditions |
| LIKE | Pattern, % multiple characters, _ single character |
| IS NULL / IS NOT NULL | Missing/null values |
| ASSOCIATORS OF / REFERENCES OF | Association queries |
| WITHIN | Polling interval in applicable intrinsic event queries |

WQL is not general relational SQL: no ordinary JOIN, GROUP BY, ORDER BY as in a SQL database. Use associations or PowerShell object processing. Not all providers optimize all filters/projections; measure. Quote strings according to WQL language; never concatenate arbitrary unvalidated text into a query. For exact known values use a fixed filter.

```powershell
$os = Get-CimInstance Win32_OperatingSystem
$os | Select-Object Caption,Version,BuildNumber,LastBootUpTime,
    @{n='UptimeHours';e={[math]::Round(((Get-Date)-$_.LastBootUpTime).TotalHours,1)}}
Get-CimInstance Win32_Process -Filter "Name='notepad.exe'" |
    Select-Object Name,ProcessId,ParentProcessId,CreationDate
Get-CimInstance Win32_Service -Filter "State='Running'" |
    Group-Object StartMode | Select-Object Name,Count
```

Provider filter vs PowerShell Where-Object: the former asks for matching instances before transport; the latter filters objects already returned. Select-Object is output projection, Format-Table is presentation (not machine data). Avoid exporting CommandLine for all processes because it may contain secrets.

## 4. Common class inventory

| Task | Namespace/class or native equivalent |
|---|---|
| OS/build/uptime | root/cimv2: Win32_OperatingSystem |
| Host/memory/domain | Win32_ComputerSystem |
| Firmware inventory | Win32_BIOS |
| Process list | Win32_Process, Get-Process |
| Services/drivers | Win32_Service, Win32_SystemDriver |
| Disk and volume | Win32_DiskDrive, Win32_DiskPartition, Win32_LogicalDisk, Win32_Volume |
| Network settings | root/StandardCimv2: MSFT_NetIPInterface, MSFT_NetIPAddress; NetTCPIP cmdlets |
| Network adapter | Win32_NetworkAdapter, modern Get-NetAdapter |
| Installed updates subset | Win32_QuickFixEngineering, Get-HotFix; not all updates |
| Performance | Win32_PerfFormattedData_PerfOS_Processor and related classes, Get-Counter |
| Scheduled tasks | root/Microsoft/Windows/TaskScheduler, ScheduledTasks module |
| Security Center | root/SecurityCenter2 where supported (primarily client) |

Inspect installed namespace/class. Avoid Win32_Product inventory: its enumeration can trigger Windows Installer consistency checks/reconfiguration. Use installed software inventory/registry and package management as covered in foundational chapters. WMI namespaces differ by edition and installed roles.

```powershell
$disk = Get-CimInstance Win32_DiskDrive | Select-Object -First 1
if ($disk) { Get-CimAssociatedInstance -InputObject $disk -Association Win32_DiskDriveToDiskPartition }
Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'" |
    Select-Object Name,PercentProcessorTime
```

## 5. Local and remote CIM sessions

| Method | Transport and runtime |
|---|---|
| Get-CimInstance without computer/session | Local CIM access using local provider infrastructure |
| New-CimSession -ComputerName | WS-Management normally |
| New-CimSessionOption -Protocol Dcom | Explicit DCOM (Windows and supported provider) |
| Get-WmiObject (legacy 5.1) | WMI/DCOM model; not available in PS7 |
| wmimgmt.msc / wbemtest.exe | Native administration/test UI; local and supported remote WMI |
| wmic.exe | Legacy deprecated tool; may be absent, use CIM cmdlets instead |

```powershell
# CL01: authorized identity; prepare WinRM in 14.03 before remote WS-Man test
$target = 'fs01.lab.example'
$s = New-CimSession -ComputerName $target -Authentication Kerberos
try {
    Get-CimInstance -CimSession $s -ClassName Win32_OperatingSystem |
        Select-Object PSComputerName,Caption,LastBootUpTime
    Get-CimInstance -CimSession $s -ClassName Win32_Service -Filter "Name='EventLog'"
    Get-CimSession
} finally {
    Remove-CimSession $s
}
```

A session may be reused across several calls. CIM uses typed classes/instances; a PSSession instead executes PowerShell in a server-side runspace. Remote methods via Invoke-CimMethod may be state-changing. Inspect method signature using Get-CimClass, validate permissions and use a known safe local method only if appropriate to the lab.

For DCOM compare the same query with approved WMI-specific firewall access:

```powershell
$option = New-CimSessionOption -Protocol Dcom
$d = New-CimSession -ComputerName 'fs01.lab.example' -SessionOption $option
try {
    Get-CimInstance -CimSession $d -ClassName Win32_OperatingSystem |
        Select-Object PSComputerName,Caption,LastBootUpTime
} finally {
    Remove-CimSession $d
}
```

The DCOM session does not require a WinRM listener. A provider's access controls and supported remote behavior still apply.

## 6. Grant narrow WMI access

Create or reuse a dedicated domain group GG-Lab-WmiRead; put only the authorized test identity in it and refresh sign-in. On FS01 use wmimgmt.msc → WMI Control Properties → Security → Root → CIMV2 → Security. Add group with Enable Account and Remote Enable on this namespace only. Do not grant Execute Methods, Full Write, Provider Write, Edit Security or broad inherited rights without requirement. Namespace permissions can inherit; review explicit and inherited entries.

For WS-Man transport review WinRM resource ACL and, if appropriate, membership in local Remote Management Users (see 14.03). For DCOM review documented remote launch/access/activation permissions in Component Services and the WMI-specific firewall group. Some built-in provider operations require additional specific rights even when namespace access is allowed. Remote UAC restrictions affect local administrative accounts; prefer an appropriately delegated domain account and do not bypass the restrictions.

```mermaid
flowchart TD
    A["Authorized CL01 user"] --> B["WS-Man or DCOM authentication"]
    B --> C["Transport ACL and applicable remote rights"]
    C --> D["root/cimv2 namespace access"]
    D --> E["Provider and object checks"]
    E --> F["Read-only result"]
    D -->|Denied| X["Access denied"]
    E -->|Denied| X
```

Test a nonadmin permitted user and a user outside the group in separate fresh sessions. Record the exact identity and transport. The result differs from granting an interactive shell. If removing lab access, remove only the added namespace ACE and group membership; preserve original ACL.

## 7. WMI events and subscriptions

Intrinsic events are changes to managed instances (e.g. __InstanceCreationEvent with WITHIN polling); extrinsic events are emitted by a provider (Win32_ProcessStartTrace). Temporary subscriptions exist while the subscriber is active; permanent subscriptions use persisted filter, consumer and binding objects in root/subscription. Legitimate monitoring may use them. A registration is not proof a consumer executed.

```mermaid
flowchart LR
    P["Provider emits event"] --> F["Event filter condition"]
    F --> B["Registered binding"]
    B --> C["Consumer response"]
    C --> E["Independent evidence of action"]
    B --> S["Sysmon registration evidence if enabled"]
```

Safe transient local experiment: subscribe to process-start event and launch Notepad from the console. This does not create a permanent consumer. Clean up even if the event does not arrive.

```powershell
$id = 'Lab.ProcessStart'
if (Get-EventSubscriber -SourceIdentifier $id -ErrorAction SilentlyContinue) { throw 'Existing subscription' }
Register-CimIndicationEvent -Namespace root/cimv2 -Query 'SELECT * FROM Win32_ProcessStartTrace' -SourceIdentifier $id | Out-Null
try {
    Start-Process notepad.exe
    $e = Wait-Event -SourceIdentifier $id -Timeout 15
    if ($e) {
        $e.SourceEventArgs.NewEvent | Select-Object ProcessName,ProcessID,ParentProcessID
    }
} finally {
    Unregister-Event -SourceIdentifier $id -ErrorAction SilentlyContinue
    Get-Event -SourceIdentifier $id -ErrorAction SilentlyContinue | Remove-Event
}
```

Event can belong to another concurrently starting process. Close the launched Notepad manually. Inventory permanent objects without creating, removing or triggering consumers:

```powershell
foreach ($class in '__EventFilter','__EventConsumer','__FilterToConsumerBinding') {
    Get-CimInstance -Namespace root/subscription -ClassName $class |
        Select-Object CimClass,CimSystemProperties,Name,Filter,Consumer
}
```

Protect consumer configuration; it can contain sensitive commands. Sysmon 19,20,21 describe filter, consumer and binding registration when configured. Use approved inventory baseline plus process and other evidence for an unexpected subscription.

## 8. Troubleshoot and log

```powershell
Get-WinEvent -ListLog '*WMI-Activity*'
Get-WinEvent -FilterHashtable @{
    LogName='Microsoft-Windows-WMI-Activity/Operational'; StartTime=(Get-Date).AddHours(-1)
} -MaxEvents 30 | Select-Object TimeCreated,Id,RecordId,ProviderName
```

5857 provider activity/start and 5858 operation errors (including cancellation) can provide provider/operation/client and result information. 5859–5861 are scenario-dependent subscription-related events; inspect local provider definitions, not universal event-to-action mappings. Operational logging does not record every successful read. For namespace audits and Security 4662 object server WMI, read 14.08 before attempting an approved test.

| Error | Usual first check |
|---|---|
| 0x8004100E | Invalid namespace or unavailable role |
| 0x80041010 | Invalid class |
| 0x80041003 | WMI access denied; namespace/provider identity |
| 0x80041017 | Invalid query syntax |
| 0x800706BA | RPC unavailable on applicable DCOM path |
| WS-Man errors | WinRM listener, auth, ACL, provider |
| Slow query | Provider, projection/filter, client PID and timing |

Do not reset WMI or disable firewall to solve an isolated denial. Use wbemtest local/remote with the same namespace and query as a control; use WMI tracing only within approved time bounds and restore previous state.

## References

- [WMI architecture](https://learn.microsoft.com/en-us/windows/win32/wmisdk/wmi-architecture)
- [WQL](https://learn.microsoft.com/en-us/windows/win32/wmisdk/wql-sql-for-wmi)
- [Connecting to WMI remotely](https://learn.microsoft.com/en-us/windows/win32/wmisdk/connecting-to-wmi-remotely-starting-with-vista)
- [WMI namespace access](https://learn.microsoft.com/en-us/windows/win32/wmisdk/access-to-wmi-namespaces)
- [CIM sessions](https://learn.microsoft.com/en-us/powershell/module/cimcmdlets/new-cimsession)
- [WMI high CPU troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-server/system-management-components/troubleshoot-wmi-high-cpu-issues)

[14.03 WinRM and WS-Man →](winrm-wsman.md)
