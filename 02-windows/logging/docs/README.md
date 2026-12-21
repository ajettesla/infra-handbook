# Windows logging lab

[67-module Windows course map](../../overview/docs/01-course-map.md) · [Source inventory](20-source-inventory.md) · [Sysmon IDs and Defender](../../collection/docs/17-sysmon-and-defender.md) · [Detection cases](../../detections/docs/01-catalogue.md) · [Sequence tests](../../detections/docs/02-event-sequences.md)

Choose the **event you want to see**. Go to the computer that makes that decision, enable its policy, perform one new action and find the record there. Then check the collector. The examples target Windows Server 2022, Windows PowerShell 5.1 and an isolated lab. The policy names in the commands are English.

[Interpret 74 event IDs](21-event-catalogue.md) · **[Search the event and settings table](19-logging-matrix.md)** or [open the CSV](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/windows-logging-matrix.csv) for filtering by host, audit choice, event, test or collection type.

## Find a missing event

| I want evidence of | Where to look first | What must be configured | Next exercise |
|---|---|---|---|
| A domain user is created, disabled or locked | Writing domain controller (DC) → Security → 4720, 4725, 4740 | User Account Management, success | [Create a disabled test account](02-domain-controller.md) |
| A user joins or leaves a security group | DC → Security → 4728/4729 global, 4732/4733 domain local, 4756/4757 universal | Security Group Management, success | [Test one membership change](02-domain-controller.md) |
| An AD attribute changes | Writing DC → Security → 5136 | Directory Service Changes, success **and** a matching audit rule on the object | [Change one description](03-directory-objects.md) |
| An account exercises a right on an AD object | DC → Security → 4662 | Directory Service Access **and** an audit rule matching the operation and outcome | [Inspect the right and object](03-directory-objects.md) |
| AD FS checks fresh credentials | Federation node → Security → 1202/1203 | Service right, Application Generated, AD FS event selections and audit level | [Enable all four controls](05-adfs-auditing.md) |
| AD FS issues a token or fails to issue one | Federation node → Security → 1200/1201 | Same controls, then a request reaching token issuance | [Compare with AD FS/Admin](05-adfs-auditing.md) |
| Kerberos issues a ticket, NTLM validates credentials, a server accepts a logon | DC 4768/4769, account authority 4776, receiving machine 4624/4625 | Different Account Logon and Logon/Logoff policies | [Trace the same request](06-authentication.md) |
| An application uses NTLM or an insecure LDAP bind | DC NTLM/Operational 8004 or Directory Service 2889 | Additional NTLM audit options or temporary LDAP diagnostics | [NTLM](06-authentication.md) and [LDAP](10-ntds-ldap.md) |
| A process runs, a key changes, a script executes or a WMI call fails | Executing host → Security 4688/4657, PowerShell 4104 or WMI Activity 5858 | Each has a separate control. Command-line capture is an extra setting | [PowerShell](07-more-sources.md), [Registry](16-registry-files.md), [WMI](13-remote-access.md) |
| A CA issues a certificate, DNS changes or DHCP leases an address | CA Security 4887, DNS Audit 515 or DHCP audit text | Role-specific settings, filters and file readers | [AD CS](12-certificates.md), [DNS and DHCP](17-dns-dhcp.md) |
| The source has an event but the monitoring system does not | Source → Windows Event Collector → monitoring platform | Channel permissions, subscription query, transport and field mapping | [Validate delivery](08-delivery.md) |

## First five minutes

Open **Windows PowerShell as administrator** on the machine under study. Start at the root of your handbook checkout. These commands read state only. You can also run the native commands without the repository.

```powershell
hostname.exe
Get-Date -Format o
Get-WinEvent -ListLog Security | Select-Object LogName,IsEnabled,RecordCount,LogMode,MaximumSizeInBytes
auditpol.exe /list /subcategory:* /v
auditpol.exe /get /category:*
$tools = '.\02-windows\logging\scripts'
& "$tools\Set-LabAuditPolicy.ps1" -Area DCChanges -Plan
& "$tools\Set-LabAuditPolicy.ps1" -Area Federation -Plan
```

