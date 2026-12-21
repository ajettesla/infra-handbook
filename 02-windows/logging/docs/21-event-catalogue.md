# Read 74 Windows Security and System event IDs

**Reference** · Intermediate · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Look up the computer, control and evidence before treating a missing ID as a collection problem.

Use **ID + channel + provider + version** together. This list covers 72 IDs to look for when the relevant conditions occur, plus two unused definitions. To find an AD FS request (1200–1207), a certificate request (4886–4889), a DNS record or other sources, use the [full settings table](19-logging-matrix.md). Sysmon has its own [event numbers](../../collection/docs/17-sysmon-and-defender.md).

## How to test one row

1. Open the linked setting for the host that made the decision. **DC** means domain controller, **S** success, **F** failure and **SF** both. An account in the local user database is managed on the machine holding it. A domain account change is audited on the DC handling the write. Verify [effective policy](01-log-types.md), then perform one approved action.
2. Check Security under Microsoft-Windows-Security-Auditing unless a different provider is listed. Security 1102 comes from Microsoft-Windows-Eventlog. System 7036, 7040 and 7045 use Service Control Manager. A service state record can be absent on some systems.
3. In an elevated PowerShell window on the correct machine, select one ID and a narrow time range. This example reads an existing logon. Substitute the channel, provider and ID together. A query returning no results can mean no matching activity in that interval. Check access errors separately.

```powershell
$filter = @{
    LogName = 'Security'
    ProviderName = 'Microsoft-Windows-Security-Auditing'
    Id = 4624
    StartTime = (Get-Date).AddMinutes(-30)
}
$evt = Get-WinEvent -FilterHashtable $filter -MaxEvents 1 -ErrorAction Stop
$evt | Format-List MachineName,LogName,ProviderName,Id,Version,RecordId,TimeCreated
[xml]$xml = $evt.ToXml()
$xml.Event.EventData.Data | Select-Object Name,InnerText
if ($xml.Event.UserData) { $xml.Event.UserData.OuterXml }
```

Compare the [XML fields](15-event-xml.md) with the user's action. A SID [security identifier] follows an account across name changes. A logon ID only has meaning within a machine and boot period. A GUID [unique identifier] needs the correct context, such as an object, process or related operation. Retain the original time in UTC and a private record of the test. Compare the [collected copy](08-delivery.md).

### Extra controls and exceptions

- **Directory and file evidence** depends on the applicable audit subcategory and a matching SACL [object audit rules]. For 4656, 4660 and 4670 the table gives the file example. Use the [Registry subcategory and Registry rule](16-registry-files.md) for Registry objects. Review inheritance, identity, right and outcome for each rule.
- **4688** needs a separate setting if process arguments are required. **5145** uses Detailed File Share. Network share auditing does not require a per-file SACL. Evidence of local file access follows separate rules.
- **4616** and **4719** have special generation behavior independent of their associated audit switches. **1102** is a log service record. Inspect existing records for these checks. Do not clear logs or change a clock as a test.
- **4772 and 4773** are unused definitions. The DC records failure in the relevant ticket event instead. An enabled audit policy cannot make either unused ID appear.

## Sign-in, sign-out and local sessions

| ID | Meaning | Computer and setting | Fields and interpretation |
|---|---|---|---|
| 4624 | Logon succeeded | Session host · [Logon (SF)](06-authentication.md) | Compare TargetUserSid, TargetLogonId, LogonType and AuthenticationPackageName on the destination |
| 4625 | Logon failed | Logon target · [Logon (SF)](06-authentication.md) | Read Status and SubStatus with the attempted name, logon type and source. A locked account has an extra policy path |
| 4634 | Session ended | Session host · [Logoff (S)](06-authentication.md) | Join TargetLogonId on the same host and boot. A sudden restart can interrupt the pair |
| 4647 | User requested sign-out | Session host · [Logoff (S)](06-authentication.md) | Find the matching logon and look for the eventual session end. A disconnected session can remain active |
| 4648 | A process supplied explicit credentials | Initiating host · [Logon (SF)](06-authentication.md) | Compare initiating user, account supplied, process and target server. Verify success separately on the destination |
| 4672 | Sensitive privileges assigned at logon | Session host · [Special Logon (S)](06-authentication.md) | Match SubjectLogonId with 4624 and inspect PrivilegeList. Assignment alone does not show use |
| 4778 | Existing session reconnected | RDP host · [Other Logon/Logoff Events (SF)](rdp.md) | Compare client address, session name and LogonID with the prior disconnect |
| 4779 | Session disconnected | RDP host · [Other Logon/Logoff Events (SF)](rdp.md) | Check the original session on the host. Disconnecting can leave programs running |
| 4800 | Workstation locked | Endpoint · [Other Logon/Logoff Events (S)](desktop.md) | Match the user and session on the endpoint. This says nothing about the account lockout policy |
| 4801 | Workstation unlocked | Endpoint · [Other Logon/Logoff Events (S)](desktop.md) | Compare session and identity with 4800. Check for a remote session switch |

