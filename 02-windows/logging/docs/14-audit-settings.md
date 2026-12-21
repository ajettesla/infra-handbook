# Audit settings by role

**Reference** · Intermediate · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Use the role tables to choose only the evidence required for a specific system.

## Goal

Select a source machine, policy, extra audit requirement and controlled test for each event family.

## Prerequisites

- Permission to review the relevant policy and read the source channel.
- [Windows lab overview](../../overview/docs/00-index.md) and [AD FS and application sign-in](../../ad-fs/docs/13-ad-fs.md).

## Steps

Use this chapter at the console. Start with one change, a timestamp and an expected host. The tables specify useful lab selections, **not a recommendation to enable every row everywhere**. S means success, F means failure, S+F means both. An audit success can describe a security operation that succeeded even when an application failed later. The event IDs below are representative. Record what your version actually emits.

<span id="1-test-procedure"></span>

### Test procedure

1. Identify host, role, build, operator, time source and the exact action. Capture a normal control action on an unrelated test object.
2. Save effective policy and channel status. In a managed environment export a GPO report. On standalone systems use local policy. For a channel, record the original enabled flag, size and retention. For a SACL, record the exact object, identity, right and inheritance.
3. Change only one layer. Apply computer policy. Check the effective setting on the target, then generate a **new** test event. Do not weaken a production control to demonstrate a difference.
4. Find the record locally and keep the provider, XML and time. Test one action beyond the intended scope. Measure unrelated event volume. Verify the forwarded copy and normalized fields independently.
5. Restore temporary tracing and the exact experimental changes. Retain approved monitoring controls. Review whether any domain policy now overwrites the local result.

```powershell
$dir=Join-Path $HOME ('LabAudit-' + (Get-Date -Format yyyyMMddHHmmss))
New-Item -ItemType Directory -Path $dir -ErrorAction Stop | Out-Null
auditpol.exe /backup /file:"$dir\policy.csv"
auditpol.exe /get /category:* | Out-File "$dir\effective.txt"
Get-WinEvent -ListLog * -Force -ErrorAction Continue |
    Select-Object LogName, IsEnabled, RecordCount, LogMode, MaximumSizeInBytes |
    Export-Csv "$dir\channels.csv" -NoTypeInformation -Encoding UTF8
$since=Get-Date
```

Use a private directory. Review access errors separately. An audit-policy backup does not capture object SACLs, application settings, channel configuration or GPO source. Do not restore a whole-machine backup over unrelated changes. In the same console after testing run the next query, substituting IDs.

```powershell
$ids=4720, 4728, 4732, 5136
Get-WinEvent -FilterHashtable @{LogName='Security';StartTime=$since;Id=$ids} |
    Select-Object TimeCreated, MachineName, ProviderName, Id, Version, RecordId
```

<span id="2-1-account-and-session-audit"></span>

### 1 · Account and session audit

Computer Configuration → Policies → Windows Settings → Security Settings → Advanced Audit Policy Configuration → Audit Policies. Entries below omit the leading word Audit. All use Windows Logs → Security unless indicated.