The last two commands **print** the proposed actions. They do not check a remote server. On a DC run the first pair below. On an AD FS node use the second pair instead. A member server without either role can start with `-Area Logon` and `-Role Logon`.

```powershell
# DC01
& "$tools\Set-LabAuditPolicy.ps1" -Area DCChanges
& "$tools\Get-IdentityAuditEvidence.ps1" -Role DC -Since (Get-Date).AddMinutes(-15)
```

```powershell
# ADFS01
& "$tools\Set-LabAuditPolicy.ps1" -Area Federation
& "$tools\Get-IdentityAuditEvidence.ps1" -Role ADFS -Since (Get-Date).AddMinutes(-15)
```

`Observed` means a matching record exists in that window. `NoEvents` only means the query found none. Neither proves the current policy is correct. Read [log types and effective settings](01-log-types.md) before applying changes.

## Scripts and configuration

| File | Purpose and limits |
|---|---|
| [Set-LabAuditPolicy.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Set-LabAuditPolicy.ps1) | Preview with `-Plan`, read without switches, or explicitly back up and add selected local audit flags with `-Apply`. Never edits Group Policy or object permissions |
| [Set-LabAdfsAudit.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Set-LabAdfsAudit.ps1) | Preview or add AD FS success and failure audit selections and set the audit level for a farm. Service rights and per-node policy remain separate |
| [Get-IdentityAuditEvidence.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Get-IdentityAuditEvidence.ps1) | Read the newest local record per selected ID. Choose DC, ADFS, Logon, LDAP, NTLM or Member. Does not export message bodies |
| [Export-LabEvent.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Export-LabEvent.ps1) | Export a single matching event to a restricted local folder. See the [capture example](08-delivery.md) |
| [Get-LogonTimeline.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Get-LogonTimeline.ps1) | Start with one local Security 4624 record number to follow that session |
| [DC query](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/wef-dc.xml) and [AD FS query](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/wef-adfs.xml) | Separate Windows Event Forwarding filters for different server groups. Neither turns on auditing |

## Course map for Part 18

| Topic | Practice |
|---|---|
| 66–67. From configuration to record | [Compare tools and settings](01-log-types.md), then [follow one record](08-delivery.md) |
| 1. Active Directory | [Accounts](02-domain-controller.md), [object rules](03-directory-objects.md), [scope and replication](09-directory-scope.md), [NTDS registry and LDAP](10-ntds-ldap.md) |
| 2–3. Federation and certificates | [AD FS and proxy](05-adfs-auditing.md), [certificate authority and clients](12-certificates.md) |
| 4–5. NTLM and Kerberos | [Compare hosts](06-authentication.md), [KDC, Netlogon, Group Policy and TLS traces](11-auth-traces.md) |
| 6–9. Endpoint monitoring | [WMI](13-remote-access.md), [PowerShell and Sysmon](07-more-sources.md), [Registry, file and share auditing](16-registry-files.md) |
| 10–12. Network and access | [DNS and DHCP](17-dns-dhcp.md), [RDP, gateways, NPS, VPN and firewall](13-remote-access.md) |
| 13. Services and applications | [Process, services and task history](07-more-sources.md), [other Windows roles](18-server-sources.md) |
| 14–15. Delivery and audit inventory | [WEF, Bindplane, Splunk, Google SecOps](08-delivery.md), [master table](19-logging-matrix.md) |

## Continue learning

- [Understand Event Viewer, audit policy and EVTX export](04-event-logs.md).
- [Look up additional subcategories and event families](14-audit-settings.md).
- [Read named XML fields and follow one session](15-event-xml.md).
- [Set up Sysmon and forwarding](../../collection/docs/16-sysmon-and-forwarding.md).
- [Return to Windows](../../overview/docs/00-index.md).

The repository tests PowerShell syntax, policy previews, simulated AD FS settings, query filters and local Windows log reads. A real DC, federation application, farm and collector are required to prove end-to-end delivery. Keep a separate result for each server.

