# Event logs and audit policy

**[Windows logging lab](README.md)** · [Settings by ID](19-logging-matrix.md) · [AD DS object changes](03-directory-objects.md) · [AD FS controls](05-adfs-auditing.md) · [Validate delivery](08-delivery.md)

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Collect local evidence of process creation, object access and logon sessions before configuring a collector.

## Prerequisites

- An elevated test console and permission to manage local or domain audit policy.
- [Windows lab overview](../../overview/docs/00-index.md) and [PowerShell and automation](../../powershell/docs/03-powershell.md).

## Steps

Begin at the machine making the decision. If CL01 opens a share on FS01 using a domain account, FS01 can record a network logon and file access. A DC may issue a ticket. CL01 can record the process that initiated the request. Asking only the DC for the file read is a common source of false conclusions.

### 1. An event's path

A provider is the component that describes and emits records. ETW [Event Tracing for Windows] lets providers send structured events to recording sessions. Windows Event Log exposes channels that can be read now or later. An EVTX file stores event records. An ETL file is a trace captured for specific providers and sessions. Some services instead write text, for example IIS W3C logs. A single Windows Event Log receiver does not automatically read those files.

| Location | Purpose and common trap |
|---|---|
| Windows Logs → Security | Security audits from multiple providers. Check the provider before interpreting an ID. Requires suitable reader rights. |
| System | Service manager, drivers, restarts, network and hardware. An error can be a consequence of a different failure. |
| Application | Applications and supporting frameworks. An application may maintain separate files as well. |
| Setup | Installation and servicing activity. Check component logs for detailed failures. |
| Forwarded Events | Copies delivered to a collector. Keep the original computer and channel. |
| Applications and Services Logs | Role-specific Admin and Operational records. Some channels appear only with an installed role. |
| View → Show Analytic and Debug Logs | Optional high-rate traces. Enable briefly, record start and stop, then restore the original setting. Some must be stopped before viewing. |

Administrative channels emphasize actionable problems. Operational channels describe normal workflow as well as faults. A Security audit failure may have an informational level. Use keywords, status and event meaning together. “Success” on an audit ID can mean the audited operation was performed, while the overall business transaction still failed.

### 2. Inspect before changing anything

```powershell
Get-WinEvent -ListLog Security |
    Format-List LogName, LogFilePath, IsEnabled, LogMode, RecordCount, FileSize, MaximumSizeInBytes
Get-WinEvent -ListLog '*PowerShell*' -Force |
    Select-Object LogName, IsEnabled, RecordCount
Get-WinEvent -ListProvider 'Microsoft-Windows-Security-Auditing' |
    Select-Object -ExpandProperty Events |
    Where-Object Id -eq 4624 | Select-Object Id, Version, Template
wevtutil.exe gl Security
auditpol.exe /get /category:*
```

Use an elevated prompt. Record exact channel names including spaces. Provider templates identify supported event versions even if no event of that type exists yet. To enable an **existing** disabled Operational log, use Event Viewer → channel → Enable Log, or the example below on the test host. Record its initial state. If an existing policy owns it, change that policy through its owner.

```powershell
$name='Microsoft-Windows-TaskScheduler/Operational'
$before = Get-WinEvent -ListLog $name
$wasEnabled = $before.IsEnabled
if (-not $wasEnabled) { wevtutil.exe sl $name /e:true }
Get-WinEvent -ListLog $name | Select-Object LogName, IsEnabled
```

After the exercise, restore a previously disabled test channel through Properties if appropriate. Do not disable a production control or clear evidence. Enabling a channel now cannot reconstruct events that were never emitted.

### 3. Put the policy on the correct machine

For a standalone VM open `secpol.msc`. In a domain open `gpmc.msc` and create a separate test GPO [Group Policy Object, a named collection of settings]. Link it to the OU [organizational unit, a directory container used for administration] containing the **computer**. Domain controllers normally live in the Domain Controllers OU. Start with a lab or a limited test scope. Preserve existing settings and capture a report. Never move a DC into a workstation OU to inherit its policy.

1. In the GPO editor follow Computer Configuration → Policies → Windows Settings → Security Settings → Advanced Audit Policy Configuration → Audit Policies. In local policy the last node may be named System Audit Policies.
2. Under Local Policies → Security Options review **Audit: Force audit policy subcategory settings (Windows Vista or later) to override audit policy category settings**. Use Enabled for this advanced-policy lab. Avoid mixing legacy category policy and advanced settings.
3. Select Detailed Tracking → Audit Process Creation. Choose Configure the following audit events → Success. A 4688 record describes an actual creation. Failure auditing will not manufacture a process that never started.
4. Separately enable Computer Configuration → Policies → Administrative Templates → System → Audit Process Creation → **Include command line in process creation events**. Without this setting the process can appear with an empty command line. Arguments can include secrets, so restrict readers first.
5. On the test machine create a restricted evidence directory and run the following. `gpresult` shows which GPOs applied. `auditpol` shows the effective audit policy [the settings actually in force]. Neither proves the command-line field was populated.