| Machine and subcategory | Outcome | Action and evidence |
|---|---|---|
| Receiving host · Logon/Logoff → Logon | S+F | One successful sign-in and, if permitted, one typo using a disposable account. 4624 or 4625. Compare LogonType, package, source, status and substatus. 4648 indicates an explicit credential attempt. |
| Receiving host · Logoff | S | Sign out. 4647 describes user-initiated logoff, 4634 a terminated session. An abrupt shutdown can leave no pair. |
| Receiving host · Special Logon | S | Compare normal and administrative sign-in. 4672 lists assigned sensitive privileges. Frequent SYSTEM events are normal. |
| Session host · Other Logon/Logoff Events | S+F | Lock and unlock the lab desktop, 4800/4801. Disconnect and reconnect a remote session, 4779/4778. |
| DC or local SAM host · Account Logon → Credential Validation | S+F | 4776 validates credentials. Source workstation and status help. The destination service may be unknown. |
| DC · Kerberos Authentication Service | S+F | Fresh domain authentication, 4768 and pre-authentication failure 4771 when applicable. Note client IP and ticket data. |
| DC · Kerberos Service Ticket Operations | S+F | First access to a new domain service, 4769. Renewal can emit 4770. High volume on busy DCs. |
| Account authority · Account Management → User Account Management | S+F | 4720 create, 4722 enable, 4723 change attempt, 4724 reset attempt, 4725 disable, 4726 delete, 4738 modify, 4740 lockout, 4767 unlock, 4781 rename. Compare operator and target SIDs. |
| DC · Computer Account Management | S+F where supported | Join a member. 4741 for new computer, 4742 for changes, 4743 deletion. Reusing a prestaged computer can produce changes rather than creation. |
| Group authority · Security Group Management | S | Add then remove a disposable member. Global 4728/4729, local or domain local 4732/4733, universal 4756/4757. Inspect MemberSid separately from group SID and actor. |

A local group edit on CL01 belongs to CL01. A group change executed in a management console on CL01 against AD belongs to the writing DC. Distribution groups use their own management subcategory. Review Logon/Logoff → Account Lockout for logon attempts against an already locked account. That setting is separate from the event that originally recorded the lockout.

<span id="3-2-directory-policy-and-identity-services"></span>

### 2 · Directory, policy and identity services

| Host | Setting and additional gate | Test and interpretation |
|---|---|---|
| DC | DS Access → Directory Service Changes, S. Appropriate object and attribute SACL. | Add a description. 5136 modify. 5137 create, 5138 restore, 5139 move, 5141 delete require corresponding scope and rights. For creation/deletion include relevant container auditing. |
| DC | DS Access → Directory Service Access, S+F and explicit access rule | 4662. Inspect ObjectServer, AccessMask, Properties, ObjectType, ObjectName and actor. A control access mask such as 0x100 needs the actual extended right and target context. |
| DC | DS Access → Directory Service Replication or Detailed Directory Service Replication | Study lab replication between two DCs, including 4932/4933 when applicable. Detailed diagnostics can be high-volume. Cross-check Directory Service and repadmin. |
| DC | Policy Change → Authentication Policy Change, S | 4706/4707 trust add/remove, 4713 Kerberos policy, 4716 trust change, 4739 domain policy. Use existing change records or historical samples. Avoid changing trust simply for evidence. |
| Affected machine | Policy Change → Audit Policy Change, S+F | 4719 subcategory changes. Some records, including 4719, have special generation behavior. Check policy GUID and changed flags. |
| Affected machine | Policy Change → Authorization Policy Change, S | 4704 or 4705 for assigned or removed user rights. Compare affected SID with operator. |
| AD FS node | Object Access → Application Generated, S+F. Service rights, event checkboxes and farm audit level. | 1200/1201 application token, 1202/1203 fresh credential check. See [AD FS](../../ad-fs/docs/13-ad-fs.md). |
| CA | Object Access → Certification Services, S+F and CA Properties → Auditing | 4886 received, 4887 issued, 4888 denied, 4889 pending. 4882 permissions, 4885 audit filter, 4891 configuration. See [AD CS](../../certificates/docs/12-certificate-services.md). |
| NPS | Logon/Logoff → Network Policy Server, S+F | 6272 accept, 6273 deny. Capture policy, RADIUS client, user and reason code. Accounting is a separate file or database setting. |

For AD-integrated DNS changes, also inspect DNS Server Audit. For a GPO edit inspect the directory and SYSVOL portions and the affected client's GroupPolicy/Operational channel. A policy edit is not proof a particular computer applied it.

<span id="4-3-execution-and-data-access"></span>

### 3 · Execution and data access

