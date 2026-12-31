# Audit policy exercises: all categories and subcategories

**Chapter 17 · Further study 17.08**

[Main book](logging.md) · [← Event fields](event-field-correlation.md) · [Next → Retention lab](channel-retention-lab.md)

> Draft; live test pending. The [17.02 full catalogue](audit-policy-reference.md) enumerates event IDs, S/F keywords and conditional/legacy definitions. This is a complementary implementation map, not a claim that every defined event is reproducible. Use a disposable environment and a separate test identity. Do not intentionally cause security failures, lockouts, credential exposure or service outages.

## 1. One method for every exercise

```mermaid
flowchart TD
    A[Choose category and exact subcategory] --> B[Find provider, event ID and expected host]
    B --> C[Record effective policy and conditions]
    C --> D{Safe supported test?}
    D -->|Yes| E[Perform one scoped approved operation]
    D -->|No| F[Observe legitimate existing evidence]
    E --> G[Query original channel by provider and time]
    F --> G
    G --> H{Expected record and fields?}
    H -->|Yes| I[Save evidence and restore own changes]
    H -->|No| J[Check policy, role, SACL, cache, volume and version]
```

Use the exact subcategory names returned by the host (localized names can differ). See [17.05](audit-policy-implementation.md) for policy commands, backup, per-user and GPO precedence, restoring exact settings and a process lab. Example read-only inventory:

```powershell
auditpol.exe /list /category
auditpol.exe /list /subcategory:* /v
auditpol.exe /get /category:* /r
```

For any exercise: (1) inspect current effective success and failure settings, record originals and obtain authorization if change is necessary; (2) enable only the required outcome(s) as in 17.05, plus any necessary role/producer settings and scoped SACL as in 17.06; (3) record start UTC, unique harmless marker and destination; (4) query the host in the table; (5) compare actual provider, version, fields and outcome against the full catalogue; (6) restore only own changes, verify exact initial configuration. If no record appears, do not assume the operation failed. Some roles, extensions, outcomes and platform builds cannot generate every event.

**S/F is not severity.** Success and Failure are independent audited outcomes. Event IDs do not necessarily have both; check the specific mapping. A success example may have cached credential state, missing object SACL, disabled provider or an operation that does not qualify. Many observations below require a pre-existing supported configuration; use read-only observation rather than forcing the circumstance.

The examples list selected IDs, not the complete mapping. Default source is Microsoft-Windows-Security-Auditing in Security unless noted. For AD FS 1200/1201 use AD FS Auditing provider. Each row specifies where to start the query. Record observed, not observed, not applicable, or not tested as distinct results.

## 2. System

| Subcategory | Selected event IDs | Safe test or observation | Expected host |
|---|---|---|---|
| Security State Change | 4608 | Observe normal authorized lab startup; do not change clock or audit failure policy. | Local host |
| Security System Extension | 4697 | Use the existing approved service installation lab; inspect System 7045 separately. | Service host |
| System Integrity | 5038, 6281 | Observe existing integrity failures; do not cause driver signature or cryptographic failures. | Affected host |
| IPsec Driver | 4960, 5478 | Observe approved IPsec tunnel operational history; no forced packet tampering. | IPsec endpoint |
| Other System Events | 5024, 5025 | Read normal firewall service lifecycle history; do not stop firewall for test. | Local host |

## 3. Logon/Logoff

| Subcategory | Selected event IDs | Safe test or observation | Expected host |
|---|---|---|---|
| Logon | 4624, 4625, 4648 | Perform one approved successful lab sign-in; only test a single failed sign-in with known safe lockout budget. | Target host |
| Logoff | 4634, 4647 | Sign out an isolated lab user; distinguish session termination and user request. | Session host |
| Account Lockout | 4625 | Observe an existing locked-account failure; do not lock an account deliberately. 4740 belongs to User Account Management. | Target host |
| IPsec Main Mode | 4650, 4652 | Observe approved IPsec negotiation; requires configured endpoints. | IPsec endpoint |
| IPsec Quick Mode | 5451, 5452 | Observe normal IPsec security association establishment/end. | IPsec endpoint |
| IPsec Extended Mode | 4978, 4982 | Observe existing AuthIP extended mode, only on supported configuration. | IPsec endpoint |
| Special Logon | 4672, 4964 | Inspect a normal authorized administrative sign-in; 4964 additionally requires configured special groups. | Target host |
| Other Logon/Logoff Events | 4800, 4801, 4778, 4779 | Lock/unlock a lab desktop or reconnect/disconnect approved RDP session. | Session host |
| Network Policy Server | 6272, 6273 | Use normal allowed/denied test authentication through installed NPS with test identity; no account lockout. | NPS server |
| User / Device Claims | 4626 | Observe claims on configured claims-aware authorization; not expected on ordinary local sign-in. | Target host |
| Group Membership | 4627 | Sign in using test user with existing groups; also needs appropriate logon auditing. | Target host |
| Access Rights | — | Inspect installed policy and provider documentation; no verified event mapping. Do not invent an ID. | Build-specific |

