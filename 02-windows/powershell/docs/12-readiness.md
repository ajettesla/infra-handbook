# 12 · Report audit readiness on each host

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Run the audit readiness script on each authorized lab host. Interpret the report states and verify each audit source separately. Retain only authorized evidence.

## Prerequisites

- One Windows member server or workstation with the reviewed script.
- [Windows lab overview](../../overview/docs/00-index.md) and [11 · Test and protect scripts](11-quality.md).

## Steps

Copy the reviewed script to each authorized lab host or run locally from the checkout. Select DC only for a domain controller and ADFS only for a federation node. The member checks always run. A missing expected service suggests a role mismatch. The script queries the last matching event without exporting messages.

### 1. Run the readiness script

```powershell
$script = '.\02-windows\powershell\scripts\Get-AuditReadiness.ps1'
$report = & $script -Role Member -Hours 24
$report | Format-Table Check, State, EventId, LatestUtc, Detail -AutoSize
```

`Get-AuditReadiness.ps1` queries the last matching event without exporting messages. `-Role Member` runs the member checks. `-Hours 24` limits the query window. `Format-Table` shows the report in a readable format.

### 2. Run role-specific checks

```powershell
# On the corresponding server, select one of these
# $report = & $script -Role DC -Hours 24
# $report = & $script -Role ADFS -Hours 24
$report | Group-Object State | Select-Object Count, Name
```

`-Role DC` runs domain controller checks. `-Role ADFS` runs federation node checks. `Group-Object State` shows the count by state.

### 3. Interpret the report states

| Result | Interpretation and next action |
|---|---|
| Observed | At least one matching event. Compare it with the controlled test and collected copy. |
| Disabled | Inspect channel configuration and effective policy. |
| NoEvents | Repeat a benign action in a short window and compare filters. |
| AccessDenied | Check the reader's rights. Record the gap. |
| ChannelMissing or RoleMissing | Confirm the OS, engine, expected role and installed services. |
| QueryFailed | Inspect Detail and repeat the failed call locally. |

### 4. Compare reader and regular account

Compare the same machine under an approved reader and a regular account. A readable Security log does not prove 4688 command lines, directory SACL coverage, AD FS success and failure coverage or delivery to a collector. Verify each separately using [the investigation workbook](../../labs/docs/19-investigation-workbook.md). Retain only authorized evidence.

## Verify

- The readiness script runs on each authorized lab host.
- Member checks always run.
- Role-specific checks are selected for DC and ADFS.
- The report states are interpreted correctly.
- The same machine is compared under an approved reader and a regular account.
- Each audit source is verified separately.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Script not found | Wrong path or script not copied | Check the script path and permissions |
| Role mismatch | Wrong role selected or missing services | Compare `-Role` with the expected role and installed services |
| State is Disabled | Channel configuration or policy wrong | Inspect channel configuration and effective policy |
| State is NoEvents | No matching events or wrong filters | Repeat a benign action in a short window and compare filters |
| State is AccessDenied | Reader rights insufficient | Check the reader's rights and record the gap |
| State is ChannelMissing or RoleMissing | OS, engine, role or services wrong | Confirm the OS, engine, expected role and installed services |
| State is QueryFailed | Query error or missing detail | Inspect Detail and repeat the failed call locally |

## References

- [Get-WinEvent](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent) · Microsoft
- [Windows Security Event Log](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/events) · Microsoft
- [Investigation Workbook](../../labs/docs/19-investigation-workbook.md)
- [Course index](00-index.md)