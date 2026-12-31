# Windows event fields, identity and correlation

**Chapter 17 · Further study 17.07**

[Main book](logging.md) · [← Object access auditing](object-access-auditing.md) · [Next → Audit generation labs](audit-generation-labs.md)

> Read [11 Windows authentication evidence](../../authentication/docs/authentication-evidence.md) first. Examples describe expected records; live validation pending.

## 1. Read the record, not just the event ID

An event ID belongs to a provider; the version identifies a revision of its schema. Event ID 100 in one provider can be unrelated to event ID 100 in another. The rendered message is localized, sometimes absent on a collector, and less stable for automation than named XML fields.

```mermaid
flowchart TD
    A[Event XML] --> B[System header]
    A --> C[EventData or UserData]
    B --> D[Provider / ID / Version / Channel]
    B --> E[Computer / UTC / RecordID / Execution]
    C --> F[Actor / target / access mask / status]
    D --> G[Choose matching event schema]
    E --> H[Scope joins to source and boot]
    F --> H
    G --> H
```

| Header or payload | Meaning | Common mistake |
|---|---|---|
| System/Provider | Publisher name and sometimes GUID | Matching ID without provider |
| System/Version | Schema version | Assuming all versions have identical fields |
| System/TimeCreated/@SystemTime | UTC event timestamp | Confusing receipt time with event time |
| System/Execution/@ProcessID | Process associated with emission | Assuming it is the process created in 4688 |
| System/EventRecordID | Record position within channel context | Treating it as global sequence or universal ID |
| System/Security/@UserID | Header user context where present | Treating it as the actor in all events |
| EventData/Data[@Name='SubjectUserSid'] | Actor in many Security schemas | Confusing actor and modified account |
| EventData/Data[@Name='TargetUserSid'] | Target account in many Security schemas | Treating it as the actor |
| EventData/Data[@Name='MemberSid'] | Group member being added/removed | Treating the group SID as the member |

```powershell
$start = (Get-Date).AddHours(-1)
$events = Get-WinEvent -FilterHashtable @{
    LogName='Security'; ProviderName='Microsoft-Windows-Security-Auditing'
    Id=4624,4625,4688; StartTime=$start
} -MaxEvents 50 -ErrorAction Stop
foreach ($e in $events) {
    [xml]$x = $e.ToXml()
    $fields = [ordered]@{}
    foreach ($d in $x.Event.EventData.Data) {
        if ($d.Name) { $fields[[string]$d.Name] = [string]$d.'#text' }
    }
    [pscustomobject]@{
        Host=$e.MachineName; Channel=$e.LogName; EventId=$e.Id
        Version=$e.Version; RecordId=$e.RecordId; UTC=$e.TimeCreated.ToUniversalTime()
        Fields=$fields
    }
}
```

This named-field example is for providers using EventData/Data. UserData and repeated fields need schema-specific handling; avoid flattening unrelated events into one map. Do not paste raw security records in public reports. Command lines, account names, IPs and paths can contain secrets.

Hex values such as 0x3e7 are numeric identifiers; preserve the original value as well as its converted representation. Convert an inspected value explicitly:

```powershell
$raw = '0x3e7'
if ($raw -match '^0x[0-9a-fA-F]+$') {
    [Convert]::ToUInt64($raw.Substring(2),16)
}
[System.Diagnostics.Eventing.Reader.StandardEventKeywords]::AuditSuccess
[System.Diagnostics.Eventing.Reader.StandardEventKeywords]::AuditFailure
```

An audit keyword categorizes outcome; it is not the same as event Level (Information, Warning, Error) or the Logon Type. Inspect KeywordsDisplayNames where message resources exist. Avoid using rendered descriptions as authoritative field definitions.

## 2. Trace one sign-in

```mermaid
sequenceDiagram
    participant C as Client
    participant D as Credential authority / DC
    participant S as Destination server
    C->>D: Credential validation or ticket request
    Note over D: 4776 or 4768/4769 (as applicable)
    C->>S: Authentication to requested service
    Note over S: 4624 or 4625
    Note over S: 4672 if special privileges assigned
    C->>S: Access resource
    Note over S: 5145 / 4663 if audit conditions met
    Note over S: 4634 when session ends
```

| Logon type | Meaning |
|---|---|
| 2 | Interactive local sign-in |
| 3 | Network logon, e.g. SMB |
| 4 | Batch logon, e.g. scheduled task under suitable credentials |
| 5 | Service logon |
| 7 | Unlock |
| 8 | NetworkCleartext: authentication package receives cleartext credentials; does not prove plaintext on wire |
| 9 | NewCredentials: local identity inherited with different outbound credentials |
| 10 | RemoteInteractive, e.g. RDP |
| 11 | CachedInteractive |
| 12/13 | CachedRemoteInteractive/CachedUnlock where applicable |