```powershell
$evidence = Join-Path $HOME 'LabEvidence'
New-Item -ItemType Directory -Path $evidence -Force | Out-Null
gpupdate.exe /target:computer /force
gpresult.exe /scope computer /h "$evidence\computer.html" /f
auditpol.exe /get /subcategory:"Process Creation"
$start = Get-Date
cmd.exe /d /c "echo LAB-PC-042"
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4688;StartTime=$start} |
    Where-Object { $_.ToXml() -match 'LAB-PC-042' } |
    Select-Object TimeCreated, RecordId, Message
```

If nothing matches, inspect all 4688 events after `$start` for `cmd.exe` without the marker. A missing argument and a missing event have different fixes. Check `NewProcessName`, `NewProcessId`, creator process ID, subject and elevation. Match hexadecimal PIDs using `[Convert]::ToInt32('1a4',16)` for 0x1a4. Constrain by machine and process lifetime.

For a temporary standalone exercise, first save the current subcategory output. `auditpol.exe /set /subcategory:"Process Creation" /success:enable` changes local policy. A domain refresh can replace it. Restore the exact starting state through the same management method after testing. Subcategory names are localized. Discover them using `auditpol.exe /list /subcategory:* /v`.

### 4. Object access has a second gate

A DACL [list of permission rules] decides whether access is allowed. A SACL [list of audit rules] selects the identities, operations and outcomes to record. Changing the auditing page does not grant access. An audit of successful writes will remain quiet during reads or denied writes. Some global object audit settings can add coverage. Check them before concluding there is no rule.

#### Reproducible file exercise on a member

1. Create `C:\LabAudit` with a disposable `note.txt`. Give the test user Modify on this folder only. Enable Object Access → Audit File System → Success and Failure on the file server.
2. In folder Properties → Security → Advanced → Auditing → Add, select that user. Choose Success, This folder, subfolders and files, and advanced rights for Create files/write data and Append data. Check the file actually received the inherited entry. To test denials separately add a Failure entry for a right the test user lacks on a second read-only file.
3. As the ordinary user append a line using `Add-Content -LiteralPath C:\LabAudit\note.txt -Value 'LAB-FILE-042'`. Read it once. Compare the records for the write and the read.
4. As the investigator find Security 4656 [handle requested] and 4663 [an audited right used]. Match object path, subject SID, logon ID, process and handle within the same machine and short time. A denied request can appear in 4656 failure. 4663 is a success event. For deletion, 4660 may need a related handle event to recover the path.
5. Remove just the test audit entry and test folder after preserving results. Avoid a recursive “Everyone, every operation” audit on a busy volume.

#### Directory example on a DC

Enable DS Access → **Audit Directory Service Changes**, Success. In `dsa.msc` select View → Advanced Features. Open the lab user's Properties → Security → Advanced → Auditing. Add the actual test administrator as principal. Apply to This object only and select successful **Write description** where exposed. Use an OU and descendant user objects for a wider lab. Check the effective entry on the user. Take a copy of the old description and set a unique new value on the selected DC. See [AD lab](../../active-directory/docs/09-active-directory.md).

Search the writing DC for 5136. Compare ObjectDN, ObjectGUID, AttributeLDAPDisplayName, OperationType, AttributeValue, SubjectLogonId and OpCorrelationID [a value used to group related operations]. Replacing a value can produce a removal and an addition. Creating a previously absent value can produce only an addition. Count logical changes after grouping these records. **4662** uses a different subcategory, Directory Service Access, and a matching operation or extended right in a SACL. Its Properties GUIDs require schema or control-access-right lookup. A single GUID match is rarely sufficient to justify an alert.

### 5. Read a raw 4624 as evidence

See [illustrated XML and timeline](15-event-xml.md) for a complete field-by-field exercise.

In Event Viewer select Security → Filter Current Log → 4624 → Details → XML View. Alternatively run the following.

```powershell
$one = Get-WinEvent -FilterHashtable @{LogName='Security';Id=4624} -MaxEvents 1
[xml]$xml = $one.ToXml()
$xml.Event.System.OuterXml
$xml.Event.EventData.Data | ForEach-Object {
    [pscustomobject]@{Field=$_.GetAttribute('Name'); Value=$_.InnerText}
}
```

