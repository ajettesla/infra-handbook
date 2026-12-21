# Identify the log and the setting that creates it

A channel [named destination in Windows Event Log] can be enabled and empty. A provider [component that writes events] may be installed but waiting for a policy, an audit rule or a particular operation. A collector only sees records that were written and selected. Check those decisions separately.

## Recognize the source in Event Viewer

Run `eventvwr.msc` on the source. Select a record, open **Details → XML View**, and record Computer, Channel, Provider Name, EventID, Version, TimeCreated and EventRecordID. An ID can be reused by unrelated providers. An event's information, warning or error level does not tell you whether access was granted.

| Source | Typical starting state on a new installation | Manual work or verification | Example |
|---|---|---|---|
| Windows Logs → System | Usually active | Check provider and service state | Service Control Manager 7045, service installed |
| Application | Usually active | The application must actually report to it | Application Error 1000 on an applicable crash |
| Security | Normally active. Audit subcategories vary with role, build and policy | Check effective success and failure choices. Some objects and applications require more | Windows auditing 4624, AD FS Auditing 1200 |
| Setup | Available for setup and servicing activity | Correlate with feature and update history | Role installation or servicing problem |
| Forwarded Events | A destination can exist before a subscription does | Configure collector, permitted sources, filter and delivery | Copy of a DC event |
| Directory Service, DFS Replication, DNS Server | Available with the associated services | Inspect each service's own configuration | NTDS diagnostics and SYSVOL replication health |
| Applications and Services Logs → Admin or Operational | Some active by default, others disabled or absent | Discover the installed internal name and state, then check feature settings | AD FS/Admin, TaskScheduler/Operational |
| Analytic and Debug | Often hidden or disabled | View → Show Analytic and Debug Logs. Enable briefly for one approved reproduction | WMI trace, AD FS debug, DNS analytical |
| Text files and traces | Application-specific | Use a file or trace reader with appropriate access and rotation handling | DHCP audit text, IIS W3C files, ETL traces and PowerShell transcripts |

EVTX stores Windows event records. ETL [Event Trace Log] stores trace data. An XML rendering is a view of a record. It can carry different fields from the displayed message. Do not tail binary EVTX or ETL files as plain text.

## Trace one component with ETW

ETW [Event Tracing for Windows] lets a provider publish activity to an active trace session. A controller selects the provider, event level, filters and destination. A reader decodes the resulting events using the provider's definitions. An enabled trace can write a short-lived ETL file even when no related event appears in Security.

```powershell
logman.exe query -ets
logman.exe query providers | Select-String 'WMI-Activity|DNS|ADFS'
Get-WinEvent -ListProvider '*WMI-Activity*' | Select-Object Name,LogLinks
Get-WinEvent -ListLog '*WMI-Activity*' -Force | Select-Object LogName,IsEnabled,LogFilePath
```

The first command lists current trace sessions. The second lists matching installed providers. A registered provider is not evidence of a running session. For an end-to-end example use the [WMI Trace exercise](13-remote-access.md) or the [DNS analytical ETL exercise](17-dns-dhcp.md). Note the session owner and current state, agree on a time limit, reproduce once and stop only your own capture. Read a closed ETL using `Get-WinEvent -Path $trace -Oldest` with the saved path. Check the time range, any lost-event indicators and resulting size. Empty output can mean missing provider metadata, an over-selective filter or a different machine.

## Capture the starting state

Use elevated Windows PowerShell 5.1 on a dedicated lab machine. Run the examples from the checkout root in the same session. Save evidence in a private directory restricted to the operator and authorized administrators. Review the access list before putting reports there.

```powershell
$tools = '.\02-windows\logging\scripts'
$out = Join-Path $HOME ("AuditLab-" + $env:COMPUTERNAME + '-' + (Get-Date -Format yyyyMMdd-HHmmss))
New-Item -ItemType Directory -Path $out -ErrorAction Stop | Out-Null
Get-Acl -LiteralPath $out | Format-List Owner,AccessToString
whoami.exe /user
Get-CimInstance Win32_OperatingSystem | Select-Object Caption,Version,BuildNumber
Get-Date -Format o
w32tm.exe /query /status
```

```powershell
auditpol.exe /backup "/file:$out\before.csv"
if ($LASTEXITCODE -ne 0) { throw 'Audit policy backup failed' }
auditpol.exe /get /category:* /r | Out-File "$out\effective-before.csv" -Encoding utf8
gpresult.exe /scope computer /h "$out\computer.html"
Get-WinEvent -ListLog * -Force -ErrorAction Continue |
    Select-Object LogName,LogType,IsEnabled,RecordCount,LogMode,MaximumSizeInBytes,LogFilePath |
    Export-Csv "$out\channels.csv" -NoTypeInformation -Encoding UTF8
wevtutil.exe gl Security
wevtutil.exe gli Security
```

