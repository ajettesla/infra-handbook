# Read XML and follow a session

**Tutorial** · Intermediate · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Rebuild a logon and its later actions. A single local session number can appear on many computers.

> **Files:** [`02-windows/logging/scripts/Get-LogonTimeline.ps1`](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Get-LogonTimeline.ps1)

## Goal

Connect a destination logon with share activity using named fields and a short local timeline.

## Prerequisites

- A verified 4624 record on the test file server and read access to that Security log.
- [Windows lab overview](../../overview/docs/00-index.md) and [Audit settings by role](14-audit-settings.md).

## Read a real local event

In Event Viewer select Security → Filter Current Log → 4624 → Details → XML View. Alternatively run the following.

```powershell
$one = Get-WinEvent -FilterHashtable @{LogName='Security';Id=4624} -MaxEvents 1
[xml]$xml = $one.ToXml()
$xml.Event.System.OuterXml
$xml.Event.EventData.Data | ForEach-Object {
    [pscustomobject]@{Field=$_.GetAttribute('Name'); Value=$_.InnerText}
}
```

## Steps

These **invented, shortened** XML examples illustrate field interpretation. They omit version-specific data. They are not captures from your machines or fixtures suitable for parser certification. Keep one genuine raw record from each host before relying on a detection.

### 1. 4624 on the destination

```xml
<Event xmlns="http://schemas.microsoft.com/win/2004/08/events/event">
  <System>
    <Provider Name="Microsoft-Windows-Security-Auditing"/>
    <EventID>4624</EventID>
    <Version>2</Version>
    <TimeCreated SystemTime="2026-12-01T09:30:11.5200000Z"/>
    <EventRecordID>72001</EventRecordID>
    <Execution ProcessID="724" ThreadID="1512"/>
    <Channel>Security</Channel>
    <Computer>FS01.lab.example</Computer>
  </System>
  <EventData>
    <Data Name="SubjectUserSid">S-1-0-0</Data>
    <Data Name="SubjectLogonId">0x0</Data>
    <Data Name="TargetUserSid">S-1-5-21-111-222-333-1107</Data>
    <Data Name="TargetUserName">priya</Data>
    <Data Name="TargetDomainName">LAB</Data>
    <Data Name="TargetLogonId">0x8a42</Data>
    <Data Name="LogonType">3</Data>
    <Data Name="AuthenticationPackageName">Kerberos</Data>
    <Data Name="IpAddress">10.10.10.101</Data>
    <Data Name="IpPort">53142</Data>
  </EventData>
</Event>
```

FS01 is where this session exists. TargetUserSid is the user of the new logon. The null subject SID does not make the target anonymous. Type 3 tells us a network session was established. It cannot identify SMB alone. The payload explicitly names Kerberos. Port 53142 is the observed source port, not the service port. The header PID belongs to the generating context. A detector that treats it as the remote client's process ID will mix unrelated activity.

The XML timestamp ends in Z for UTC. At UTC+05:30 this example is 15:00:11.520. Do not add the offset again after a SIEM display has already converted the time. The event record number is useful on this host and channel, while another machine can also have a record 72001.

### 2. Follow the session to a 5145 check

```xml
<EventData>
  <Data Name="SubjectUserSid">S-1-5-21-111-222-333-1107</Data>
  <Data Name="SubjectUserName">priya</Data>
  <Data Name="SubjectLogonId">0x8a42</Data>
  <Data Name="IpAddress">10.10.10.101</Data>
  <Data Name="ShareName">\\*\Reports</Data>
  <Data Name="ShareLocalPath">\??\C:\LabShares\Reports</Data>
  <Data Name="RelativeTargetName">sample.txt</Data>
  <Data Name="AccessMask">0x1</Data>
</EventData>
```

Assume this fragment comes from FS01 Security 5145 moments later. Match 4624 **TargetLogonId** to 5145 **SubjectLogonId** on FS01 during the same boot. The identity moved from target of the logon to actor of the file operation. For a file, 0x1 includes ReadData. For a directory the same numeric bit can mean ListDirectory. Check the object type and outcome. The share check can establish requested access. For use of the corresponding file right look for an audited 4663 on `C:\LabShares\Reports\sample.txt`. No one of these fields proves file contents were copied outside the organization.

### 3. Follow a directory edit