## User accounts

| ID | Meaning | Computer and setting | Fields and interpretation |
|---|---|---|---|
| 4720 | Account created | DC · [User Account Management (SF)](02-domain-controller.md) | Record the creator, TargetSid and initial flags. The new account may be disabled |
| 4722 | Account enabled | DC · [User Account Management (SF)](02-domain-controller.md) | Find its earlier disable event and check whether the owner still needs access |
| 4723 | Password change attempted | DC · [User Account Management (SF)](02-domain-controller.md) | Check the success or failure keyword and compare caller and target identity |
| 4724 | Password reset attempted | DC · [User Account Management (SF)](02-domain-controller.md) | Check the outcome, reset operator, target and help desk approval |
| 4725 | Account disabled | DC · [User Account Management (SF)](02-domain-controller.md) | Compare the selected SID and approval. Existing sessions may remain |
| 4726 | Account deleted | DC · [User Account Management (SF)](02-domain-controller.md) | Retain the deleted SID for historical joins. A recreated name can have another SID |
| 4738 | Account properties changed | DC · [User Account Management (SF)](02-domain-controller.md) | Compare populated fields with 5136 where available. A dash can leave the exact change unresolved |
| 4740 | Account locked out | DC · [User Account Management (SF)](02-domain-controller.md) | Check Caller Computer Name if populated, then compare recent 4771, 4776 or 4625 records across DCs |
| 4767 | Account unlocked | DC · [User Account Management (SF)](02-domain-controller.md) | Identify the unlocking user and target. Check for recurring failures from saved credentials |
| 4781 | Account renamed | DC · [User Account Management (SF)](02-domain-controller.md) | Follow the SID across the old and new names instead of treating them as two users |

## Security groups and computers

| ID | Meaning | Computer and setting | Fields and interpretation |
|---|---|---|---|
| 4727 | Global security group created | DC · [Security Group Management (S)](02-domain-controller.md) | Record the new group SID, domain and operator before following membership |
| 4728 | Member added to global group | DC · [Security Group Management (S)](02-domain-controller.md) | MemberSid identifies the addition. TargetSid identifies the group. Compare with 4720 |
| 4729 | Member removed from global group | DC · [Security Group Management (S)](02-domain-controller.md) | Match the same group and member SIDs and check whether nested access remains |
| 4732 | Member added to local group | DC or local host · [Security Group Management (S)](02-domain-controller.md) | On a DC check domain-local scope. On a member check that machine's local group and its SID |
| 4733 | Member removed from local group | DC or local host · [Security Group Management (S)](02-domain-controller.md) | Verify the host, group and removed SID against current membership |
| 4756 | Member added to universal group | DC · [Security Group Management (S)](02-domain-controller.md) | Resolve the member across domains and check the effective permissions of the group |
| 4757 | Member removed from universal group | DC · [Security Group Management (S)](02-domain-controller.md) | Compare prior membership and allow time for directory copies to update |
| 4741 | Computer account created | DC · [Computer Account Management (S)](02-domain-controller.md) | Identify the creator and machine SID. Account creation alone does not prove a successful join |
| 4742 | Computer account changed | DC · [Computer Account Management (S)](02-domain-controller.md) | Compare service names and changed attributes. Routine machine password updates can be expected |
| 4743 | Computer account deleted | DC · [Computer Account Management (S)](02-domain-controller.md) | Check the retirement ticket and residual DNS and inventory records |

