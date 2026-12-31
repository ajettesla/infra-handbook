# 11.06 — Authentication auditing, event fields and defensive investigation

[← 11.05 Credential protection](credential-protection.md) · [Chapter guide](../../11-authentication/README.md) · [12 AD Certificate Services →](../../certificates/docs/certificates-complete.md)

**Lab:** CL01 member, DC01/DC02, FS01 Reports share and private accounts from [10 AD](../../active-directory/docs/active-directory-complete.md). Use only normal authorized sign-ins and synthetic examples. Audit policy is separate from protocols. Live validation pending.

## 1. Where a log is produced

Windows does not record every authentication step on the same machine. A successful Kerberos ticket request normally appears at the issuing DC, a successful resource logon at the receiving host, and file access at the owner. Cached ticket/session reuse may remove a later DC request or logon event. The collecting agent forwards a record; it does not create the original audit event. See [17 Logging](../../logging/docs/logging.md) and [18 Collection](../../collection/docs/collection-complete.md).

```mermaid
flowchart LR
    C["CL01 local logon / process"] --> D["DC KDC or validating authority"]
    D --> S["FS01 app authentication"]
    S --> A["FS01 resource authorization"]
    C --> E["CL01 Security: 4624, 4648, 4688 as applicable"]
    D --> F["DC Security: 4768, 4769, 4771 or 4776"]
    S --> G["FS01 Security: 4624/4625"]
    A --> H["FS01 share/file evidence"]
    E --> I["Collector / SIEM"]
    F --> I
    G --> I
    H --> I
```

Auth events are written by Security-Auditing provider to Security EVTX under audit policy. Other diagnostics (NTLM Operational, Directory Service, TerminalServices, Schannel, CAPI2, WinRM, IIS files) have independent enablement/retention. Do not confuse DS diagnostics with general Security policy or assume every failed TLS handshake emits 4625.

## 2. Audit subcategories and event IDs

Use the complete [17.02 Audit Policy reference](../../logging/docs/audit-policy-reference.md) for all categories, success/failure flags, GUIDs and backup/restore. These are common authentication-specific choices.

| Audit category / subcategory | Event(s) | Typical host / proof |
|---|---|---|
| Logon/Logoff → Logon | 4624 S, 4625 F | New logon success/failure on host processing it |
| Logon/Logoff → Logon | 4648 S | Explicit credential attempt; not proof remote success |
| Logon/Logoff → Logoff | 4634 S, 4647 S | Session ended / user initiated logoff |
| Logon/Logoff → Special Logon | 4672 S, 4964 S conditional | Sensitive privileges or configured special group assigned |
| Logon/Logoff → Other Logon/Logoff Events | 4778/4779, 4800/4801 | Session reconnect/disconnect, lock/unlock |
| Logon/Logoff → Group Membership | 4627 S | Group membership in logon context if generated |
| Account Logon → Credential Validation | 4776 S/F | Local authority or DC validates NTLM credentials |
| Account Logon → Kerberos Authentication Service | 4768 S/F, 4771 F | TGT request/outcome, pre-auth failure on KDC |
| Account Logon → Kerberos Service Ticket Operations | 4769 S/F, 4770 S | Ticket request/renewal at KDC |
| Account Management → User Account Management | 4740, 4767, 4723/4724 | Lockout/unlock, password change/reset attempts at authority |
| Detailed Tracking → Process Creation | 4688 S | New process, command line optional distinct setting |
| Object Access → File Share / Detailed File Share | 5140, 5145 | Share access / access check on file server |
| Object Access → File System | 4663 | Audited access on object with applicable SACL |
| Object Access → Filtering Platform Connection | 5156/5157 | Permitted/blocked connection, not authentication |

4772, 4773, 4777 are defined separately but not ordinarily invoked as documented in the audit reference. Do not build detections expecting them instead of actual 4768/4769/4776 outcome codes. Events vary by OS update and operation. Success audit is event semantics, not always end-to-end user success (4648 is an attempt).

