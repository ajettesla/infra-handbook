# Windows Detection Engineering: Complete Guide

**Chapter 20 — Detection engineering**

[← 19 Host and domain protection](../../security/docs/security-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [21 Investigation and forensics →](../../forensics/docs/forensics-complete.md)

> **Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

This chapter provides a complete guide to Windows detection engineering, from understanding the detection catalogue to testing event sequences offline. Learn how to follow one event to the collector, then test three related event sequences offline. A SIEM [system that collects and searches security events] can only check the fields it receives.

Before writing rules, complete [19.12 baseline and verification](../../security/docs/baseline-validation.md) to distinguish configured policy, running controls, actual events and collector receipt.

## 1. Detection Catalogue

### 53. Accounts and Authentication

| Detection case | Event IDs to check | What it proves |
|---|---|---|
| Multiple failed logons for one user | 4625, 4672, 4624 (failure) | Possible password brute-force or misuse |
| Failures across distinct users from one address | 4624, 4625, 4688 | Possible credential stuffing or compromised machine |
| Legitimate sign-in pattern | 4624 (success), 4688 (process creation) | Normal sign-in with expected process |

### 54. Directory and Trust Changes

| Detection case | Event IDs to check | What it proves |
|---|---|---|
| AD object created | 5136, 4662, 4663 | New user, group or computer object |
| AD object deleted | 5136 with deletion, 4660, 4661 | Removed directory object |
| Trust relationship changed | 4668, 4672, 4717 | Domain trust modification |

### 55. Endpoint Changes

| Detection case | Event IDs to check | What it proves |
|---|---|---|
| Legitimate software installation | 4688 (signed image), 4663 (file write), 1116 (defender) | Approved application installation |
| Process parent-child relationship | 4688, Sysmon 1, 2 | Legitimate update chain or suspicious chain |
| Defender detection event | 5007 (config change), 1116 (detection), 1117 (action) | Antivirus detection and action |

### 56. Network and Remote Access

| Detection case | Event IDs to check | What it proves |
|---|---|---|
| Remote session records | 4624 with LogonType 3, 5156/5157 (firewall) | Remote interactive or network logon |
| Sequence of remote events | 4624 (multiple types), 5156, 5158 | Same session across multiple hosts |

### 57. Data Access and Movement

| Detection case | Event IDs to check | What it proves |
|---|---|---|
| Share check without read | 5156, 5158, 4663 | Client queried share metadata |
| File read event | 4663, 4656, 4658 | Actual file data read |
| Evidence of data transfer | 5156, 5158, network connection events | Data likely moved off system |

### 58. Multi-Event Detections

| Detection case | Event sequence | What it proves |
|---|---|---|
| Chain of three events | 4624 → 4688 → 4656 | User signed in, created process, accessed file |
| One rejected match for each chain | Same as above but with denied access | Legitimate action vs. suspicious chain |

## 2. Follow One Event to the Collector

**Do not write a correlation rule until source and collection are proven.**

```mermaid
flowchart TD
    A["Generate controlled lab action"] --> B{"Expected source event?"}
    B -->|No| C["Review provider and audit policy"]
    B -->|Yes| D{"Raw record received?"}
    D -->|No| E["Review forwarding, filter and queue"]
    D -->|Yes| F{"Fields parsed correctly?"}
    F -->|No| G["Fix parser and schema"]
    F -->|Yes| H["Build detection using stable fields"]
    H --> I["Positive and negative sequence tests"]
```

### Prove Delivery from Source to Detection

1. Source machine: Enable the required audit category and verify event 4624 appears in Security log.
2. Forwarding: Configure Windows Event Forwarding (WEF) or a custom collector subscription.
3. Collector: Verify the event appears in the SIEM/collector with expected fields (Actor, Target, Session, Product).
4. Parse: Use `ConvertFrom-AuditXml` to extract named fields from the event XML.
5. Negative test: Verify that a deliberately missing event (e.g., 4688 without 4624) is not flagged.

```powershell
# Source: Enable audit and verify
auditpol.exe /set /subcategory:"Logon/Logoff" /success:enable
Get-WinEvent -LogName Security -FilterHashtable @{Id=4624; StartTime=(Get-Date).AddHours(-1)} | Select-Object TimeCreated, Id, RecordId

# Forward: Check subscription health
wevtutil es | Select-Object Name, State, SubscriptionType, EventSource

# Collector: Parse the event
$filter = @{LogName='Security'; ProviderName='Microsoft-Windows-Security-Auditing'; Id=4624}
$event = @(Get-WinEvent -FilterHashtable $filter -MaxEvents 1) | ForEach-Object { ConvertFrom-AuditXml -Document $_.ToXml() }
$event.Actor, $event.Target, $event.Session
```

### Test Three Related Event Sequences Offline

```powershell
# Load three events from a single machine's Security log
$since = (Get-Date).AddHours(-24)
$filter = @{LogName='Security'; StartTime=$since}
$events = @(Get-WinEvent -FilterHashtable $filter -MaxEvents 100)

# Look for the sequence: sign-in → process creation → file access
$signIn = $events | Where-Object { $_.Id -eq 4624 }
$process = $events | Where-Object { $_.Id -eq 4688 }
$fileAccess = $events | Where-Object { $_.Id -eq 4663 }

Write-Host "Sign-in events: $($signIn.Count)"
Write-Host "Process creation events: $($process.Count)"
Write-Host "File access events: $($fileAccess.Count)"

# Verify temporal ordering
if ($signIn.Count -gt 0 -and $process.Count -gt 0) {
    $firstSignIn = $signIn | Sort-Object TimeCreated | Select-Object -First 1
    $firstProcess = $process | Where-Object { $_.TimeCreated -ge $firstSignIn.TimeCreated } | Sort-Object TimeCreated | Select-Object -First 1
    Write-Host "First sign-in at: $($firstSignIn.TimeCreated)"
    Write-Host "First process after sign-in at: $($firstProcess.TimeCreated)"
}
```

## 3. Sequence Tests

### 58. Multi-Event Detections

Run three offline examples and explain one rejected match for each chain.

```powershell
# Example chain: 4624 → 4688 → 4656 (sign-in → process → registry change)
$since = (Get-Date).AddHours(-1)
$filter = @{LogName='Security'; StartTime=$since}
$events = @(Get-WinEvent -FilterHashtable $filter)

# Step 1: Find a 4624 event
$signIn = $events | Where-Object { $_.Id -eq 4624 } | Select-Object -First 1
if (-not $signIn) { throw 'No 4624 event found' }

# Step 2: Find a 4688 event within 5 minutes after the sign-in
$process = $events | Where-Object { 
    $_.TimeCreated -ge $signIn.TimeCreated -and $_.TimeCreated -le $signIn.TimeCreated.AddMinutes(5) -and $_.Id -eq 4688
} | Select-Object -First 1
if (-not $process) { throw 'No 4688 event found within 5 minutes' }

# Step 3: Find a 4656 event within 5 minutes after the process creation
$registryChange = $events | Where-Object {
    $_.TimeCreated -ge $process.TimeCreated -and $_.TimeCreated -le $process.TimeCreated.AddMinutes(5) -and $_.Id -eq 4656
} | Select-Object -First 1
if (-not $registryChange) { throw 'No 4656 event found within 5 minutes' }

Write-Host "Complete chain found:"
Write-Host "  Sign-in: $($signIn.TimeCreated) by $($signIn.Actor)"
Write-Host "  Process: $($process.TimeCreated) by $($process.SubjectUserName)"
Write-Host "  Registry change: $($registryChange.TimeCreated) with $($registryChange.Details)"
```

### Rejected Match Example

Explain why one chain was rejected: perhaps the events were from different users, the time gap was too large, or the process was signed by a different account.

## 3. Windows Detection Catalogue: Investigation Ideas

**94 investigation ideas** for modules 53–57. Each row is a starting point to test. The ATT&CK column describes a possible behavior when the supporting evidence exists. A dash means the observation alone is too general to justify a specific mapping. IDs refer to Security unless the source is named. Verify the provider and [enable the controls](../../logging/docs/logging.md#72-windows-logging-settings-by-event-id) before counting events.

1. Define the expected decision, source role, account, group or object and time window. Keep event time and arrival time separately. Validate real fields against [XML and parsed data](../../logging/docs/logging.md#56-prove-delivery-from-source-to-detection).
2. Start with one expected positive, one permitted near miss, a duplicate copy, a missing join key and a late event. Test historical or invented records for disruptive actions. A source with no required audit coverage is unknown.
3. Compare against peers by role. Record sample size, threshold, reason, test period, expected exceptions and review date. Run without automated response until false positives and missing evidence are understood.
4. For an alert preserve original records and collect independent evidence before attributing a change to a user. Record what was observed, alternative explanations, unresolved questions and the next approved action. See [tested event chains](#3-sequence-tests) and [the evidence guide](../../forensics/docs/forensics-complete.md).

## 53. Accounts and authentication

[Source setup and event interpretation](../../authentication/docs/authentication-complete.md)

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

[Source setup and event interpretation](../../logging/docs/logging.md#64-ad-scope-and-replication)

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

[Source setup and event interpretation](../../collection/docs/collection-complete.md)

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

[Management requests](../../logging/docs/logging.md#610-wmi-and-winrm-logging) · [Remote Desktop](../../logging/docs/logging.md#611-remote-desktop-and-gateway-sessions) · [Firewall](../../logging/docs/logging.md#613-firewall-decisions-and-changes)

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
| 56.11 DNS patterns | Client query diversity, lengths, NXDOMAIN fraction and process, minimum count | CDNs, telemetry and suffix retries | [T1071.004](https://attack.mitre.org/techniques/T1071.004/) |
| 56.12 Outbound connection | Sysmon 3 initiated or WFP 5156, process and rare destination | Update servers and proxies | — |
| 56.13 Many destinations | Distinct target hosts per process and short time with service context | Monitoring or discovery service | [T1046](https://attack.mitre.org/techniques/T1046/) |
| 56.14 Workstation to workstation | First observed administrative traffic between managed clients | Peer support tools | [T1021](https://attack.mitre.org/techniques/T1021/) |
| 56.15 Connections to DCs | Unusual service, source segment and identity compared with normal DC traffic | Normal ticket, LDAP and policy processing | — |
| 56.16 Service user remote session | Service SID or managed account in unexpected remote session type | Approved scheduled remote operation | [T1078.002](https://attack.mitre.org/techniques/T1078/002/) |

## 57. Data access and movement

[Source setup and event interpretation](../../logging/docs/logging.md#615-ntfs-files-and-network-shares)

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

## Test the joins before writing a multi-event alert

An event sequence is useful only when the identifiers describe the same action. This lab separates a matching sequence from proof of intent. All three examples use invented records. They run without domain access or tenant credentials.

```bash
python 02-windows/detections/scripts/check-sequences.py
```

The [offline exercise](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/detections/scripts/check-sequences.py) runs 43 checks including positive examples, missing stages, wrong identifiers, out-of-order timestamps and a ten-minute boundary. It accepts one already selected candidate chain at a time. It does not search arbitrary streams. Use the repository root with Python 3.10 or later.

### 1. New account, privileged membership and logon

| Step | Source and required fields | Check |
|---|---|---|
| 4720 | Writing DC, TargetSid | Preserve SubjectUserSid separately as the creator |
| 4728 | DC, MemberSid equals created TargetSid. TargetSid identifies the group | Compare group SID to a controlled list. For different group scopes use 4732/4756 |
| 4624 | Destination, TargetUserSid equals member, retain TargetLogonId | Check host, boot period, session type and success |
| 4672 | Same destination, SubjectUserSid and SubjectLogonId | Indicates assigned privileges. Confirm which privileges matter |
| 4688 | Same host and relevant session, creator or applicable target context | Inspect event version and process identity. A child can run under a different identity |

The test uses a fictitious group named `pilot-group`. Do not put a real test user into an administrative group. The [disabled user exercise](../../logging/docs/logging.md#62-ad-accounts-computers-and-groups) exercises provisioning and membership only. Its lack of a later logon is expected. In a production design allow authenticated event ordering, account for clock uncertainty and require a populated session on the same destination. Compare approval, owner and first observed session before escalating.

### 2. Remote administration

Begin with a type 3 logon and 5140 on the destination. Require the same user SID, host and logon ID. Inspect share and client address. Compare a System 7045 service registration with the installed image and Sysmon 1. Join Sysmon 3 by **ProcessGuid and host**. Check quoting, environment expansion, file identity and service wrapper when matching an image.

Expected offline outcome is **review only**. A 7045 record lacks a dependable link to this particular incoming session. An unrelated installer can run concurrently. Look for Security 4697 with an applicable subject logon, source-side management history, service path and signed deployment record. Sysmon 3 is not enabled by the minimal shell sample. A missing network stage says nothing until coverage is verified.

### 3. Certificate change to later authentication

Compare 5136 on the exact template with its publication and load history. Resolve template DN, OID [object identifier] or internal name to one versioned inventory. Join 4886 and 4887 by issuing CA and request number. The same number can occur on two CAs. Use the CA database to supply the issued serial and actual subject when the event lacks them.

For 4768 confirm successful certificate-based authentication and populated certificate fields. Compare issuer and normalized serial or the same certificate fingerprint. Account for enrollment on behalf of another user. The fixture's `owner` is an already resolved identity. A matching template name and a nearby timestamp do not prove that the change enabled that sign-in. Review [issuance and strong mapping](../../certificates/docs/certificates-complete.md).

## Move one signal between languages

Use one **successful addition to a global security group** as the first stage. These are candidate queries for specific schemas. They deliberately omit a real privileged group list. Confirm provider, 4728, group SID, member SID, actor, host and time in a real record. Check the field name and casing in the installed parser first. One matching addition and one 4729 removal make a safe positive and negative test.

### Splunk SPL

```spl
index=winlab earliest=-30m EventCode=4728
| where isnotnull(TargetSid) AND isnotnull(MemberSid)
| table _time Computer SubjectUserSid TargetSid MemberSid
```

This requires named field extraction. If renderXml preserves only raw values, first compare [the raw event](../../logging/docs/logging.md#56-prove-delivery-from-source-to-detection). Add a managed lookup keyed by the group SID before treating it as a privileged change.

### Microsoft Sentinel KQL

```kusto
SecurityEvent
| where TimeGenerated >= ago(30m) and EventID == 4728
| where isnotempty(MemberSid) and isnotempty(TargetSid)
| project TimeGenerated, Computer, SubjectUserSid, TargetSid, MemberSid
```

SecurityEvent and Defender DeviceEvents have different schemas. Check whether the connector uses WindowsEvent with EventData fields instead.

### CrowdStrike LogScale CQL

```text
EventID=4728
| TargetSid=* MemberSid=*
| groupBy([Computer, TargetSid, MemberSid, SubjectUserSid], function=count())
```

This assumes the input parser extracted these names. Inspect the original events before grouping. A group count alone no longer carries the original sequence.

### Google SecOps YARA-L 2.0

```yaral
rule Lab_Windows_Global_Group_Addition {
  meta:
    author = "Infra handbook"
    description = "Identify the 4728 stage for a lab field check"
    severity = "LOW"
  events:
    $e.metadata.log_type = "WINEVTLOG"
    $e.metadata.product_event_type = "4728"
  condition:
    $e
}
```

Use Test Rule over a bounded lab time. Inspect the mapped group, member and actor separately before adding variables. The rule above tests only the ID and log type. A full chain may require staged searches, reference lists or a query engine that supports the required joins. Never collapse unrelated machine-local logon numbers into one global key.

### Sigma

```yaml
title: Lab global security group member added
status: test
description: Observe one addition before applying the managed group SID list.
logsource:
  product: windows
  service: security
detection:
  selection:
    EventID: 4728
  condition: selection
falsepositives:
  - Approved membership administration
level: low
```

Translate for the destination backend and verify provider and field mappings after conversion. A Sigma selection describes a portable filter. The backend determines execution and correlation support.

### Elastic EQL and ES|QL

For Elastic Common Schema with raw Windows fields use the following starting searches. Confirm event.code is a string and host.name refers to the source.

```text
any where event.code == "4728" and winlog.channel == "Security"
```

```text
FROM logs-*
| WHERE event.code == "4728" AND winlog.channel == "Security"
| KEEP @timestamp, host.name, winlog.event_data.TargetSid, winlog.event_data.MemberSid
| SORT @timestamp ASC
```

## Acceptance record

For each query save engine and schema version, exact inputs, observed count, negative control, missing keys, duplicate behavior and action. Compare the **same** source record in each backend. Keep the exercise in test mode until it can distinguish a group member from the group itself. The Python test validates the join design only. It cannot compile platform rules or prove tenant coverage.

## Sources and Next Steps

- [Detection cases catalogue](#3-windows-detection-catalogue-investigation-ideas) · [Windows course map](../../overview/docs/overview-complete.md#windows-course-map) · [Windows logging book](../../logging/docs/logging.md]
- [ATT&CK scheduled tasks](https://attack.mitre.org/techniques/T1053/005/)
- [ATT&CK defense impairment and event logs](https://attack.mitre.org/tactics/TA0112/)
- [Logon attributes](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4624)
- [Sysmon event definitions](https://learn.microsoft.com/en-us/sysinternals/downloads/sysmon)
- [Google SecOps YARA-L examples](https://docs.cloud.google.com/chronicle/docs/yara-l/yara-l-2-0-examples)
- [LogScale query syntax](https://library.humio.com/data-analysis/syntax.html)
- [Sigma rule structure](https://sigmahq.io/docs/basics/rules.html)
- [Elastic EQL syntax](https://www.elastic.co/docs/reference/query-languages/eql/eql-syntax)
- [Microsoft SecurityEvent columns](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/queries/securityevent)
- [4768 certificate information](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4768)

---

*This chapter consolidates detection catalogue, event sequence testing, investigation ideas, and multi-platform query examples into one complete guide for detection engineers and investigators.*

---

## Detection quality: retention, delayed records and test design

A detection is a hypothesis about observable data, not a proof of intent. Document provider, channel, event version, role, required policy/SACL, query, expected positive and near miss, grouping keys, time window, ingestion delay, evidence retention and action owner. Record which fields might be absent on older versions.

| Case | Correct join boundary | Negative test |
|---|---|---|
| Sign-in to process | same host/boot and matching logon ID where available | nearby process under different logon ID |
| Task creation to action | exact path/name and instance/activity when present | unrelated run of same name on different host |
| Kerberos to file access | client, service/SPN as available, times, role/context | cached ticket or denied share access |
| Log archive / collection gap | source host/channel/record ID with log-reset boundary and source vs arrival time | overlapping snapshots or delayed delivery |
| Connection to process | same host, PID plus process start/time | reused PID after process exit |

Test duplicate records, out-of-order arrival, missing fields, time skew, version differences and host restart. A missing event can mean no operation, no audit, retention loss, filter, transport or parsing. A deny can be success for a security control. Retain raw XML and original source timestamp alongside parsed fields, not just the rendered message. Use [log lifecycle](../../logging/docs/log-lifecycle.md) to check retention window and [collection](../../collection/docs/collection-complete.md) for transport proof.

**Automation acceptance:** select one benign marker and one near miss, record query output and expected row count, test synthetic missing field and duplicate, compare source and collector. Document whether detection fires exactly as intended; do not mark tested based only on syntactic rule import.