## Tickets and credential checks

| ID | Meaning | Computer and setting | Fields and interpretation |
|---|---|---|---|
| 4768 | Ticket-granting ticket requested | DC · [Kerberos Authentication Service (SF)](06-authentication.md) | Check result, client address and pre-authentication fields on the DC. Look for 4771 for certain failures |
| 4769 | Service ticket requested | DC · [Kerberos Service Ticket Operations (SF)](06-authentication.md) | Check status, client and requested service. A successful ticket does not prove the server granted access |
| 4770 | Service ticket renewed | DC · [Kerberos Service Ticket Operations (SF)](06-authentication.md) | Compare service, account, ticket lifetime and client. Renewal need not mean a new interactive logon |
| 4771 | Kerberos pre-authentication failed | DC · [Kerberos Authentication Service (SF)](06-authentication.md) | Inspect the failure code, address and account before deciding whether a password was wrong |
| 4772 | Unused initial-ticket failure definition | DC · [Failure alternatives](06-authentication.md) | Windows does not emit this ID. Look at failure results in 4768 and applicable 4771 |
| 4773 | Unused service-ticket failure definition | DC · [Failure alternatives](06-authentication.md) | Windows does not emit this ID. Check failed 4769 records on the issuing DC |
| 4776 | Credential validation attempted | Account authority · [Credential Validation (SF)](06-authentication.md) | Read status and workstation on the account authority. Find the resource server separately |

## Process, service and scheduled task activity

| ID | Meaning | Computer and setting | Fields and interpretation |
|---|---|---|---|
| 4688 | Process started | Affected host · [Process Creation (S)](process-creation.md) | Check NewProcessId, image, creator, target identity if present and command line if enabled |
| 4689 | Process ended | Affected host · [Process Termination (S)](process-creation.md) | Match ProcessId to NewProcessId on the same host and process lifetime. Check exit status |
| 4697 | Service installed | Service host · [Security System Extension (S)](services.md) | Check the subject logon and service account separately. Compare path and name to System 7045 |
| 4698 | Task registered | Affected host · [Other Object Access Events (SF)](tasks.md) | Inspect TaskName and the XML action, trigger and execution account. Registration does not prove execution |
| 4699 | Task removed | Affected host · [Other Object Access Events (SF)](tasks.md) | Retrieve the last known definition and compare the removing user with the owner |
| 4700 | Task enabled | Affected host · [Other Object Access Events (SF)](tasks.md) | Verify schedule, action and next run under the configured account |
| 4701 | Task disabled | Affected host · [Other Object Access Events (SF)](tasks.md) | Check maintenance, the previous successful run and the expected output gap |
| 4702 | Task definition updated | Affected host · [Other Object Access Events (SF)](tasks.md) | Compare the new XML with a trusted earlier copy for changes in program, arguments and user |
| 7036 | Service entered a new state | Service host · System · [Service Control Manager](services.md) | Check service name and running or stopped state. Availability depends on build and service |
| 7040 | Service startup type changed | Service host · System · [Service Control Manager](services.md) | Read previous and new types. A startup setting can change while current state stays the same |
| 7045 | Service installed | Service host · System · [Service Control Manager](services.md) | Compare image, start type and service account. The service account alone does not identify the installer |

## Directory objects

| ID | Meaning | Computer and setting | Fields and interpretation |
|---|---|---|---|
| 4662 | A directory right was exercised or attempted | DC · [Directory Service Access (SF)](03-directory-objects.md) | Check outcome, object, AccessMask and Properties identifiers against the schema. Match the audit rule to the requested right |
| 5136 | An attribute changed | DC · [Directory Service Changes (S)](03-directory-objects.md) | Group related value removal and addition by object, attribute and correlation ID when present |
| 5137 | Object created | DC · [Directory Service Changes (S)](03-directory-objects.md) | Record class, distinguished name and GUID. Compare the parent container's auditing |
| 5138 | Deleted object restored | DC · [Directory Service Changes (S)](03-directory-objects.md) | Compare the original object identity with its restored location and current permissions |
| 5139 | Object moved | DC · [Directory Service Changes (S)](03-directory-objects.md) | Follow the same object GUID across the previous and new names. Recheck inherited settings |
| 5141 | Object deleted | DC · [Directory Service Changes (S)](03-directory-objects.md) | Record object identity, parent and actor. Check whether the deletion belonged to a larger approved operation |

