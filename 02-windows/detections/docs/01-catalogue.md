# Windows detection catalogue

**94 investigation ideas** for modules 53–57. Each row is a starting point to test. The ATT&CK column describes a possible behavior when the supporting evidence exists. A dash means the observation alone is too general to justify a specific mapping. IDs refer to Security unless the source is named. Verify the provider and [enable the controls](../../logging/docs/00-index.md#72-windows-logging-settings-by-event-id) before counting events.

1. Define the expected decision, source role, account, group or object and time window. Keep event time and arrival time separately. Validate real fields against [XML and parsed data](../../logging/docs/00-index.md#56-prove-delivery-from-source-to-detection).
2. Start with one expected positive, one permitted near miss, a duplicate copy, a missing join key and a late event. Test historical or invented records for disruptive actions. A source with no required audit coverage is unknown.
3. Compare against peers by role. Record sample size, threshold, reason, test period, expected exceptions and review date. Run without automated response until false positives and missing evidence are understood.
4. For an alert preserve original records and collect independent evidence before attributing a change to a user. Record what was observed, alternative explanations, unresolved questions and the next approved action. See [tested event chains](02-event-sequences.md) and [the evidence guide](../../forensics/docs/01-evidence.md).

## 53. Accounts and authentication

[Source setup and event interpretation](../../authentication/docs/11-logon-paths.md)

| Case | Evidence to join | Check before escalating | ATT&CK |
|---|---|---|---|
| 53.1 Repeated guesses | 4625 or 1203, many failed attempts for one user and source within 10 min | Service retries and shared proxies | [T1110.001](https://attack.mitre.org/techniques/T1110/001/) |
| 53.2 Password spraying | Count distinct target users per trusted client address and application over 10 min | NAT, SSO gateways, missing original address | [T1110.003](https://attack.mitre.org/techniques/T1110/003/) |
| 53.3 Failures then success | 4625 then 4624 or 1203 then 1202 with same identity, service and source | Typing error or account recovery | [T1078](https://attack.mitre.org/techniques/T1078/) |
| 53.4 Disabled account | 4625 status or substatus 0xC0000072, compare 4725 | Scheduled job with old identity | — |
| 53.5 Expired account | 4625 0xC0000193, compare account expiration and time | Distinguish expired password | — |
| 53.6 Locked identity | 4740 on DC with related 4625 0xC0000234 and caller name | Lockout is not proof of intent | — |
| 53.7 Dormant identity | Successful 4624 after verified inactivity over the baseline period | Coverage gap or seasonal user | [T1078.002](https://attack.mitre.org/techniques/T1078/002/) |
| 53.8 Privileged sign-in | 4624 plus 4672 on host and session, privileged SID inventory | Built-in service sessions | [T1078](https://attack.mitre.org/techniques/T1078/) |
| 53.9 Service account at desktop | 4624 type 2 or 10 for a managed service identity | Approved support window | [T1078.002](https://attack.mitre.org/techniques/T1078/002/) |
| 53.10 Concurrent users | Overlap distinct 4624 sessions before their end events for same SID | Several sessions or missing logoff | — |
| 53.11 Unusual workstation | New user and source device pair over stable history | Newly provisioned laptop | [T1078](https://attack.mitre.org/techniques/T1078/) |
| 53.12 Explicit credentials | 4648 process and account with destination logon when available | Management consoles and scheduled jobs | — |
| 53.13 Cached credentials | 4624 type 11, compare DC connectivity | Travel and offline work | — |
| 53.14 Remote interactive | 4624 type 10, session manager and gateway user | Approved jump host | [T1021.001](https://attack.mitre.org/techniques/T1021/001/) |
| 53.15 NTLM fallback | NTLM Operational and 4776, compare expected Kerberos by application | SPN, legacy service or local account | — |
| 53.16 Ticket anomaly | 4768/4769 response, encryption, service and user peer history | Different builds, renewals and trusts | [T1558](https://attack.mitre.org/techniques/T1558/) |
| 53.17 AD FS anomaly | 1200–1203, application, trusted edge client and Activity ID | Token reuse, retries and alternate issuers | — |
| 53.18 Certificate sign-in | 4768 populated certificate fields, issuer and identity vs prior issuance | Approved auto-renewal | [T1649](https://attack.mitre.org/techniques/T1649/) |

## 54. Directory and trust changes

[Source setup and event interpretation](../../logging/docs/00-index.md#64-ad-scope-and-replication)

| Case | Evidence to join | Check before escalating | ATT&CK |
|---|---|---|---|
| 54.1 New user | 4720 actor and TargetSid outside provisioning workflow | Onboarding ticket | [T1136.002](https://attack.mitre.org/techniques/T1136/002/) |
| 54.2 Account enabled | 4722 user SID after long disablement | Return from leave | [T1098](https://attack.mitre.org/techniques/T1098/) |
| 54.3 Short-lived identity | 4720 then 4726 on same SID within 30 min | Automated test accounts | [T1136.002](https://attack.mitre.org/techniques/T1136/002/) |
| 54.4 Privileged group edit | 4728, 4732 or 4756 with controlled group SID, preserve MemberSid | Delegated group administrator | [T1098](https://attack.mitre.org/techniques/T1098/) |
| 54.5 Computer created | 4741 compare creating subject and actual joining asset | Imaging and prestaged machines | — |
| 54.6 Password reset | Successful 4724 on sensitive identity outside normal actor set | Help desk approval | [T1098](https://attack.mitre.org/techniques/T1098/) |
| 54.7 Domain policy | 4739 or 4713 and effective values from policy comparison | Planned rollout | [T1484.001](https://attack.mitre.org/techniques/T1484/001/) |
| 54.8 Password policy weakened | 4739 or 5136 plus before and after values for length or lockout | Confirm effective fine-grained policy | [T1484.001](https://attack.mitre.org/techniques/T1484/001/) |
| 54.9 Group Policy edit | 5137/5136 under Policies with SYSVOL file changes | Routine version increment | [T1484.001](https://attack.mitre.org/techniques/T1484/001/) |
| 54.10 GPO link | 5136 on gPLink or gPOptions and affected OU scope | OU restructure | [T1484.001](https://attack.mitre.org/techniques/T1484/001/) |
| 54.11 Domain trust | 4706/4707/4716 against approved partners and direction | Migration change | [T1484.002](https://attack.mitre.org/techniques/T1484/002/) |
| 54.12 SID history | 4765 success or 4766 failure and migrated object SID | Cross-forest migration | [T1098](https://attack.mitre.org/techniques/T1098/) |
| 54.13 Service name modified | 5136 servicePrincipalName, identify owner and affected SPN | Service installation | [T1098](https://attack.mitre.org/techniques/T1098/) |
| 54.14 Delegation modified | 5136 delegation attributes and userAccountControl before and after | Approved backend change | [T1098](https://attack.mitre.org/techniques/T1098/) |
| 54.15 Protected object defaults | 5136 or 4662 on AdminSDHolder with permission evidence | SDProp and authorized changes | [T1098](https://attack.mitre.org/techniques/T1098/) |
| 54.16 Replication anomaly | 4932/4933, partner and schedule mismatch, directory health | Planned site repair | — |
| 54.17 Unexpected replication rights use (DCSync) | Scoped 4662 extended replication rights, subject and session origin | DC accounts and approved sync products | [T1003.006](https://attack.mitre.org/techniques/T1003/006/) |
| 54.18 Unrecognized controller changes (DCShadow) | Unexpected server or nTDSDSA object changes, SPN and partner history | Authorized promotion or removal | [T1207](https://attack.mitre.org/techniques/T1207/) |
| 54.19 KRBTGT changes | 4724/4738 on actual domain KRBTGT account SID | Planned rotation | [T1098](https://attack.mitre.org/techniques/T1098/) |
| 54.20 Service identity changed | 4738/5136 on designated services followed by service configuration changes | Planned account migration | [T1098](https://attack.mitre.org/techniques/T1098/) |
| 54.21 LAPS access | 4662 rights and object with known reader and protected property | Help desk action. Access need not mean use | — |
| 54.22 Directory permissions | 4662 write rights plus verified descriptor difference | Inherited permission reset | [T1098](https://attack.mitre.org/techniques/T1098/) |
| 54.23 Certificate issued | 4886 then 4887 by CA and request, compare template, requester and subject | Enrollment agent acting for user | [T1649](https://attack.mitre.org/techniques/T1649/) |
| 54.24 AD FS trust configuration | Relying party or claim rule difference and management audit | Metadata refresh | — |

## 55. Endpoint changes

[Source setup and event interpretation](../../collection/docs/17-sysmon-and-defender.md)

| Case | Evidence to join | Check before escalating | ATT&CK |
|---|---|---|---|
| 55.1 Process execution | 4688 or Sysmon 1 path, command line, signer, first observation | New software release | — |
| 55.2 Parent-child mismatch | Sysmon 1 parent and child GUID, examine both images | Updater or app launcher | — |
| 55.3 PowerShell | Reconstruct 4104 then compare 4103, account and process | Approved automation and fragments | [T1059.001](https://attack.mitre.org/techniques/T1059/001/) |
| 55.4 Unexpected interpreter | 4688 interpreter by user and initiating process | Logon script | [T1059](https://attack.mitre.org/techniques/T1059/) |
| 55.5 Administrative utility | New utility and parent and account on a sensitive host | Endpoint management agent | — |
| 55.6 Service registration | 4697 plus 7045 path and service account outside approved change | Software deployment | [T1543.003](https://attack.mitre.org/techniques/T1543/003/) |
| 55.7 Task registration | 4698/4702 task action, principal and trigger and confirm actual execution | Routine updater | [T1053.005](https://attack.mitre.org/techniques/T1053/005/) |
| 55.8 Registry startup change | 4657 or Sysmon 13 scoped startup value, compare next logon | Approved user startup app | [T1547.001](https://attack.mitre.org/techniques/T1547/001/) |
| 55.9 WMI registration | Sysmon 19/20/21 joined by namespace and object references | Monitoring product installation | [T1546.003](https://attack.mitre.org/techniques/T1546/003/) |
| 55.10 Unexpected library | Sysmon 7 signer, image path and loading process | App side-by-side libraries | [T1574](https://attack.mitre.org/techniques/T1574/) |
| 55.11 Driver loaded | Sysmon 6 path, signer and change record with System service history | Hardware update | — |
| 55.12 Sensitive process access | Sysmon 10 process pair and granted rights with product inventory | Security and diagnostic software | [T1003](https://attack.mitre.org/techniques/T1003/) |
| 55.13 Named pipe activity | Sysmon 17/18 by pipe, process and time, compare remote SMB | Normal IPC within an application | — |
| 55.14 Defender settings | 5007 before/after values with active protection and policy owner | Managed policy change | [T1685](https://attack.mitre.org/techniques/T1685/) |
| 55.15 Antivirus exclusions | 5007 exclusion difference plus current restricted preference review | Approved narrow exception | [T1685](https://attack.mitre.org/techniques/T1685/) |
| 55.16 Firewall disabled | Profile disabled in effective policy plus change records | Network profile switched | [T1686.003](https://attack.mitre.org/techniques/T1686/003/) |
| 55.17 Audit reduction | 4719 category and removed flags plus auditpol verification | Baseline migration | [T1685.001](https://attack.mitre.org/techniques/T1685/001/) |
| 55.18 Log cleared | Security 1102 or System 104 with channel and actor | Approved maintenance and retention events | [T1685.005](https://attack.mitre.org/techniques/T1685/005/) |
| 55.19 Clock altered | 4616 old/new offset, actor and process vs time service | Routine synchronization | — |
| 55.20 Recovery copy removal | Process and backup logs with verified loss of restore points | Retention and storage cleanup | [T1490](https://attack.mitre.org/techniques/T1490/) |
| 55.21 New startup program | Startup folder change or Run value followed by exact image | Approved installation | [T1547.001](https://attack.mitre.org/techniques/T1547/001/) |
| 55.22 Unapproved software | Installer provider, process and inventory delta | Store app update | — |
| 55.23 USB use | 6416 device instance, driver history and scoped file events | Approved peripheral without storage | — |

## 56. Remote activity

[Management requests](../../logging/docs/00-index.md#610-wmi-and-winrm-logging) · [Remote Desktop](../../logging/docs/00-index.md#611-remote-desktop-and-gateway-sessions) · [Firewall](../../logging/docs/00-index.md#613-firewall-decisions-and-changes)

| Case | Evidence to join | Check before escalating | ATT&CK |
|---|---|---|---|
| 56.1 RDP from new host | Gateway identity, 1149, type 10 and LocalSessionManager | Shared administrative gateway | [T1021.001](https://attack.mitre.org/techniques/T1021/001/) |
| 56.2 Unexpected SMB | 4624 type 3 with 5140 and novel client-server pair | File migration | [T1021.002](https://attack.mitre.org/techniques/T1021/002/) |
| 56.3 Administrative share | 5140/5145 share and account, compare client address | Backup, management and patch deployment | [T1021.002](https://attack.mitre.org/techniques/T1021/002/) |
| 56.4 Remote service | Network logon, 4697 subject and 7045 path with destination process | No causal claim from 7045 alone | [T1543.003](https://attack.mitre.org/techniques/T1543/003/) |
| 56.5 Remote WMI | WMI-Activity client, operation, user and remote logon | Authorized inventory | [T1047](https://attack.mitre.org/techniques/T1047/) |
| 56.6 WinRM access | WinRM Operational paired endpoints, account, time | Scheduled administration | [T1021.006](https://attack.mitre.org/techniques/T1021/006/) |
| 56.7 Remote PowerShell | WinRM and 4103/4104 on destination plus session evidence | Authorized endpoint management | [T1021.006](https://attack.mitre.org/techniques/T1021/006/) |
| 56.8 DCOM activity | RPC activity, target provider and matching source account | Routine COM applications | [T1021.003](https://attack.mitre.org/techniques/T1021/003/) |
| 56.9 Remote Registry | Registry change, RemoteRegistry state and network session | Local write close in time | [T1112](https://attack.mitre.org/techniques/T1112/) |
| 56.10 LDAP search | 1644 client, scope, duration, entries visited and identity | Indexing and directory sync | [T1087.002](https://attack.mitre.org/techniques/T1087/002/) |
| 56.11 DNS patterns | Client query diversity, lengths, NXDOMAIN fraction and process, minimum count | CDNs, telemetry and suffix retries | [T1071.004](https://attack.mitre.org/techniques/T1071/004/) |
| 56.12 Outbound connection | Sysmon 3 initiated or WFP 5156, process and rare destination | Update servers and proxies | — |
| 56.13 Many destinations | Distinct target hosts per process and short time with service context | Monitoring or discovery service | [T1046](https://attack.mitre.org/techniques/T1046/) |
| 56.14 Workstation to workstation | First observed administrative traffic between managed clients | Peer support tools | [T1021](https://attack.mitre.org/techniques/T1021/) |
| 56.15 Connections to DCs | Unusual service, source segment and identity compared with normal DC traffic | Normal ticket, LDAP and policy processing | — |
| 56.16 Service user remote session | Service SID or managed account in unexpected remote session type | Approved scheduled remote operation | [T1078.002](https://attack.mitre.org/techniques/T1078/002/) |

## 57. Data access and movement

[Source setup and event interpretation](../../logging/docs/00-index.md#615-ntfs-files-and-network-shares)

| Case | Evidence to join | Check before escalating | ATT&CK |
|---|---|---|---|
| 57.1 Mass reads | Distinct successful file reads per user and path over baseline | Indexing and backup jobs | [T1039](https://attack.mitre.org/techniques/T1039/) |
| 57.2 Mass deletions | 4660 with handle and object records, or Sysmon 26 by process | Retention cleanup | [T1485](https://attack.mitre.org/techniques/T1485/) |
| 57.3 Sensitive folder | 4663 rights and object path, account and actual operation | Approved data processing | [T1005](https://attack.mitre.org/techniques/T1005/) |
| 57.4 Admin share reads | 5145 plus 4663 read for same session and file | Share access check without file use | [T1021.002](https://attack.mitre.org/techniques/T1021/002/) |
| 57.5 Permission changes | 4670 before and after ACL, actor and inherited scope | Migration or owner repair | [T1222.001](https://attack.mitre.org/techniques/T1222/001/) |
| 57.6 Archive creation | Archive tool execution and matching output file growth | Approved backup | [T1560](https://attack.mitre.org/techniques/T1560/) |
| 57.7 Large file transfer | File and flow bytes, time, destination and identity | Event count is not byte count | — |
| 57.8 USB transfer | Successful read and removable write under same identity and process | Device arrival alone insufficient | [T1052.001](https://attack.mitre.org/techniques/T1052/001/) |
| 57.9 Sensitive printing | PrintService 307 with protected queue and actor, limited document metadata | Normal authorized print | — |
| 57.10 Unexpected cloud storage | Proxy, endpoint and cloud object upload to an unapproved service | Managed enterprise sync | [T1567.002](https://attack.mitre.org/techniques/T1567/002/) |
| 57.11 Data staging | Many source paths converging on one new local directory then archive | Build or backup workspace | [T1074.001](https://attack.mitre.org/techniques/T1074/001/) |
| 57.12 Large outbound transfer | Network bytes by host, process and destination linked to preceding access | Sanctioned export | — |
| 57.13 Ransomware-like file changes | Burst of writes, renames and deletes with verified content impact | Bulk conversion or legitimate encryption | [T1486](https://attack.mitre.org/techniques/T1486/) |

## Focused identity checks

For suspected password guessing, test a trial threshold of ten distinct failed requests in ten minutes for one user and verified client. For spraying compare at least five identities and fifteen failed requests from the same verified client in ten minutes. These are lab thresholds only. Reject empty client addresses, count a request once and confirm whether the proxy address represents multiple users. Separate a later successful credential check (1202) from token issuance (1200) and application acceptance.

For suspected NTLM relay or credential reuse compare account, device, target, session protection, expected protocol and source process. NTLM use alone cannot identify the method. For suspected Kerberos abuse compare unusual service diversity, changes in ticket encryption, pre-authentication settings, ticket use and account history. A cache, renewal, referral or another DC can explain missing requests. Treat labels such as Kerberoasting, AS-REP roasting, Golden Ticket, Silver Ticket and Pass-the-Ticket as investigation hypotheses [possible explanations requiring evidence]. Avoid identifying a specific technique from a single 4769 or a missing 4768.

For suspected Golden SAML examine token-signing certificate custody, trusted issuer, changes to claim rules, privileged access and the application's validation record. Compare cloud sign-ins and expected AD FS issuance across all handling nodes. A monitoring gap or an existing session is a plausible alternative. Review configuration and proxy history privately before attributing forgery.

For a change to publication, signing or MFA policy, compare the actor and exact setting in the management audit with the authorized plan. Confirm policy propagation, an affected transaction and the observed result. Keep the detection inactive when essential join fields are absent.

## Sources and next steps

- [ATT&CK scheduled tasks](https://attack.mitre.org/techniques/T1053/005/)
- [ATT&CK defense impairment and event logs](https://attack.mitre.org/tactics/TA0112/)
- [Logon attributes](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4624)
- [Sysmon event definitions](https://learn.microsoft.com/en-us/sysinternals/downloads/sysmon)
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging book](../../logging/docs/00-index.md)