Check effective policy locally or in approved management console:

```powershell
auditpol.exe /get /subcategory:"Logon"
auditpol.exe /get /subcategory:"Logoff"
auditpol.exe /get /subcategory:"Special Logon"
auditpol.exe /get /subcategory:"Credential Validation"
auditpol.exe /get /subcategory:"Kerberos Authentication Service"
auditpol.exe /get /subcategory:"Kerberos Service Ticket Operations"
auditpol.exe /get /subcategory:"User Account Management"
Get-WinEvent -ListLog Security |
    Select LogName,IsEnabled,RecordCount,LogMode,MaximumSizeInBytes,LogFilePath
```

Names assume English; use GUIDs from audit reference on other locales. In private lab configure only relevant S/F using approved GPO/policy (DC handles Account Logon, receiving members Logon/Logoff). Record baseline and restore actual prior settings; do not globally enable verbose categories in production. GPO refresh can override local settings. See [10.06 audit configuration](../../active-directory/docs/group-policy-advanced.md#9-practice-a-real-audit-policy-from-gpo-to-log).

## 3. Read Security XML, not just the rendered message

```powershell
$e = Get-WinEvent -FilterHashtable @{
    LogName='Security'
    ProviderName='Microsoft-Windows-Security-Auditing'
    Id=4624
    StartTime=(Get-Date).AddMinutes(-30)
} -MaxEvents 1
if ($e) {
    $xml = [xml]$e.ToXml()
    $fields = @{}
    foreach ($item in $xml.Event.EventData.Data) { $fields[[string]$item.Name] = [string]$item.'#text' }
    [pscustomobject]@{
        Host = $e.MachineName
        TimeUtc = $e.TimeCreated.ToUniversalTime().ToString('o')
        EventId = $e.Id
        Version = $e.Version
        Record = $e.RecordId
        User = $fields.TargetUserName
        SID = $fields.TargetUserSid
        LogonId = $fields.TargetLogonId
        Type = $fields.LogonType
        Package = $fields.AuthenticationPackageName
        IP = $fields.IpAddress
    }
}
```

Event XML has System metadata and named EventData fields. Raw values may be message resource IDs (`%%...`); rendered labels vary by locale. Read original XML for absent/changed fields and event version. No password data should be exported. Selected fields can still expose private operational details.

### 3.1 Field map by event

| Event | Key raw XML names (when present) | Interpretation caution |
|---|---|---|
| 4624 | SubjectUserSid, SubjectLogonId, TargetUserName, TargetDomainName, TargetUserSid, TargetLogonId, LogonType | Subject may be the requester/reporting context; Target is the new logon |
| 4624/4625 | AuthenticationPackageName, LogonProcessName, LmPackageName, IpAddress, IpPort, WorkstationName | Package/addresses can be missing or indicate proxy/intermediary; Negotiate not automatically Kerberos |
| 4624 | LogonGuid, TargetLinkedLogonId, ElevatedToken, ImpersonationLevel, TransmittedServices | Version-dependent; GUID may be all zeros; linked token not a different account necessarily |
| 4625 | Status, SubStatus, FailureReason, ProcessName, TargetUserName | Failure may have no real target SID/session; status and substatus both matter |
| 4648 | SubjectLogonId, TargetUserName, TargetDomainName, TargetServerName, ProcessName, TargetLogonGuid where present | Attempt using explicit credentials, not remote success |
| 4672 | SubjectLogonId, SubjectUserSid, PrivilegeList | Sensitive privileges assigned, common system/admin activity |
| 4768 | TargetUserName, ServiceName, IpAddress, TicketEncryptionType, PreAuthType, Status | Ticket request at KDC; newer fields/version differences |
| 4769 | TargetUserName, ServiceName, IpAddress, TicketEncryptionType, TicketOptions, Status, LogonGuid | ServiceName may identify account (FS01$), not full client-requested SPN |
| 4771 | TargetUserName, IpAddress, Status, PreAuthType | Kerberos failure code; offline password guessing is not necessarily visible here |
| 4776 | PackageName, TargetUserName, Workstation, Status | Authority validates NTLM; destination and IP not reliably provided |
| 4740 | TargetUserName, TargetSid, CallerComputerName as rendered; inspect raw fields | Lockout; caller may be intermediary |

Inspect actual version-specific XML. Some updated 4768/4769 events include supported encryption types, session encryption type and ticket hash fields; not all versions do. A ticket hash in a supported audit event is a correlation identifier, not a password hash or raw ticket. Do not normalize differing fields into one ambiguous "encryption" or "hash" field.

### 3.2 Status codes: distinguish error systems

| NTSTATUS (4625/4776 where applicable) | Typical meaning |
|---|---|
| 0x0 | Successful validation in applicable event |
| 0xC000006D | Logon failure, inspect SubStatus |
| 0xC0000064 | User name does not exist |
| 0xC000006A | Incorrect password |
| 0xC000006E | Account restriction |
| 0xC0000070 | Invalid workstation |
| 0xC0000071 | Password expired |
| 0xC0000072 | Account disabled |
| 0xC000015B | Requested logon type not granted |
| 0xC0000193 | Account expired |
| 0xC0000224 | Password must change |
| 0xC0000234 | Account locked out |
| 0xC000005E | No logon servers available |

KDC protocol codes differ (e.g. 0x18 pre-auth failed, 0x6 unknown client, 0x7 unknown service, 0x25 clock skew in relevant AP context). See [11.02 error table](kerberos-ticket-lifecycle.md#6-diagnose-error-codes-at-the-correct-layer). TLS alerts and IIS HTTP status codes are separate namespaces. Do not convert one using another lookup table.

## 4. Local session correlation versus cross-host correlation

```mermaid
flowchart TD
    A["4624 on FS01, TargetLogonId 0x123"] --> B["4672 / 5140 / 5145 / 4663 on FS01 if applicable"]
    A --> C["4634 on FS01, same local session ID"]
    D["4769 on DC01, KDC request record"] --> E["Compare identity, target service, time, IP / nonzero LogonGuid"]
    E -.-> A
    F["4776 on validating authority"] --> E
```

Example numbers are fictional. Local LUID is only meaningful for same host and boot. The same RecordId on different host/channel is unrelated. A DC's LUID is not the FS01 session key. 4624 LogonGuid can correlate some Kerberos workflows when populated; don't substitute all-zero GUID or invent missing join keys. Cross-host correlation is probabilistic unless strong identifiers and context align. IP may be NAT or intermediate app/proxy, IPv4 mapped IPv6 requires normalization, and workstation names may be absent. Preserve event occurrence UTC and ingestion timestamp separately.

**Existing tools:**
- [Get-IdentityAuditEvidence.ps1](../../logging/scripts/Get-IdentityAuditEvidence.ps1) queries latest candidate per role/event ID and reports missing/disabled/access state.
- [Get-LogonTimeline.ps1](../../logging/scripts/Get-LogonTimeline.ps1) uses an exact local 4624 RecordId and bounded time window to link same-host resource events.
- [Get-AuthenticationEvidence.ps1](../scripts/Get-AuthenticationEvidence.ps1) selects bounded event rows per ID and normalized metadata for one locally collected log, reports NoEvents vs QueryFailed. It does not collect credential material, raw ticket bytes or messages.

```powershell
# From authentication/scripts on FS01, elevated approved event-log reader:
.\Get-AuthenticationEvidence.ps1 -Role Resource -Minutes 15 -MaxPerId 30 |
    ConvertTo-Json -Depth 6 |
    Set-Content -LiteralPath .\auth-FS01.json -Encoding UTF8
# On DC01/DC02 separately use -Role Authority
```

Do not assume absence of rows equals absence of activity. The bounded newest samples can miss earlier events; record sampling limits. Access is local and may need approved Security log rights. Protect outputs and compare raw records in private SIEM workflow.

## 5. Normal lab: reconstruct a successful and a denied request

1. Confirm chosen audit settings, clock, log capacity, service/permissions and eligible test user.
2. On CL01 as Priya, record `whoami /user`, `klist` and time. Read approved FS01 Reports file. Record resulting connection and ticket metadata.
3. On the DC(s) inspect 4768/4769 if fresh requests occurred; 4776 if actual NTLM validation. Do not force cache clearing. On FS01 inspect 4624, selected share/file events, and actual access result.
4. Perform an authorized denial using existing read-only share permissions (one harmless test write attempt for which permission should be denied; if unexpectedly allowed, remove only new test file and review permission). No need for bad credential guessing. Note 4624 may remain valid while share/file denial occurs.
5. Compare repeated read/denial in existing session. Verify forwarding and normalized fields in SIEM, not merely source log presence. Roll back only test policy changes and approved marker artifacts.

| Evidence state | What to conclude |
|---|---|
| TGS issued + no target logon | Ticket not necessarily used; existing session, network or app failure possible |
| FS01 4624 and file denied | Authentication succeeded; inspect resource permission/operation |
| FS01 4625 + no 4776 | Could be Kerberos, local policy, another authority, missing audit or path |
| 4771 + later 4768 | Related identity/time/source may be valid follow-up, not automatic takeover |
| DC unavailable and CL01 type 11 | Cached interactive login; no guarantee of fresh domain access |
| No record on expected host | Confirm actual handling authority + audit + retention + query filters |

## 6. Defensive understanding of credential misuse

Mechanisms below are conceptual. Do not recreate attacks or collect authentication proof material in order to create detections.

| Risk | What goes wrong | Evidence and limitations | Defensive controls |
|---|---|---|---|
| Password guessing / spraying | Unauthorized online authentication attempts against one/many identities | 4625, 4771, 4776 failure per authority; source attribution and lockout/caller context | Strong credentials, MFA at applicable services, rate controls, monitoring |
| Kerberoasting | Service ticket protected with weak service-account secret may enable offline guesses | Unusual 4769 fan-out/target service identity/encryption; normal tickets identical in many fields, offline guessing not logged | gMSA / strong managed secrets, modern encryption, least privilege |
| AS-REP roasting | Pre-auth disabled account can expose AS reply material to offline guessing | Review pre-auth configuration changes and 4768 pre-auth context; no direct proof of offline guesses | Require pre-auth, strong identity governance and auditing |
| Pass-the-hash | Compromised NTLM-equivalent credential material used in authentication | Destination 4624 network/NTLM, 4776 authority, endpoint compromise evidence; logs cannot distinguish supplied password vs hash alone | LAPS, Credential Guard, admin tiers, NTLM reduction |
| Pass-the-ticket | Misused valid Kerberos ticket/session context | Destination activity inconsistent with user/device baseline; fresh TGS absence can be ordinary cache | Protect LSASS/keys, endpoint monitoring, least privilege |
| Golden/Silver ticket | Compromised KDC/service keys undermine authenticity of issued/presented tickets | Unusual service/logon identity, configuration and key compromise context; absent 4768/4769 alone not proof | DC/key protection, service secret lifecycle, coordinated recovery |
| NTLM relay | Authentication forwarded to unintended service with insufficient protections | Unexpected client/target, protocol and protection context; normal NTLM isn't evidence of relay | SMB signing, EPA/LDAP channel binding, reduce NTLM, segmentation |
| Delegation misuse | Overbroad/misconfigured delegated authority enables unwanted backend identity use | 5136 scoped attributes, service account and destination behavior | Restricted delegation, review privileged accounts |
| Identity token forging in federation | Signing/trust compromise can permit false assertions | AD FS/app validation, signing-key custody, authorized change and issuance coverage | [AD FS security](../../ad-fs/docs/ad-fs-complete.md), key protection and recovery |

Do not treat one event ID or encryption type as attack proof. Missing event requires evidence-coverage analysis. For suspected compromise of KRBTGT/domain/service keys follow authorized incident containment and [forest recovery](../../recovery/docs/backup-bare-metal-forest.md); don't reset critical credentials without coordinated plan. For detection design see [Chapter 20](../../detections/docs/detections-complete.md).

### 6.1 SOC correlation examples with synthetic data

**Password failure aggregation** (illustrative criteria, not a recommended universal threshold). Filter appropriate failure status/reason in 4625, 4771 and 4776 as separate providers/semantics. Group by verified source plus identity and authority over bounded window. Avoid double-counting one request reported by two different sources when building metrics. For one source attempting many distinct accounts, compare to expected app/service/gateway work. Correlate password failure then a later appropriate success with identity/source/host and timing. Avoid relying on 4776 workstation name as IP.

**Unusual service-ticket use:** example fictional DC records:
| Time UTC | Requester | Target account | Encryption | Context |
|---|---|---|---|---|
| 10:00 | priya | FS01$ | 0x12 | Daily Reports access |
| 10:01 | priya | APP01$ | 0x12 | Approved app |
| 10:03 | test-ops | svcLegacy | 0x17 | Investigate against expected service baseline |

If RC4 is expected due to compatibility, record dependency/remediation; it is not automatically Kerberoasting. Use permitted metadata (SPN owner, privilege level, managed account status, source device, request volume, peer service behavior, ticket type) and endpoint alerts when assessing. No ticket export or password recovery.

**Pass-the-hash hypothesis:** FS01 receives 4624 type 3 NTLM for an admin identity from an unusual managed workstation. Check actual authorization and task/service/process on FS01; compare DC 4776 where applicable, identity expected admin tier, source device security/credential compromise evidence and change ticket. Consider legitimate remote administration and cached/alternate credentials. Evidence of misuse is stronger when verified multi-source activity diverges from approved workflow.

**Validate detectors safely:** use the ordinary local sign-in / normal authorized resource read / deliberate permissions denial exercises above. Feed synthetic records into test detection environment for attack-like patterns; never obtain hashes, forge tickets or disable controls to generate telemetry. Ensure tests cover missing fields, false positives, reused sessions, multiple DCs and delayed collection.

## 7. Missing authentication event checklist

| Boundary | Check |
|---|---|
| No local logon event | correct local host/authority, logon category S/F, time, record retention/access |
| No ticket event | actual KDC(s), cache or renewal, service auth mechanism, policy |
| No NTLM Operational event | role-specific NTLM observation policy and real NTLM activity |
| No LDAP diagnostic | applicable diagnostic level/policy, secure query not targeted, actual LDS/DC channel |
| No file event | share vs filesystem, auditing/SACL, actual operation and owner |
| No SIEM event | source record, collector/agent read rights, filter/subscription/bookmark, ingestion timestamp and parser |

**Check yourself:** when is 4648 not a successful remote login? Why must a DC 4769 and FS01 4624 not be joined by local LUID? How would you determine an absent event is audit misconfiguration versus normal ticket reuse?

**References:** [4624](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4624) · [4625](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4625) · [4648](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4648) · [4768](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4768) · [4769](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4769) · [4776](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4776) · [Advanced audit policy](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/advanced-audit-policy-configuration)

[← 11.05 Credential protection](credential-protection.md) · [12 AD CS →](../../certificates/docs/certificates-complete.md)

For provider XML, actor/target fields, logon types and status interpretation, see [17.07 Event fields and correlation](../../logging/docs/event-field-correlation.md).