4624 means successful logon on the system accepting it; 4625 means failure on the system logging the attempt. 4648 records use of explicit credentials, not proof that a remote logon succeeded. 4776 is NTLM credential validation on the authority (DC for domain accounts or local computer for local accounts); 4768 is Kerberos TGT request, 4769 service ticket request, 4771 preauthentication failure on DC. A ticket request is not proof the service accepted the ticket. Newer Windows updates can add Kerberos fields; preserve the schema version and inspect actual XML.

| Example NTSTATUS | Typical meaning |
|---|---|
| 0xc000006d | Generic authentication failure |
| 0xc0000064 | Account does not exist |
| 0xc000006a | Incorrect password |
| 0xc0000234 | Account locked |
| 0xc0000072 | Account disabled |
| 0xc000015b | Requested logon type not granted |

For 4625 inspect both Status and SubStatus. Do not infer wrong password from all 4625 records; Kerberos error codes in DC events have their own code set. A missing or zero address is not necessarily evidence of local-only activity.

A Logon ID identifies a session locally (scope by computer and boot); compare the actual SubjectLogonId or TargetLogonId appropriate to its role. A LogonGuid can be absent or all zeros. It is useful only if populated consistently. 4672 indicates special privileges assigned at logon, not privilege exercised; 4673 and 4703 document different privilege/token activity. 4647 signifies user-initiated logoff; 4634 records session termination. Not every shutdown or disconnect produces a neat pair. Never join 0x3e7 across systems as a unique account.

## 3. Follow process creation and account changes

| Event | Actor and affected object | Where to look |
|---|---|---|
| 4688 | Creator subject, NewProcessId and NewProcessName; Target Subject where applicable (version 2) | Host starting process |
| 4689 | ProcessId, ProcessName and subject | Host ending process |
| 4720, 4722, 4725, 4726 | Subject = operator, Target = created/enabled/disabled/deleted account | Local SAM host or DC |
| 4728 / 4732 / 4756 | Actor Subject, MemberSid = affected member, TargetSid = group; global/local/universal group respectively | Authority hosting group |
| 4706 / 4707 / 4716 | Trust created/removed/modified | DC handling change |
| 4713 / 4739 | Kerberos/domain policy changed | DC handling change |
| 4698 | Subject and task name, TaskContent XML where included | Task owner host |
| 4697 / 7045 | Service installation, separate providers Security and System/Service Control Manager | Service host |

Process IDs are reused. Correlate local host, process creation time and PID, creator/parent identity and known boot interval; prefer stable process identifiers such as Sysmon ProcessGuid when that data exists. A 4688 header Execution ProcessID is not NewProcessId. Audit Process Creation and separate command-line policy are both relevant. Command-line data may expose secrets. 4698 task XML can expose arguments and run context; handle as sensitive.

Example: choose one approved test user SID, then query group membership additions by MemberSid (not group SID). Use validated SID input; avoid inserting untrusted arbitrary text into XPath.

```powershell
$sid = 'S-1-5-21-111111111-222222222-333333333-1105' # synthetic; replace
if ($sid -notmatch '^S-1(-[0-9]+)+$') { throw 'Expected SID' }
$xpath = "*[System[Provider[@Name='Microsoft-Windows-Security-Auditing'] and (EventID=4728 or EventID=4732 or EventID=4756)]] and *[EventData[Data[@Name='MemberSid']='$sid']]"
Get-WinEvent -LogName Security -FilterXPath $xpath -MaxEvents 50
```

## 4. Build a timeline and state its limits

Start with source record XML, exact host, UTC and record ID. For suspected account re-enabling followed by domain policy change, compare actor SID and local subject logon ID on the same DC/boot where possible; compare target account SID separately. Time proximity alone does not prove that the re-enabled account performed the later action. Use identity and session evidence before assigning causation. Account deletion and recreation may reuse a name but have different SIDs. In a SIEM, record normalized actor, affected user, group, process and source separately; validate every mapped field against original XML. See [20 Detection engineering](../../detections/docs/detections-complete.md).

References: [4624](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/event-4624) · [4625](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/event-4625) · [4688](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/event-4688) · [4769](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4769) · [NTSTATUS](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-erref/596a1078-e883-4972-9bbc-49e60bebca55).