| Field group | Interpretation |
|---|---|
| Provider, EventID, Version | Together identify the event definition. Parse by name, including older versions. |
| TimeCreated/SystemTime | Source timestamp in UTC. Event Viewer may display local time. Preserve offsets when exporting. |
| Channel, Computer, EventRecordID | Locate a record within one source log history. IDs can repeat on another host or after clearing. Confirm how forwarding rewrites metadata. |
| Execution/ProcessID and ThreadID | Provider-side execution context. It can differ from the payload's caller or new process. |
| Security/UserID | Header security context if supplied. The target person can be in the payload instead. |
| SubjectUserSid, SubjectLogonId | Principal that initiated or reported the logon. A system service is common. |
| TargetUserSid, TargetUserName, TargetDomainName | Identity for the new session. Compare SID even when names look alike. |
| TargetLogonId | Local session key. Pair with machine and boot period. Match 4672 SubjectLogonId or 4634 TargetLogonId when available. |
| LogonType | Session mechanism. Type 3 can represent many network services. |
| AuthenticationPackageName, LmPackageName, LogonProcessName | Authentication package, NTLM detail when present, and trusted logon process. Do not infer NTLM version from key length alone. |
| IpAddress, IpPort, WorkstationName | Origin visible to this component. Local activity, proxies or protocol differences can leave blanks, loopback or a gateway address. |
| LogonGuid, linked logon IDs | Useful when populated. Never join all-zero GUIDs across machines. |
| ElevatedToken, VirtualAccount, ImpersonationLevel | Version-dependent context about the token and whether a service can act for the identity. |

### 6. Preserve a window and size the channel

```powershell
$out = Join-Path $HOME ('security-' + (Get-Date -Format yyyyMMdd-HHmmss) + '.evtx')
wevtutil.exe epl Security $out '/q:*[System[TimeCreated[timediff(@SystemTime) <= 900000]]]'
if ($LASTEXITCODE -ne 0) { throw 'Event export failed' }
Get-FileHash -LiteralPath $out -Algorithm SHA256
Get-WinEvent -Path $out -MaxEvents 3 | Select-Object TimeCreated, Id, RecordId
```

The filter covers 900,000 milliseconds, or 15 minutes. Record source, time zone, collection time, operator and hash in a separate protected record. CSV is useful for analysis but loses structure. Preserve raw EVTX and XML. Protect personal data. An export can be empty during inactivity. Confirm the expected record exists before changing a lab.

Use Event Viewer → channel → Properties for size, overwrite and archive behavior. At 20 events/s and 1,200 bytes/event, one day is about 2.07 GB decimal before overhead. A 512 MiB buffer at that rate covers about 6.2 hours. Measure actual channel growth and peak bursts. Overwrite mode loses old evidence. Retention without sufficient archive capacity can stop new records. Monitor disk, oldest available event and collection backlog. Security 1102 and System 104 can indicate clearing. Check maintenance, provider and operator before inferring intent.

## Verify

Find LAB-PC-042 in the raw 4688 command line, then reopen an exported EVTX file.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| 4688 lacks arguments | Command line policy missing | Check Administrative Templates and start a fresh process. |
| No 4663 for the test write | Mismatched audit entry | Compare the actual writer, inherited SACL and write rights. |

## References

- Continue with [Users, groups and permissions](../../accounts/docs/05-accounts-and-permissions.md).
- [System Audit Policy recommendations](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/Audit-Policy-Recommendations) · Microsoft
- [5136(S) A directory service object was modified. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5136) · Microsoft
- [Audit Directory Service Access - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-directory-service-access) · Microsoft
- [Command line process auditing](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/component-updates/command-line-process-auditing) · Microsoft
- [Audit File System - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-file-system) · Microsoft
- [SystemPropertiesType Complex Type - Win32 apps](https://learn.microsoft.com/en-us/windows/win32/wes/eventschema-systempropertiestype-complextype) · Microsoft
- [wevtutil](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil) · Microsoft
- [4662(S, F) An operation was performed on an object. - Windows 10](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/event-4662) · Microsoft archive
- [4688(S) A new process has been created. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4688) · Microsoft
- [4663(S) An attempt was made to access an object. - Windows 10](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/event-4663) · Microsoft archive
- [5145(S, F) A network share object was checked to see whether client can be granted desired access. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5145) · Microsoft
- [Advanced security audit policy settings - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/advanced-security-audit-policy-settings) · Microsoft
- [4624(S) An account was successfully logged on. - Windows 10](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/event-4624) · Microsoft archive