| Subcategory | Outcome and location | Observation |
|---|---|---|
| Detailed Tracking → Process Creation | S on execution host | 4688. Separately enable command-line capture. Check target versus creator identities and elevated token type. |
| Detailed Tracking → Process Termination | S on execution host | 4689. Join within host and process lifetime. PID reuse can create false pairs. |
| Object Access → Other Object Access Events | S+F on task host | 4698, 4699, 4700, 4701, 4702. Also enable Task Scheduler history for actual runs. |
| System → Security System Extension | S on service host | 4697 service install. Compare System 7045, start type and executable. |
| Object Access → Registry | S+F on endpoint plus SACL | 4657 for successful value change. Audit Set Value. Denials can require other object access records. |
| Object Access → File System | S+F plus object SACL | 4656 request, 4663 audited access, 4660 delete, 4670 permission change when applicable. Capture file path, handle, access mask and process. |
| Object Access → File Share | S+F on file server | 5140 initial share access in a session. 5142, 5143, 5144 for share add, modify, remove. |
| Object Access → Detailed File Share | S+F on file server | 5145 check including RelativeTargetName. Failure pertains to share-level denial. NTFS may still deny after this check passes. |
| Object Access → Removable Storage | S+F on endpoint | Compare access to an approved test drive. File access is separate from device attachment. Review 4663 and failures. |
| Detailed Tracking → PNP Activity | S on endpoint | 6416 external device recognized where supported. A device event cannot prove data transfer. |
| Privilege Use → Sensitive Privilege Use | S+F on selected hosts | 4673/4674. Separate a privilege assigned at logon from a privileged operation attempted. Measure volume. |
| Object Access → Filtering Platform Connection | S+F on test host | 5156 allowed, 5157 blocked. Review application, direction, addresses, protocol and ports. Success can be very noisy. |
| Object Access → Filtering Platform Packet Drop | F on test host | 5152 packet drop. Also review firewall text log and profile. |

The remaining audit families matter when an application needs them. Inspect `auditpol /list /subcategory:*` for the installed set. Distribution and application groups, policy changes to filtering and firewall rules, IPsec negotiation, system integrity, RPC calls, handle manipulation and detailed replication have distinct controls. Global Object Access Auditing can add global file or Registry SACLs. Estimate the effect on every object before using them. A group membership or system integrity event cannot replace a file access event.

<span id="5-4-channels-and-files-beyond-security"></span>

### 4 · Channels and files beyond Security

| Component | Enable or inspect | Controlled test |
|---|---|---|
| PowerShell | [5.1 vs 7 module, script and transcript settings](../../powershell/docs/03-powershell.md) | Record a unique marker. Match 4104 fragments by host, ScriptBlockId and sequence. |
| WMI | [WMI Activity, namespace auditing and Sysmon](../../remote-management/docs/11-remote-management.md) | Compare a read, a permission denial and registration inventory. Do not expect a full query log in Operational. |
| WinRM | Microsoft-Windows-WinRM/Operational on both ends | Compare Test-WSMan with an actual authorized session. |
| RDP | TerminalServices-RemoteConnectionManager and LocalSessionManager Operational | Separate authentication, session creation, disconnect and reconnect. |
| NTLM | Security Options audit policies plus NTLM/Operational | Check outgoing, incoming and domain audit points in [Authentication](../../authentication/docs/10-windows-authentication.md). |
| Directory Service | NTDS Diagnostics, 16 LDAP Interface Events, temporary 15 Field Engineering if needed | 2889 for applicable binds and 1644 for qualifying searches. Restore original values. |
| DNS | DNS-Server Audit for changes, Analytical for traffic, optional debug file | Create, query and delete one test record. Estimate query volume. |
| DHCP | Enable audit logging and collect text rotation plus server channels | Match a lease and renewal to a client ID, scope and time. |
| Defender | Windows Defender/Operational | Check status and approved configuration changes, 5007. Review detection 1116 separately from action 1117. |
| App control | AppLocker rule collection Audit only, CodeIntegrity/Operational | Compare would-block and actual block records. |
| IIS | Site → Logging → W3C → Select Fields | Request one known test URL. Compare status, substatus and HTTPERR. |
| Print service | PrintService/Operational → Enable Log on spooler host | A permitted test print can produce 307. Protect document and user names. |
| BITS | Bits-Client/Operational where available | Compare approved background job ID, owner and transfer outcome. |
| Windows Update | WindowsUpdateClient/Operational, Setup, CBS and DISM files | Compare update identifier with installation outcome and restart. |
| Forwarding | Eventlog-ForwardingPlugin/Operational at source, EventCollector/Operational at collector | Compare source marker, subscription runtime and forwarded copy. |

