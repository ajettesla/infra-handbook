# Windows log lifecycle: size, retention, rotation, archive and automation

**Chapter 17 · Further study 17.01 — Windows logging and auditing**

[Main lesson](logging.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [Next → 17.02 Audit policy](audit-policy-reference.md) · [17.09 Channel retention lab](channel-retention-lab.md)

> Draft; Windows Server 2022/2025 and Windows 11; use a disposable VM, approved restricted storage and console access. Live lab test pending. This extends [Part 4 of the logging book](logging.md#41-size-a-channel-and-choose-how-it-fills).

## 1. Why Windows has several rotation mechanisms

Linux logrotate manages many ordinary text files. Windows Event Log service owns live structured EVTX logs, whereas application writers may use text files, IIS W3C files, DHCP weekday logs, SQL error logs, ETW traces, or their own storage. There is no single global Windows equivalent of logrotate. The writer owns open-file behavior and rotation. A collector has its own bookmark, file offset and durable buffering; destination data retention is yet another policy.

**Source rotation, collection cursor and receiver retention are independent.**

```mermaid
flowchart TD
    A["Producer: Event Log, application writer or ETW"] --> S["Active source storage"]
    S --> B["Configured rotation or full-log behavior"]
    B --> C["Archive where supported and configured"]
    S --> R["Reader bookmark or file offset"]
    R --> Q["Collection queue and receiver"]
    Q --> T["Receiver retention and searchable data"]
    T --> H["Cold archive per approved policy"]
```

| Term | Meaning |
|---|---|
| Capacity | bytes allocated/allowed for an active log |
| Retention | how long records are retrievable |
| Rotation | what happens when size/time boundary is reached |
| Rollover | close or reuse active storage and begin another generation |
| Archive | completed or exported copy kept separately |
| Export | copy selected or all current records without clearing the source |
| Backup | independently retained verified copy |
| Purge | deletion according to approved retention/hold policy |
| Bookmark/checkpoint | reader's last durable progress, not an archive |

Security 1102 can indicate Security log clearing; absence of 1102 does not prove continuity. Overwrite, service outages, provider configuration, time changes, authentication, filters and inaccessible logs can all explain gaps. Never clear a log to test rotation; do not delete, rename, compress or truncate an active EVTX file from the filesystem.

## 2. EVTX channels and their retention settings

**Event channel capacity behavior.**

```mermaid
flowchart TD
    A["Provider event reaches channel"] --> B{"Log at maximum size?"}
    B -->|No| C["Append record"]
    B -->|Yes| D{"Configured mode"}
    D -->|Circular| E["Overwrite oldest records as needed"]
    D -->|Retain| F["Do not overwrite existing records; new events may fail"]
    D -->|AutoBackup| G["Archive full log and continue if storage available"]
    E --> C
    G --> C
    C --> V["Monitor channel and collection health"]
    F --> V
```

Event Log channel settings include enabled flag, path, size, mode, permissions, publisher configuration, and policy. Default EVTX paths are under %SystemRoot%\System32\winevt\Logs, but inspect the actual path. Channel names containing slashes map to names such as Microsoft-Windows-TaskScheduler%4Operational.evtx on typical systems. Do not construct filenames from names when a supported API can report them.

| Event Viewer Properties | wevtutil sl options | Get-WinEvent LogMode | When full |
|---|---|---|---|
| Overwrite events as needed | /rt:false /ab:false | Circular | oldest replaced |
| Archive the log when full | /rt:true /ab:true | AutoBackup | full file archived, new active log |
| Do not overwrite events | /rt:true /ab:false | Retain | new events cannot be added once full until resolved |

AutoBackup requires retention true; mode availability varies by channel. Debug/analytic ETW channels and Security have additional considerations. A retention mode is not a number of days. Archive files can fill the disk unless separately shipped and managed. The Security log has special audit-full policies; do not deliberately fill it.

```powershell
$channel = 'Application'
wevtutil.exe gl $channel
wevtutil.exe gli $channel
Get-WinEvent -ListLog $channel | Format-List LogName,IsEnabled,LogType,LogMode,LogFilePath,MaximumSizeInBytes,FileSize,RecordCount
Get-WinEvent -LogName $channel -Oldest -MaxEvents 1 | Select TimeCreated,RecordId
Get-WinEvent -LogName $channel -MaxEvents 1 | Select TimeCreated,RecordId
```

If empty, history cannot be measured; distinguish an access error or disabled channel from zero events. An old-to-new window is observed coverage, not guaranteed continuous coverage or future retention.

### 2.1 Calculate required capacity

Measure event rates during quiet and peak periods, typical storage bytes per event, largest outage (including collector catch-up), required investigation lookback, and growth margin. File size can plateau in circular mode. An event XML string length is an estimate, not the physical EVTX contribution.

```powershell
$eps = 35
$bytesPerEvent = 1600
$hours = 48
$margin = 1.5
$requiredBytes = $eps * $bytesPerEvent * $hours * 3600 * $margin
[math]::Ceiling($requiredBytes / 1GB)
```

This illustrative calculation gives about 14 GiB after rounding up. Validate disk capacity and real rate before any application. Collectors also need enough capacity to hold outages and process live catch-up. Define warning thresholds based on measured time-to-full and maximum outage, not a universal percent.

### 2.2 Local GUI, CLI and Group Policy

Local GUI: eventvwr.msc → Windows Logs → Application → Properties. Record maximum log size in KB and existing overwrite behavior. Save a private current export before changing anything. In a locally managed disposable host, choose Archive when full only as a separate exercise with space monitoring, then inspect configuration. Do not fill the live log intentionally. Group Policy: Computer Configuration → Administrative Templates → Windows Components → Event Log Service → applicable channel (Application, Security, Setup, System); inspect available policy templates. A domain policy owner should configure size/retention there, then validate resultant policy after refresh. Local edits may not persist.

CLI / PowerShell alternative: read original configuration, export events, change only authorized Application mode/size. Use minimum 1 MiB and multiples of 64 KiB for the example. Choose a size no smaller than original. Save exact original MaximumSizeInBytes and LogMode privately. Never reduce log size until required history is protected.

```powershell
# Read first, in an elevated locally managed disposable VM:
$name = 'Application'
$before = Get-WinEvent -ListLog $name -ErrorAction Stop
$before | Select LogName,LogMode,MaximumSizeInBytes,LogFilePath
$target = [math]::Max([long]$before.MaximumSizeInBytes,64MB)
# Review first, then uncomment only with approval and adequate free space:
# wevtutil.exe sl $name "/ms:$target" /rt:true /ab:true
# if ($LASTEXITCODE -ne 0) { throw 'Configuration change failed' }
wevtutil.exe gl $name
```

PowerShell .NET alternative: EventLogConfiguration has LogMode, MaximumSizeInBytes and SaveChanges; Get-WinEvent -ListLog returns that class. Changing a property in memory is not persistence. Do not use two writers (GUI, CLI and .NET) concurrently.

```powershell
$config = Get-WinEvent -ListLog Application
$config.LogMode
$config.MaximumSizeInBytes
# Separate approved alternative to previous CLI (not both):
# $config.MaximumSizeInBytes = $target
# $config.LogMode = [System.Diagnostics.Eventing.Reader.EventLogMode]::AutoBackup
# $config.SaveChanges()
```

Restore the saved mode by using matching /rt and /ab switches together (Circular false,false; Retain true,false; AutoBackup true,true). Preserve archive evidence. Restore original size only after approving any loss risk; in shared or production logs leave the larger size until a maintenance plan is reviewed. Verify settings and a fresh known event and compare policy/results. For an actual full rollover test use a separate custom lab channel with a reviewed manifest and controlled producer in a disposable VM, not Security or a shared channel; alternatively simulate with isolated text files below.

## 3. Read-only retention automation

[Get-EventLogHealth.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Get-EventLogHealth.ps1) reads enabled state, capacity, file size, log mode, record count, oldest/newest UTC and read status for specified channels. It does not enable/clear/change them.

```powershell
& .\02-windows\logging\scripts\Get-EventLogHealth.ps1 -LogName 'Application','System','Microsoft-Windows-TaskScheduler/Operational' |
    Format-Table LogName,Enabled,LogMode,SizeMiB,OldestUtc,NewestUtc,ReadStatus
```

Use a restricted directory and Export-Csv to capture periodic results. Do not export descriptions, commands or secrets. Test an invalid channel; it must appear with Unknown rather than zero. For high-volume sources measure regularly; a newly enabled or quiet log may have a short window despite ample capacity. Circular logs can have healthy capacity and old-record loss by design; compare earliest timestamp with target retention and collector outage, not just percent full.

## 4. Export, validate and preserve archives

Event Viewer → select a log → Save All Events As → .evtx. Use supported API or wevtutil epl, not file copying of an open live channel. Exports are snapshots; overlap between consecutive exports is expected, not exactly-once ingestion. wevtutil al archives an existing exported EVTX with localized message resources where supported so it can be read away from the source; it is different from automatic full-log rotation. Retain the accompanying locale metadata if used.

```powershell
# Use a private approved folder already created with appropriate ACLs.
$root = 'C:\LabArchives'
$target = Join-Path $root ('Application-' + [guid]::NewGuid().ToString('N') + '.evtx')
wevtutil.exe epl Application "$target" /ow:false
if ($LASTEXITCODE -ne 0) { throw 'Export failed' }
Get-WinEvent -Path $target -MaxEvents 1 | Select TimeCreated,Id,RecordId,ProviderName
Get-FileHash -LiteralPath $target -Algorithm SHA256
```

An exported file's hash proves unchanged bytes relative to the stored hash, not truth of events or that all records were preserved. Record source host/channel, export UTC, file size, hash, query/filter and collector state. Verify in another authorized system with Event Viewer Open Saved Log or Get-WinEvent -Path; rendered Message may lack provider resources, while XML still carries fields. Do not store Security or private event bodies in Git.

[Export-EventArchive.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Export-EventArchive.ps1) creates uniquely named read-only snapshots and a SHA256 manifest in an **existing approved private directory**. It skips an explicitly empty channel, reports error if unavailable, checks readability of a nonempty export and exits nonzero for partial failure. It does not clear a source log or delete archives.

```powershell
$root = 'C:\LabArchives' # replace with reviewed private existing directory
Get-Acl -LiteralPath $root | Format-List Owner,Access
& "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -File (Resolve-Path '.\02-windows\logging\scripts\Export-EventArchive.ps1').Path -ArchiveRoot $root
$LASTEXITCODE
Get-ChildItem -LiteralPath $root -File | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 5 Name,Length,LastWriteTimeUtc
```

By default the script exports Application and System; choose approved extra channels only as a direct PowerShell call with proper access. Explicitly ensure destination volume has room for multiple source-sized exports. Every run creates a manifest with per-channel status; if manifest fails, do not claim a successful archiving run. Verify hashes before transfer and again after copy. For a guaranteed coverage interval, use a durable event subscription plus retention design; repeated snapshots alone can miss events overwritten between runs.

## 5. Application text and trace rotations

| Producer | Typical storage (inspect actual config) | Full behavior / configure |
|---|---|---|
| IIS W3C | %SystemDrive%\inetpub\logs\LogFiles\W3SVC* | IIS Manager site Logging: format, fields, directory, time or size rollover, local time naming option; cleanup separate |
| DHCP | %SystemRoot%\System32\dhcp\DhcpSrvLog-*.log | weekday file reuse and max audit size thresholds; Get/Set-DhcpServerAuditLog |
| Windows Firewall | configured LogFileName, often pfirewall.log | profile logging size in KiB; Get-NetFirewallProfile / Set-NetFirewallProfile; old records may be lost |
| Netlogon debug | %windir%\debug\netlogon.log and .bak | bounded diagnostic logs; avoid permanent verbose mode; follow domain troubleshooting |
| PowerShell transcription | configured directory per GPO or Start-Transcript | individual session text files; no global EVTX limit controls them |
| ETW/WPR/PerfMon | ETL or BLG output configured by session/data collector | circular/sequential trace settings, time/size and stop conditions; open ETL with supported reader |
| Application/service | configured file or logging framework | provider-specific rollover, close/reopen contract, retention and compression |
| SQL error logs | instance-specific ERRORLOG files | SQL Server-supported recycle and retention settings; never rename live file |

```powershell
Get-NetFirewallProfile | Select Name,LogFileName,LogMaxSizeKilobytes,LogAllowed,LogBlocked
# On DHCP server:
# Get-DhcpServerAuditLog
# On IIS host with WebAdministration:
# Get-Website | Select Name,Id,State,PhysicalPath,logFile
logman.exe query
```

For ordinary application text log rotation inspect writer format, path, encoding, multiline record boundaries, UTC/local timestamp, rename/reopen or copy/truncate behavior, archive naming, lock and file permissions. A Windows process may keep a handle open and disallow rename; copy-truncate can lose concurrent records. Prefer producer-supported rotation or a writer that closes and creates uniquely named generations. Collector must follow rename/create and handle file reuse without duplicating headers or losing tails.

### Safe synthetic text rotation (not an existing application)

```powershell
$lab = Join-Path $env:TEMP ('HandbookRotate-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $lab | Out-Null
$active = Join-Path $lab 'app.log'
1..12 | ForEach-Object {
    Add-Content -LiteralPath $active -Value ('{0:o} id={1}' -f [datetime]::UtcNow,$_) -Encoding UTF8
    if ((Get-Item -LiteralPath $active).Length -ge 120) {
        # Add-Content closed its own handle. This is the writer's directory.
        $closed = Join-Path $lab ('app-' + [guid]::NewGuid().ToString('N') + '.log')
        Move-Item -LiteralPath $active -Destination $closed -ErrorAction Stop
    }
}
Get-ChildItem -LiteralPath $lab -File | Select Name,Length
Get-ChildItem -LiteralPath $lab -File | Get-Content | Sort-Object
```

Check IDs 1–12 each appear once, across completed and current files. This is not a production logrotate service. A real writer must serialize writes, use explicit encoding, unique filenames, handle failures, and coordinate readers. For cleanup only the newly created GUID directory belongs to this lab.

## 6. Schedule log health and archive operations

1. Measure volume first. Choose archive frequency and channel list that preserve evidence without duplicating huge amounts of data or exhausting storage. For production prefer durable forwarding as primary delivery and independent approved archive policy.
2. Place the reviewed script in protected non-user-writable code storage. Use a separate restricted archive root, ideally on approved dedicated volume/off-host backup. Grant least privilege to read selected channels and write destination; Security log access requires appropriate rights. No secrets in arguments.
3. Prove the script outside Scheduler under its intended identity. Check manifest, hash, readable output, exit code and free space.
4. Create Task in taskschd.msc: General least-privilege approved principal; Trigger daily in quiet time; Action full Windows PowerShell path, arguments -NoProfile -NonInteractive -File "C:\LabScripts\Export-EventArchive.ps1" -ArchiveRoot "D:\LabArchives"; Start in C:\LabScripts; Settings IgnoreNew, suitable execution limit and bounded retry based on archive workload.
5. For PowerShell registration use [the scheduler reference](../../scheduled-tasks/docs/task-scheduler-reference.md) with the same argument/path and an appropriate principal; do not blindly use SYSTEM. The interactive test works only while signed in. Register a separate approved unattended identity only after proving rights and password lifecycle.
6. Force an authorized test run; compare TaskScheduler/Operational history, last result, manifest UTC/host, each file's hash and readable event. Then test a deliberately inaccessible path on an isolated job: expect failure and absence of success marker. Monitor age of latest successful manifest, not just scheduled trigger.
7. Monitor destination capacity and retention. Alert when full, copy fails or source range cannot cover collection outage. Do not auto-clear event logs after export.

## 7. Archive cleanup and recovery policy

**Retention policy is not the same as rotation.**

```mermaid
flowchart TD
    A["Closed log or approved export"] --> B["Hash and inventory archive"]
    B --> C["Protected storage and verified copy"]
    C --> D{"Retention age met?"}
    D -->|No| K["Keep archive"]
    D -->|Yes| H{"Hold or investigation active?"}
    H -->|Yes| K
    H -->|No| P{"Deletion approved and recoverability checked?"}
    P -->|No| K
    P -->|Yes| E["Remove only approved archived file"]
    E --> R["Record outcome"]
```

Define online retention, archive retention, legal/incident hold, backup copy, deletion authorization and who can approve. Before purging: ensure completed files (not live logs), verified archive copy, hash manifest, hold clearance, exact age boundary and reviewed list. A marker naming convention is not proof of eligibility. Use separate deletion identity and an allowlisted archive root. The following is an inventory only, not deletion:

```powershell
$root = 'D:\LabArchives' # approved private archive root, not winevt\Logs
$cut = [datetime]::UtcNow.AddDays(-30)
Get-ChildItem -LiteralPath $root -File -Filter '*.evtx' |
    Where-Object LastWriteTimeUtc -lt $cut |
    Select FullName,Length,LastWriteTimeUtc
```

Use actual manifest export time for the approved age rule; copying can change filesystem dates. Do not automate removal of candidates without validating holds and off-host verified backup. Archive and associated manifests/resources need coordinated retention. To restore for analysis, copy the approved archive into an isolated analysis directory, verify SHA256, open saved log and query original XML. Do not import into the live source or overwrite its EVTX.

## 8. Troubleshooting and evidence checklist

| Symptom | First check | Verification |
|---|---|---|
| Old events disappear | circular mode, oldest record, collection outage | reconcile source record IDs and collector markers |
| New events missing | Retain full, provider disabled, audit SACL, access | known benign marker, status and free space |
| Archives not appearing | channel mode, full rollover not yet occurred, permissions/storage | actual log path and age, no deliberate fill |
| Archive disk growing | backup interval, duplicates and total size | inventory and approved retention |
| Collector duplicates | overlapping snapshots, rename/read offset, two routes | exact host/channel/record ID with reset boundaries and source time |
| Text fields malformed | rotation/header/encoding, multiline parsing | marker before and after generation switch |
| Task says success but archive missing | actual identity, path, last result, stale manifest | fresh validated manifest with expected channels |
| Restored file missing Message | provider metadata unavailable | inspect XML and retained localization files |

References: [wevtutil](https://learn.microsoft.com/windows-server/administration/windows-commands/wevtutil), [EventLogConfiguration](https://learn.microsoft.com/dotnet/api/system.diagnostics.eventing.reader.eventlogconfiguration), [IIS logFile](https://learn.microsoft.com/iis/configuration/system.applicationhost/sites/site/logfile/), [DHCP audit log cmdlets](https://learn.microsoft.com/powershell/module/dhcpserver/get-dhcpserverauditlog), [firewall logging](https://learn.microsoft.com/windows/security/operating-system-security/network-security/windows-firewall/configure-logging).