`gl` shows configuration. `gli` shows log information. An inaccessible log is a permissions issue until checked by an authorized reader. The policy backup excludes service settings, user rights, individual object audit rules and channel settings. Keep those separately in the relevant exercise.

## Choose the configuration method

**Domain-managed servers.** Use `gpmc.msc` from an authorized management station. Create a separate lab GPO [Group Policy Object] for the target computers. Use a lab domain or filter the link to a test computer with Read and Apply Group Policy. Keep the permissions required for computer policy processing. Confirm that an unrelated machine stays unchanged. Keep DCs in their normal OU [organizational unit]. Give AD FS member servers a different policy. Record Link, Security Filtering and a before report. Do not edit the default domain policies for these exercises.

1. Open **Computer Configuration → Policies → Windows Settings → Security Settings**.
2. Under **Local Policies → Security Options**, enable **Audit: Force audit policy subcategory settings (Windows Vista or later) to override audit policy category settings** for this advanced-policy design. Resolve any legacy category policies first.
3. Go to **Advanced Audit Policy Configuration → Audit Policies**. Choose the category and subcategory from the role lesson. Select **Configure the following audit events**, then Success, Failure or both. Preserve any existing approved coverage.
4. On the target run the checks below. Inspect the applied GPOs and the winning value. If excluded, check filtering, replication, link scope and **Microsoft-Windows-GroupPolicy/Operational** before changing anything locally.

```powershell
gpupdate.exe /target:computer /force
gpresult.exe /scope computer /r
auditpol.exe /get /category:*
auditpol.exe /list /subcategory:* /v
```

**Local lab alternative.** Use `secpol.msc` → Advanced Audit Policy Configuration → System Audit Policies, or the local `auditpol.exe /set` commands in each lesson. A managed refresh can overwrite them. Use one owner for each setting. On a non-English installation find the local name or GUID [unique setting identifier] with the list command. The sample helper uses English names and stops if a selected name cannot be read.

## Preview, apply and check one area

These are alternatives to entering the role's individual local commands. Use the previous `$out` and `$tools` values. The first example works on a member computer. Use a separate preview for a DC or federation node.

```powershell
& "$tools\Set-LabAuditPolicy.ps1" -Area Process -Plan | Format-List Command
& "$tools\Set-LabAuditPolicy.ps1" -Area Process
& "$tools\Set-LabAuditPolicy.ps1" -Area Process -Apply -BackupDirectory $out -WhatIf
```

Only after reviewing the proposed commands on a lab host with locally controlled settings, use the following.

```powershell
& "$tools\Set-LabAuditPolicy.ps1" -Area Process -Apply -BackupDirectory $out
auditpol.exe /get /subcategory:"Process Creation"
$since = Get-Date
cmd.exe /d /c "echo AUDIT-LAB-042"
Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4688; StartTime=$since} |
    Where-Object { $_.ToXml() -match 'cmd\.exe' } |
    Select-Object TimeCreated,MachineName,ProviderName,Id,RecordId
```

Expect a new process record when the policy is active. The marker text requires [separate command-line capture](07-more-sources.md). `-Plan` only lists commands. `-WhatIf` previews the write. `-Apply` asks for confirmation, backs up policy, enables the selected flags and rereads them. A multi-setting change can stop partway. Compare every row with the backup after any error.

| Area | Where to use it | Separate setup |
|---|---|---|
| DCAccounts, DCTickets | DC | [Account operations](02-domain-controller.md) or [new ticket requests](06-authentication.md) |
| DCChanges, DCAccess | DC | [Matching audit entries](03-directory-objects.md) |
| Federation | AD FS node | [Service right and farm settings](05-adfs-auditing.md) |
| Logon, Process, Services, Tasks, Policy | Receiving or executing host | Select only the area needed. Task history and command-line fields have their own settings |
| Files, Registry, Shares, CA | File server, endpoint or certification authority | [Object rules and shares](16-registry-files.md), [CA audit filter](12-certificates.md) |

## End the test safely

Restore only what the experiment changed. For a GPO, return the test setting to its prior state or remove just the isolated test link, refresh computer policy and compare effective output again. For local settings, use the saved flags under the same subcategory in Local Security Policy. If only one flag was added, return only that flag to its previous value. Preserve pre-existing successes and failures. Never reset an entire machine's audit policy to correct one flag.

Retain the original evidence. Check the prior size, retention mode, oldest record and free space before changing a channel. A busy DC can overwrite records before collection. Compare a new source record with its [delivered copy](08-delivery.md).

## References

[Microsoft advanced audit policies](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/advanced-audit-policy-configuration) · [Audit policy recommendations](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/audit-policy-recommendations) · [auditpol get](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-get) · [auditpol set](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-set) · [wevtutil](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil) · [About ETW](https://learn.microsoft.com/en-us/windows/win32/etw/about-event-tracing) · [logman query](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/logman-query) · [Logging index](README.md)