<span id="6-5-collection-priorities-and-negative-evidence"></span>

### 5 · Collection priorities and negative evidence

**Start continuously** with authentication, account and group changes, audit configuration, role health and selected execution records. **Expand by role** with DC changes, certificate issuance, federation, sensitive file objects, named Registry paths and DNS configuration. **Time-limit detailed diagnostics** such as full WMI traces, verbose federation messages or unrestricted connection logging unless measured capacity and retention support them.

Security 1102 identifies a cleared Security log. Use historical samples for analysis. Never clear a log to test a rule. A gap without 1102 could be rotation, a collector restart, server inactivity, a disabled channel, time skew or a query error. At least one expected synthetic marker per approved test interval makes those explanations easier to separate.

## Verify

Keep one original record, a comparison action, effective settings and any cleanup evidence for each test.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Policy is enabled but log is empty | An extra application filter or SACL is required | Check the rule for that event and generate new activity. |
| Collector reports a gap | Source volume or retention changed | Inspect the oldest local record and collector reading position. |

## References

- Continue with [Read XML and follow a session](15-event-xml.md).
- [Audit Filtering Platform Connection - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-filtering-platform-connection) · Microsoft
- [Audit Network Policy Server - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-network-policy-server) · Microsoft
- [Advanced Audit Policy Configuration settings](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/advanced-audit-policy-configuration) · Microsoft
- [4719(S) System audit policy was changed. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4719) · Microsoft
- [Audit PNP Activity - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-pnp-activity) · Microsoft
- [1102(S) The audit log was cleared. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-1102) · Microsoft
- [4740(S) A user account was locked out. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4740) · Microsoft
- [4625(F) An account failed to log on. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4625) · Microsoft
- [Audit Other Object Access Events - Windows 10](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-other-object-access-events) · Microsoft archive
- [Audit Security Group Management - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-security-group-management) · Microsoft
- [Audit Computer Account Management - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-computer-account-management) · Microsoft
- [Audit Authentication Policy Change - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-authentication-policy-change) · Microsoft
- [Audit Other Logon/Logoff Events - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-other-logonlogoff-events) · Microsoft
- [Audit File Share - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-file-share) · Microsoft
- [Audit Special Logon - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-special-logon) · Microsoft
- [4648(S) A logon was attempted using explicit credentials. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4648) · Microsoft
- [Monitor the Use of Removable Storage Devices](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-server-2012-r2-and-2012/jj574128%28v%3Dws.11%29) · Microsoft archive
- [5152(F) The Windows Filtering Platform blocked a packet. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5152) · Microsoft
- [Advanced security audit policy settings - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/advanced-security-audit-policy-settings) · Microsoft
- [5136(S) A directory service object was modified. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5136) · Microsoft
- [4662(S, F) An operation was performed on an object. - Windows 10](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/event-4662) · Microsoft archive
- [Troubleshoot Active Directory Federation Services with events and logging](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/troubleshooting/ad-fs-tshoot-logging) · Microsoft
- [Secure, Delegate, Audit AD CS Administration - Windows Server](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/secure-delegate-audit-certification-authority) · Microsoft

---

**Next** · [8.1 · Read XML and follow a session](15-event-xml.md)
