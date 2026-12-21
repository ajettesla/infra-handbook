# Scripts and sample configurations

**Reference** · Intermediate · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Use previews to see intended changes. Use read-only checks to verify real state. Only a confirmed write can enable a policy.

## Scripts and configuration

| File | Purpose and limits |
|---|---|
| [Set-LabAuditPolicy.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Set-LabAuditPolicy.ps1) | Preview with `-Plan`, read without switches, or explicitly back up and add selected local audit flags with `-Apply`. Never edits Group Policy or object permissions |
| [Set-LabAdfsAudit.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Set-LabAdfsAudit.ps1) | Preview or add AD FS success and failure audit selections and set the audit level for a farm. Service rights and per-node policy remain separate |
| [Get-IdentityAuditEvidence.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Get-IdentityAuditEvidence.ps1) | Read the newest local record per selected ID. Choose DC, ADFS, Logon, LDAP, NTLM or Member. Does not export message bodies |
| [Export-LabEvent.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Export-LabEvent.ps1) | Export a single matching event to a restricted local folder. See the [capture example](08-delivery.md) |
| [Get-LogonTimeline.ps1](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Get-LogonTimeline.ps1) | Start with one local Security 4624 record number to follow that session |
| [DC query](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/wef-dc.xml) and [AD FS query](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/wef-adfs.xml) | Separate Windows Event Forwarding filters for different server groups. Neither turns on auditing |

| Additional file | Use |
|---|---|
| [Logging CSV](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/windows-logging-matrix.csv) | Filter by machine, intended use, volume, service control and field checks |
| [Sysmon choices](sysmon.md) | Choose either the minimal or broader configuration |
| [Splunk inputs](splunk.md) | Determine which sample has enabled inputs before using one |
| [Logging example tests](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/Test-LoggingExamples.ps1) | PowerShell 7 on Linux with simulated accounts and events. This does not inspect a real AD FS server |
| [Table generator](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/scripts/render-logging-table.py) | Regenerate the event table from the CSV with Python |

## Change boundaries

The audit helper supports `-Plan` to show commands and `-Apply -WhatIf` to preview a write. The AD FS helper uses its default preview without `-Plan`. Follow the [local policy](local-policy.md) and [federation](05-adfs-auditing.md) procedures separately. Neither helper creates an object rule or grants a service right.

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

`Observed` means a matching record exists in that window. `NoEvents` only means the query found none. Neither proves the current policy is correct. Read [original settings and policy choices](01-log-types.md) before applying changes.

---

**Next** · [7.5 · Audit settings by role](14-audit-settings.md)
