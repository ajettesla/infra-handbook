# 12 · Report audit readiness on each host

> **Draft lab** · Windows 11 or Server 2022 · Run from the checkout root · Live test pending

Copy the reviewed script to each authorized lab host or run locally from the checkout. Select DC only for a domain controller and ADFS only for a federation node. The member checks always run. A missing expected service suggests a role mismatch. The script queries the last matching event without exporting messages.

## Lab

```powershell
$script = '.\02-windows\powershell\scripts\Get-AuditReadiness.ps1'
$report = & $script -Role Member -Hours 24
$report | Format-Table Check,State,EventId,LatestUtc,Detail -AutoSize
# On the corresponding server, select one of these
# $report = & $script -Role DC -Hours 24
# $report = & $script -Role ADFS -Hours 24
$report | Group-Object State | Select-Object Count,Name
```

## Read the result and recover

| Result | Interpretation and next action |
|---|---|
| Observed | At least one matching event. Compare it with the controlled test and collected copy. |
| Disabled | Inspect channel configuration and effective policy. |
| NoEvents | Repeat a benign action in a short window and compare filters. |
| AccessDenied | Check the reader's rights. Record the gap. |
| ChannelMissing or RoleMissing | Confirm the OS, engine, expected role and installed services. |
| QueryFailed | Inspect Detail and repeat the failed call locally. |

Compare the same machine under an approved reader and a regular account. A readable Security log does not prove 4688 command lines, directory SACL coverage, AD FS success and failure coverage or delivery to a collector. Verify each separately using [the investigation workbook](../../labs/docs/19-investigation-workbook.md). Retain only authorized evidence.

## Reference

[Technical documentation](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent)

[Course index](00-index.md) · [11 · Test and protect scripts](11-quality.md)
