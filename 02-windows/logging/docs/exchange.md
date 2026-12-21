# Exchange Server audit and transport logs

**How-to** · Advanced · Exchange Server on premises  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Mailbox use, administrative updates and mail transport produce different evidence. Select one test at a time.

## Prerequisites

Use a supported on-premises Exchange lab and an isolated test mailbox. Replace server and connector examples with approved lab identities.

Start with read access. Keep the service settings and any exports private. Only run optional changes in an isolated practice environment.

## Steps

Use Exchange Management Shell on a supported on-premises installation with the appropriate management role. Microsoft 365 uses different audit controls. Administrator commands, mailbox actions and SMTP conversations have different stores. Check the installed cmdlets and saved state before applying anything.

```powershell
$mb = 'audit-test@lab.example'
$rc = 'EX01\LabReceive'
Get-AdminAuditLogConfig | Format-List AdminAuditLogEnabled,AdminAuditLogCmdlets,AdminAuditLogParameters,AdminAuditLogAgeLimit
Get-Mailbox $mb | Format-List AuditEnabled,AuditOwner,AuditAdmin,AuditDelegate,AuditLogAgeLimit
Get-ReceiveConnector -Identity $rc | Format-List Identity,ProtocolLoggingLevel
Get-TransportService EX01 | Format-List *ProtocolLog*
Get-FrontEndTransportService EX01 | Format-List *ProtocolLog*
```

| Source | Explicit lab setting when approved | Validation |
|---|---|---|
| Organization admin audit | `Set-AdminAuditLogConfig -AdminAuditLogEnabled $true`. Check cmdlet and parameter filters first. This is organization-wide | Allow settings to propagate. Search `Search-AdminAuditLog -StartDate (Get-Date).AddDays(-1) -EndDate (Get-Date)` after an approved matching change. Ordinary Get commands generally do not appear |
| Test mailbox | `Set-Mailbox -Identity $mb -AuditEnabled $true`. Examine logged actions for owner, delegate and admin separately | Perform one permitted action included for that logon type. Review `Search-MailboxAuditLog -Identity $mb -LogonTypes Admin,Delegate -ShowDetails -StartDate (Get-Date).AddDays(-1) -EndDate (Get-Date)`. Owner actions require the corresponding search and configuration |
| SMTP protocol | `Set-ReceiveConnector -Identity $rc -ProtocolLoggingLevel Verbose` only on an isolated named connector. Inspect `Get-SendConnector` and the equivalent `Set-SendConnector` for outgoing traffic | Send one approved internal test message through the selected connector. Find its receive or send file under the actual front-end or transport path. Compare session, endpoint, SMTP reply and time against message tracking |

Check retention and file sizes per transport service. Use restricted file inputs for protocol logs and the product's audit search/export for mailbox and admin actions. Do not infer mailbox access from a successful SMTP transaction. Restore connector verbosity and any approved lab changes from the saved configuration, preserving required organization settings.

## What you should see

For a selected administrative change, compare cmdlet, target and time. For a connector test, compare the SMTP session and connector with the mail-flow record.

## If it goes wrong

Check role rights, excluded operations, service, transport layer, configured path and retention. Do not assume cloud audit searches use the same tools.

## Restore and verify

Restore the recorded mailbox audit flag and connector level for the selected trial. Verify normal mail flow. Review organization-wide settings with the owner first.

## References

- [Connect Sync operations](https://learn.microsoft.com/en-us/entra/identity/hybrid/connect/how-to-connect-sync-service-manager-ui-operations), [Exchange mailbox auditing](https://learn.microsoft.com/en-us/exchange/policy-and-compliance/mailbox-audit-logging/enable-or-disable), [admin auditing](https://learn.microsoft.com/en-us/exchange/policy-and-compliance/admin-audit-logging/admin-audit-logging), [SMTP protocol logging](https://learn.microsoft.com/en-us/exchange/mail-flow/connectors/configure-protocol-logging)

---

**Next** · [6.34 · SQL Server audit and diagnostic files](sql-server.md)