## 4. Object Access

| Subcategory | Selected event IDs | Safe test or observation | Expected host |
|---|---|---|---|
| File System | 4656, 4663, 4660 | Perform scoped file lab in 17.06 with matching audit ACE. | File host |
| Registry | 4657 | Change one test value using the 17.06 registry lab. | Key host |
| Kernel Object | 4656, 4663 | Observe specially audited supported kernel object access; this is not equivalent to file auditing. | Local host |
| SAM | 4661 | Observe normal authorized SAM object access under required audit conditions; do not read password material. | Account authority |
| Certification Services | 4886, 4887 | Enroll one approved test certificate with CA auditing and CA audit filter configured. | CA |
| Application Generated | 1200, 1201 | Observe normal AD FS token issuance results with AD FS auditing configured; provider is AD FS Auditing. | AD FS server |
| Handle Manipulation | 4658, 4690 | Observe audited handle closure or duplication with object policy/conditions; not every process handle qualifies. | Local host |
| File Share | 5140 | Open an approved test SMB share from the test client. | File server |
| Filtering Platform Packet Drop | 5152 | Observe existing policy drops in isolated lab with auditing enabled briefly; avoid traffic floods. | Filtering host |
| Filtering Platform Connection | 5156, 5157 | Make a normal connection to an approved test listener; high volume, keep interval short. | Filtering host |
| Other Object Access Events | 4698, 4699, 4702 | Register, update, delete uniquely named benign lab task using Chapter 06. | Task host |
| Detailed File Share | 5145 | Read an approved test SMB file; check requested access, share and relative target. | File server |
| Removable Storage | 4663 | Read a synthetic test file on approved removable media; confirm device classification. | Media host |
| Central Policy Staging | 4818 | Observe configured central access policy staging; requires Dynamic Access Control scenario. | Resource server |

## 5. Privilege Use

| Subcategory | Selected event IDs | Safe test or observation | Expected host |
|---|---|---|---|
| Sensitive Privilege Use | 4673, 4674 | Observe ordinary approved privileged operations; do not dump credentials or manipulate protected processes. | Local host |
| Non Sensitive Privilege Use | 4673, 4674 | Observe ordinary approved operations that exercise applicable privilege; event presence depends on operation and settings. | Local host |
| Other Privilege Use Events | 4985 | Observe existing transaction-state event where applicable; not a general-purpose privilege test. | Local host |

## 6. Detailed Tracking

| Subcategory | Selected event IDs | Safe test or observation | Expected host |
|---|---|---|---|
| Process Creation | 4688 | Start an ordinary child cmd.exe as in 17.05; inspect NewProcessId. | Process host |
| Process Termination | 4689 | Allow that child to exit normally; compare process ID within same boot. | Process host |
| DPAPI Activity | 4692, 4693 | Observe existing DPAPI master-key backup/recovery events in legitimate domain workflow; do not extract keys. | Relevant host |
| RPC Events | 5712 | Observe existing RPC event on supported provider/build; verify generation and volume first. | RPC host |
| Plug and Play Events | 6416 | Attach approved removable test hardware to lab VM or physical lab computer. | Device host |
| Token Right Adjusted Events | 4703 | Observe ordinary application adjusting its own token in approved lab; not all privilege activity emits it. | Local host |

## 7. Policy Change