```xml
<EventData>
  <Data Name="SubjectUserName">laboperator</Data>
  <Data Name="SubjectLogonId">0x4c210</Data>
  <Data Name="ObjectDN">CN=Priya Test,OU=People,OU=Lab,DC=lab,DC=example</Data>
  <Data Name="ObjectGUID">{11111111-1111-4111-8111-111111111111}</Data>
  <Data Name="ObjectClass">user</Data>
  <Data Name="AttributeLDAPDisplayName">description</Data>
  <Data Name="AttributeValue">LAB-DIR-042</Data>
  <Data Name="OpCorrelationID">{22222222-2222-4222-8222-222222222222}</Data>
</EventData>
```

For 5136 on DC01, the operator is laboperator. Priya is the affected directory object. A detection grouping by SubjectUserName answers who made changes. Grouping by ObjectGUID answers which object was changed. Grouping by AttributeValue may combine unrelated objects. Inspect OperationType and find any companion removal before stating the previous value. The DC session identifier has no relationship to Priya's FS01 identifier in the earlier example.

### 4. Field selection for investigations

| Event | Actor | Affected entity or result | Limit on joining |
|---|---|---|---|
| 4625 | Caller details if supplied | Attempted TargetUserName, status, substatus | A failed attempt does not create a normal successful target logon session. |
| 4688 | Subject and creator process | NewProcessName, NewProcessId, CommandLine | Creator PID can be reused. Consider target subject if credentials changed. |
| 4728 / 4732 | SubjectUserSid | MemberSid added to group TargetSid | TargetUserName may identify the **group**, not the member. |
| 4740 | Subject and caller computer where present | Locked account | A forwarding server can be the caller. |
| 4769 | Requesting user and network client | ServiceName and service SID, ticket status | Different host from FS01. Service ticket time may precede file activity by a long period. |
| 4776 | Source workstation when populated | Account and validation status | No guaranteed destination service or client IP. |
| 4886 / 4887 | Requester and CA processing context | Request ID, template and resulting certificate where available | Namespace request ID by CA. Issuance may be delayed by approvals. |
| AD FS 1203 | Identity and client context in provider payload | Failed fresh validation | Preserve original XML. Proxy and endpoint affect available fields. |

### 5. Build a short local timeline

Run after a test share access on FS01 as an authorized Security log reader. Use an actual successful 4624 record number in place of 72001. This exercise intentionally uses the live Security channel, not forwarded events.

Run `02-windows/logging/scripts/Get-LogonTimeline.ps1` from the repository root with a verified Security record number. It reads named XML fields, rejects unusable session identifiers and returns objects for further filtering.

```powershell
.\02-windows\logging\scripts\Get-LogonTimeline.ps1 -Record 72001 | Format-Table -AutoSize
```

This deliberately short window excludes later activity. If the result is empty, check the session, audit prerequisites and the interval. Existing sessions may have started before the exercise. Preserve the original event list before expanding the search. A row count is a count of records, not necessarily a count of sessions or files.

### 6. Review before converting a hunt into a rule

Write down the exact input provider, inclusion conditions, permitted missing fields, correlation key, time bounds, ordering, threshold, duplicate handling, known administrative activity and evidence an analyst needs to close the case. Convert both a matching and nonmatching raw event to your SIEM's normalized form. Verify that a missing field cannot accidentally place unrelated users in the same group. A rule that passes syntax validation still needs a lab action and a comparison case.

## Verify

Match the 4624 target session to the subject session on a later file check and explain its access mask.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| No matching rows | Example record number used | Replace it with a real local Security record number. |
| Events from unrelated hosts match | Only the logon ID was used | Restrict matches by source computer and boot period. |

## References

- Continue with [Sysmon, forwarding and SIEM](../../collection/docs/16-sysmon-and-forwarding.md).
- [4624(S) An account was successfully logged on. - Windows 10](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/event-4624) · Microsoft archive
- [5136(S) A directory service object was modified. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5136) · Microsoft
- [5145(S, F) A network share object was checked to see whether client can be granted desired access. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5145) · Microsoft
- [4663(S) An attempt was made to access an object. - Windows 10](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/event-4663) · Microsoft archive
- [4688(S) A new process has been created. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4688) · Microsoft
- [Get-WinEvent (Microsoft.PowerShell.Diagnostics) - PowerShell](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent) · Microsoft
- [Audit Security Group Management - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-security-group-management) · Microsoft
- [Troubleshoot Active Directory Federation Services with events and logging](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/troubleshooting/ad-fs-tshoot-logging) · Microsoft
- [4776(S, F) The computer attempted to validate the credentials for an account. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4776) · Microsoft

---

**Next** · [8.2 · Find the first missing event](troubleshooting.md)
