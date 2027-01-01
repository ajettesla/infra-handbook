# Sysmon from driver to event: configuration, filters, fields and safe labs

**Chapter 18 · Further study 18.05**

[Main book](collection-complete.md) · [← WEF operations](wef-subscription-operations.md) · [Next → Agent pipeline](agent-pipeline.md)

> Windows Server 2022/2025 / Windows 11 disposable endpoint. Live validation pending. Read [02 internals](../../internals/docs/internals-complete.md), [17 logging](../../logging/docs/logging.md), and the [existing full Sysmon ID reference](collection-complete.md#event-reference).

## 1. What Sysmon is and is not

Sysmon is a detailed system monitoring provider with a kernel driver and user-mode service; the driver can collect early boot activity and the service publishes events to Windows Event Log. The service/driver cooperate using supported interfaces, not by reading the Security EVTX. Driver can observe supported kernel activity (process, image, file operations); device/network/DNS evidence depends on event type and configuration. Command-line and enrichment data are event specific. It is not a packet capture, an antivirus engine, a general file-content monitor or a replacement for Windows audit policy.

```mermaid
flowchart TD
    P["Process / driver / file / Registry / DNS activity"] --> K["Sysmon sensor driver and service"]
    X["Active XML rules: event type, include/exclude, metadata"] --> K
    K --> F{Matches configured event conditions?}
    F -->|Yes| E["Microsoft-Windows-Sysmon provider"]
    F -->|No| N["Not emitted for that event type"]
    E --> L["Microsoft-Windows-Sysmon/Operational"]
    L --> W["WEF or local Event Log agent"]
    P --> S["Windows security subsystem and audit policy"]
    S --> A["Security channel independently"]
```

The standalone Sysinternals distribution and optional built-in feature on supported updated Windows builds must not be installed side-by-side. Confirm OS feature availability, architecture and owner before installing. Do not assume one specific service name if customized. The reference IDs include legacy/conditional event types; inspect actual local provider definitions rather than claiming every build produces all.

```powershell
Get-ComputerInfo | Select WindowsProductName,WindowsVersion,OsBuildNumber
Get-Service '*Sysmon*' -ErrorAction Continue
Get-CimInstance Win32_SystemDriver | Where-Object Name -match 'Sysmon' |
    Select Name,State,StartMode,PathName
Get-WindowsOptionalFeature -Online | Where-Object FeatureName -match 'Sysmon'
Get-WinEvent -ListLog '*Sysmon*' -Force -ErrorAction Continue
# When installed:
$p = Get-WinEvent -ListProvider 'Microsoft-Windows-Sysmon'
$p.Events | Sort Id,Version | Select Id,Version,Description
```

## 2. Installation and command family

For a fresh Server 2022 lab use Microsoft-signed standalone Sysinternals package, choose matching architecture. Confirm published signer and valid signature, record file version/hash and read license. Not for an enterprise-managed sensor.

```powershell
Get-AuthenticodeSignature .\Sysmon64.exe | Select Status,SignerCertificate
(Get-Item .\Sysmon64.exe).VersionInfo | Select FileVersion,ProductVersion
Get-FileHash .\Sysmon64.exe -Algorithm SHA256
.\Sysmon64.exe -?
.\Sysmon64.exe -s
# Only after inspecting schema and owner:
# .\Sysmon64.exe -i C:\LabScripts\sysmon-scoped-lab.xml
# .\Sysmon64.exe -c
```

| Option (standalone; check -?) | Meaning |
|---|---|
| -i [XML] | Install driver/service and configure |
| -c | Display active configuration summary, not necessarily restorable source XML |
| -c XML | Replace active filter configuration; not incremental merge |
| -s | Print supported schema |
| -m | Install event manifest where supported |
| -u | Uninstall standalone service/driver (lab only) |
| -accepteula | Accept license only if authorized after reading |
| -? | Help and supported options |

Built-in feature uses supported feature enablement and configuration commands for the specific Windows build (see Microsoft built-in instructions). Do not mix editions. Backup original deployment XML before config update and have owner restore it. Watch 4 service state, 16 configuration changes and 255 errors independently of event filters. If an update fails, inspect actual active configuration; do not assume previous state remains. Do not uninstall existing managed monitoring. Only remove your isolated fresh standalone installation at lab end, per supported uninstall; preserve logs and file evidence.

## 3. XML rule logic

```xml
<Sysmon schemaversion="4.90">
  <HashAlgorithms>SHA256</HashAlgorithms>
  <EventFiltering>
    <RuleGroup groupRelation="and">
      <ProcessCreate onmatch="include">
        <Image condition="end with">\cmd.exe</Image>
        <CommandLine condition="contains">HB-SYSMON-</CommandLine>
      </ProcessCreate>
    </RuleGroup>
  </EventFiltering>
</Sysmon>
```

Check local schema with -s. Schema version does not equal binary version. Tag ProcessCreate corresponds to event 1; field names case-sensitive according to schema, match semantics depend on supported condition. XML escaping required for ampersand and less-than. Include selects matches, exclude takes precedence within event type; empty include can select none, empty exclude can exclude nothing (log all for that event, depending on support); absent rule type can retain defaults. Never assume absent rule means disabled. Same-field conditions normally OR, different-field normally AND; explicit RuleGroup/groupRelation and nested rules permit more control depending on schema. Test results on installed version; avoid unsupported field names. RuleName in record may aid debugging if rule named.

| Condition | Meaning | Example |
|---|---|---|
| is / is not | Exact value / negation | DestinationPort is 5985 |
| contains / excludes | Substring / absent | CommandLine contains marker |
| begin with / end with | Prefix/suffix | TargetFilename begin with C:\HB-SysmonLab\ |
| image | Image/path-aware matching | supported executable name/path |
| contains any / contains all | Multiple condition values as supported by schema | reviewed value set |
| less than / more than | Lexical comparison, not arbitrary mathematical comparisons | avoid numeric assumptions |

Do not use regex in Sysmon XML unless the documented schema supports the particular operator; do regex downstream with preserved raw. Exclusions can hide real evidence, especially broad signed-software, parent or path exclusions. Baseline, document purpose, measure rate and test both included and excluded behavior before deployment.

## 4. Hands-on: scoped configuration

[sysmon-scoped-lab.xml](../config/sysmon-scoped-lab.xml) scopes process creation to cmd.exe with HB-SYSMON marker, file create under C:\HB-SysmonLab, Registry activity under test branch, DNS query of WEC01 and connection destination port 5985. Other event families may retain defaults; no blocking or file archiving configured. Applies only to clean disposable lab. Inspect the source XML and local schema before using. Existing [sysmon-lab.xml](../config/sysmon-lab.xml) remains simpler process example.

```powershell
# Lab source XML copied to existing restricted folder, then installed as above.
$start = Get-Date
$marker = 'HB-SYSMON-'+[guid]::NewGuid().ToString('N')
cmd.exe /d /c "echo $marker"
cmd.exe /d /c 'echo negative-control'
# Confirm folder/key are unused before creating; never reuse an existing object.
if (Test-Path C:\HB-SysmonLab) { throw 'Choose fresh VM or unique approved path and adjust XML' }
if (Test-Path HKCU:\Software\HB-SysmonLab) { throw 'Existing key' }
New-Item -ItemType Directory -Path C:\HB-SysmonLab -ErrorAction Stop | Out-Null
Set-Content -LiteralPath C:\HB-SysmonLab\marker.txt -Value $marker
New-Item -Path HKCU:\Software\HB-SysmonLab -ErrorAction Stop | Out-Null
New-ItemProperty -Path HKCU:\Software\HB-SysmonLab -Name Marker -Value $marker -PropertyType String | Out-Null
Resolve-DnsName wec01.lab.example
Test-NetConnection wec01.lab.example -Port 5985
```

Query event 1, 3, 11, 12/13, 22 on actual host. DNS may return from cache; network event requires actual connection and sensor conditions; no guarantee every action qualifies. Reg path may display as HKU/SID or normalized form. Do not use malicious actions to generate sensor events.

```powershell
Get-WinEvent -FilterHashtable @{
    LogName='Microsoft-Windows-Sysmon/Operational';ProviderName='Microsoft-Windows-Sysmon'
    Id=1,3,11,12,13,22;StartTime=$start
} -MaxEvents 100 | ForEach-Object {
    [xml]$x = $_.ToXml()
    [pscustomobject]@{ Id=$_.Id;RecordId=$_.RecordId;Host=$_.MachineName
        Fields=($x.Event.EventData.Data | Select Name,InnerText) }
}
```

Match exact marker and known paths, not newest event. Process positive contains GUID marker; negative-control cmd does not qualify under rule. Compare source 4688 where audited; fields differ. Cleanup only lab-created file, folder and key after evidence, use Remove-Item -LiteralPath exact owned objects; avoid recursive deletion of pre-existing paths. Restore owner baseline or remove only standalone lab install. Never clear logs.

## 5. How to interpret every event family

The main book lists exact IDs 1–29 and 255. Here is the generation/field map; observe risky, rare or role-specific events rather than forcing them.

| ID | Trigger / XML tag | Fields to inspect (build dependent) | Evidence test |
|---|---|---|---|
| 1 | ProcessCreate | ProcessGuid, ParentProcessGuid, Image, CommandLine, Hashes, User, LogonGuid | Marker |
| 2 | FileCreateTime | TargetFilename, CreationUtcTime, PreviousCreationUtcTime | Approved file timestamp operation only |
| 3 | NetworkConnect | Image, ProcessGuid, Protocol, Initiated, SourceIp/Port, DestinationIp/Port | Approved local connection; not a packet trace |
| 4 | Service state (not filterable) | State, Version, SchemaVersion | Observe installation/normal maintenance |
| 5 | ProcessTerminate | ProcessGuid, ProcessId, Image | Normal child exit; enable appropriate rule |
| 6 | DriverLoad | ImageLoaded, Hashes, Signed, SignatureStatus | Observe authorized normal driver loading |
| 7 | ImageLoad | Image, ImageLoaded, ProcessGuid, signature/hash | Observe normal application module; high rate |
| 8 | CreateRemoteThread | SourceProcessGuid, TargetProcessGuid, StartAddress | Observe approved debugger/endpoint agent only |
| 9 | RawAccessRead | Image, Device, ProcessGuid | Observe normal backup/storage tooling only |
| 10 | ProcessAccess | SourceImage, TargetImage, GrantedAccess, CallTrace | Observe approved diagnostic tools; no protected credential reads |
| 11 | FileCreate | TargetFilename, Image, ProcessGuid | Create test file |
| 12 | RegistryEvent create/delete | EventType, TargetObject, Image | Create/remove own key |
| 13 | RegistryEvent value set | TargetObject, Details | Marker value; Details may not contain full old/new values |
| 14 | RegistryEvent rename | TargetObject, NewName | Rename own test value/key using GUI/approved lab |
| 15 | FileCreateStreamHash | TargetFilename, Hash, Contents where supplied | Observe normal download to isolated lab; no private content |
| 16 | Configuration change | Configuration, ConfigurationFileHash where available | Approved lab config change |
| 17 | PipeEvent create | PipeName, Image, ProcessGuid | Observe authorized IPC application |
| 18 | PipeEvent connect | PipeName, Image, ProcessGuid | Observe client connects to approved local IPC |
| 19 | WmiEvent filter | Namespace, Name, Query | Existing authorized management history; no persistence creation |
| 20 | WmiEvent consumer | Name, Type, Destination | Existing authorized history |
| 21 | WmiEvent binding | Consumer, Filter | Existing authorized history |
| 22 | DNSQuery | QueryName, QueryStatus, QueryResults, ProcessGuid | Approved DNS lookup; not proof of network session |
| 23 | FileDelete archive | TargetFilename, Hashes, Archived | Observe only configured approved archive; do not enable broad archiving |
| 24 | ClipboardChange | Image, Session, hashes/archival details | Privacy-sensitive, observe only approved policy |
| 25 | ProcessTampering | Image, ProcessGuid, Type | Observe actual detection only |
| 26 | FileDeleteDetected | TargetFilename, Image, Hashes where present | Delete own synthetic file with reviewed rule |
| 27 | FileBlockExecutable | TargetFilename, Image, Hashes | Existing blocking decision only; no live prevention experiment |
| 28 | FileBlockShredding | TargetFilename, Image | Existing blocking decision only |
| 29 | FileExecutableDetected / FileExecutable | TargetFilename, Image, hashes | Observe known signed executable creation if supported |
| 255 | Error | actual provider message and time | Monitor naturally occurring errors; don't force sensor failure |

Hashing/signature resolution has cost; hash is identity evidence not a verdict. PID is reused, ProcessGuid is a stronger Sysmon join within source context; don't join Guid to Security LogonId. Parent PID/image can be misleading; look at creation time, ProcessGuid lineage, user and integrity/actual logs. Sysmon doesn't produce every Security audit nor every API call, and config drop occurs before collection. Choose security event families using threat/detection coverage, not indiscriminate collection.

References: [Sysinternals Sysmon and event documentation](https://learn.microsoft.com/en-us/sysinternals/downloads/sysmon) · [Built-in Sysmon](https://learn.microsoft.com/en-us/windows/security/operating-system-security/sysmon/overview) · [Configuration rules](https://learn.microsoft.com/en-us/windows/security/operating-system-security/sysmon/sysmon-configuration-files).