| Subcategory | Selected event IDs | Safe test or observation | Expected host |
|---|---|---|---|
| Audit Policy Change | 4719, 4907 | Use existing process audit setting and test file SACL lab; record change and rollback. | Changed host |
| Authentication Policy Change | 4713, 4739 | Inspect approved domain policy administration history; no trust or authentication policy manipulation for a test. | DC |
| Authorization Policy Change | 4704, 4705 | Inspect authorized existing user-right assignment history; avoid granting extra rights to generate logs. | Changed host |
| MPSSVC Rule-Level Policy Change | 4946, 4947, 4948 | Use approved isolated firewall lab with uniquely named disabled test rule; verify and remove only own rule. | Firewall host |
| Filtering Platform Policy Change | 5446 | Observe normal WFP callout changes; high volume, no broad filter manipulation. | Filtering host |
| Other Policy Change Events | 6144, 6145 | Observe normal Group Policy security processing where supported; inspect role and provider. | Processing host |

## 8. Account Management

| Subcategory | Selected event IDs | Safe test or observation | Expected host |
|---|---|---|---|
| User Account Management | 4720, 4722, 4725, 4726 | Create, disable, enable, delete only unique nonprivileged test account in lab; check actor and target SID. | SAM host or DC |
| Computer Account Management | 4741, 4742, 4743 | Observe approved lab join or computer object lifecycle; do not remove an active computer. | DC |
| Security Group Management | 4728, 4732, 4756 | Add/remove test user in a uniquely named nonprivileged group of matching scope. | Group authority |
| Distribution Group Management | 4746, 4751, 4761 | Add/remove synthetic member in authorized lab distribution group matching scope. | DC |
| Application Group Management | 4783, 4785 | Legacy/special application group support; observe existing records only. | Supporting application/authority |
| Other Account Management Events | 4793 | Observe existing password policy checking API activity; do not test real user passwords. | Account authority |

## 9. DS Access

| Subcategory | Selected event IDs | Safe test or observation | Expected host |
|---|---|---|---|
| Directory Service Access | 4662 | Read/modify an approved test OU attribute with matching scoped directory audit ACE. | DC |
| Directory Service Changes | 5136, 5137, 5141 | Create/change/remove only test directory object under scoped SACL; compare correlation ID. | DC |
| Directory Service Replication | 4932, 4933 | Observe scheduled normal replication between existing lab DCs. | DC |
| Detailed Directory Service Replication | 4928, 4934 | Observe replication topology/attribute events where supported; do not alter replication to force event. | DC |

## 10. Account Logon

| Subcategory | Selected event IDs | Safe test or observation | Expected host |
|---|---|---|---|
| Credential Validation | 4776 | Observe authorized NTLM authentication where policy allows; do not weaken NTLM restrictions. | Credential authority |
| Kerberos Service Ticket Operations | 4769 | Access existing authorized domain service from normal domain user; cached ticket may avoid new request. | DC |
| Other Account Logon Events | — | Reserved/no verified current event mapping in reference; verify installed policy, no invented ID. | Build-specific |
| Kerberos Authentication Service | 4768, 4771 | Observe ordinary domain sign-in with DC access; no forced failure or ticket purge required. | DC |

## 11. Read and record the result

Example for the process creation exercise; use your own test start time.

```powershell
$since = (Get-Date).AddMinutes(-5)
Get-WinEvent -FilterHashtable @{
    LogName='Security'; ProviderName='Microsoft-Windows-Security-Auditing'
    Id=4688; StartTime=$since
} -MaxEvents 30 | ForEach-Object { $_.ToXml() }
```

A cap is deliberate; narrow the time/field filter if volume is high. Save only approved sanitized evidence. Use [17.07](event-field-correlation.md) to interpret actor versus target and match session/process IDs. For the full per-role instructions, use [Part 6](logging.md#part-6-apply). For collecting the proven source event, see [18 log collection](../../collection/docs/collection-complete.md).

| Evidence item | Record in lab notes |
|---|---|
| Policy state | Before, during and restored S/F |
| Role and source | Host, build, provider, channel, version |
| Operation | Test marker, UTC start/end, object and expected outcome |
| Result | Actual ID, record ID, selected fields; or no matching record with reason |
| Cleanup | Exact restored configuration and verification |

References: [Advanced security audit policy settings](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/advanced-security-audit-policy-settings) · [Audit policy command](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol).