## Files, Registry and shares

| ID | Meaning | Computer and setting | Fields and interpretation |
|---|---|---|---|
| 4656 | Handle requested | File host · [File System (SF)](files-shares.md) | Check requested rights and outcome. Match host, process and handle to later use |
| 4657 | Registry value changed | Affected host · [Registry (SF)](16-registry-files.md) | Compare key, value name, operation, previous and new data. Protect sensitive values |
| 4660 | Object deleted | File host · [File System (SF)](files-shares.md) | Resolve the name through prior records for the same handle and process while that handle was open |
| 4663 | Audited object access used | File host · [File System (SF)](files-shares.md) | Inspect ObjectName, ProcessName and actual access mask. Reading does not give the number of bytes sent |
| 4670 | Object permissions changed | File host · [File System (SF)](files-shares.md) | Compare old and new security descriptors and resolve affected SIDs |
| 5140 | Network share accessed | File host · [File Share (SF)](files-shares.md) | Compare the session, client and share name. One session can contain many file operations |
| 5142 | Share created | File host · [File Share (SF)](files-shares.md) | Check the local path, permissions, creator and approval on the file server |
| 5143 | Share modified | File host · [File Share (SF)](files-shares.md) | Compare share settings and permissions separately from backing file permissions |
| 5144 | Share deleted | File host · [File Share (SF)](files-shares.md) | Verify the share name and backing path. Data can still exist on disk |
| 5145 | Share access check | File host · [Detailed File Share (SF)](files-shares.md) | Inspect relative path, requested rights and access reason. File system permissions can still prevent the operation |

## Audit integrity, rights and trust changes

| ID | Meaning | Computer and setting | Fields and interpretation |
|---|---|---|---|
| 1102 | Security log cleared | Affected host · [Eventlog provider](protect-logs.md) | Inspect the Eventlog provider and subject in UserData. Compare the final forwarded and first surviving records |
| 4616 | System time changed | Affected host · [Independent of setting](desktop.md) | Compare old and new UTC time, process and user with clock service activity |
| 4704 | User right assigned | Affected host · [Authorization Policy Change (S)](02-domain-controller.md) | Identify the receiving SID and right. Check the effective policy on the affected machine |
| 4705 | User right removed | Affected host · [Authorization Policy Change (S)](02-domain-controller.md) | Compare the affected principal and later service logons with the change record |
| 4706 | Domain trust created | DC · [Authentication Policy Change (S)](02-domain-controller.md) | Document partner, direction, type and attributes and verify the intended access path |
| 4707 | Domain trust removed | DC · [Authentication Policy Change (S)](02-domain-controller.md) | Confirm the partner, affected applications and change approval with both domain owners |
| 4713 | Kerberos policy changed | DC · [Authentication Policy Change (S)](02-domain-controller.md) | Compare ticket policy values and the responsible change on the DC |
| 4716 | Trusted domain details changed | DC · [Authentication Policy Change (S)](02-domain-controller.md) | Compare trust attributes, direction and partner with the last approved state |
| 4719 | Audit policy changed | Affected host · [Independent of setting](02-domain-controller.md) | Read subcategory GUID and flags. Recheck effective settings independently after policy refresh |
| 4739 | Domain policy changed | DC · [Authentication Policy Change (S)](02-domain-controller.md) | Inspect changed domain attributes and correlate the operator with policy administration |

## Microsoft references and practical checks

- [Advanced audit policy](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/advanced-security-audit-policy-settings) · [Account changes](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-user-account-management) · [Group changes](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-security-group-management)
- [Security log clearing](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-1102) · [Clock changes](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4616) · [Policy changes](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4719)
- [Unused 4772](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4772) · [Unused 4773](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4773) · [Directory changes](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-directory-service-changes) · [Access checks](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5145)
- [Practice with related events](../../detections/docs/02-event-sequences.md) · [Return to the logging lab](README.md) · [Windows course map](../../overview/docs/01-course-map.md)

---

**Next** · [7.2 · Windows logging settings by event ID](19-logging-matrix.md)
