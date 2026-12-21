# Save settings before a change

<span id="identify-the-log-and-the-setting-that-creates-it"></span>

**How-to** · Intermediate · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A copy of the starting state tells you precisely what you can restore. Capture it on the machine you plan to change.

## Prerequisites

Use a private lab. For the scripts, start at the repository root. The next pages reuse `$tools` and `$out` in this PowerShell session.

## Steps

### Capture the starting state

Use elevated Windows PowerShell 5.1 on a dedicated lab machine. The commands below create reports and a private lab folder. They leave policy unchanged. Run the examples from the checkout root in the same session. Save evidence in a private directory restricted to the operator and authorized administrators. Review the access list before putting reports there.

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

Check the access list before continuing. Stop if unrelated users can read the folder. An analyst with read access alone should use the [query guide](query-events.md).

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

### Choose the configuration method

- **Managed computer** — [make a limited Group Policy change](group-policy.md).
- **Unmanaged practice machine** — [preview a local change and restore it](local-policy.md).
- **Need a source name or trace?** See [channel locations](channels.md) and [trace sessions](traces.md).

## What you should see

`before.csv` is a policy backup. `effective-before.csv` is a readable report. `channels.csv` records channel settings. Check the files before changing policy.

```powershell
Get-ChildItem -LiteralPath $out | Select-Object Name,Length,LastWriteTime
```

## If it goes wrong

A domain policy report may be unavailable on a workgroup computer. An empty backup or denied channel read must be investigated before relying on that result. Do not use the report as restore input.

## End the test safely

Restore only what the experiment changed. For a GPO, return the test setting to its prior state or remove just the isolated test link, refresh computer policy and compare effective output again. For local settings, use the saved flags under the same subcategory in Local Security Policy. If only one flag was added, return only that flag to its previous value. Preserve pre-existing successes and failures. Never reset an entire machine's audit policy to correct one flag.

Retain the original evidence. Check the prior size, retention mode, oldest record and free space before changing a channel. A busy DC can overwrite records before collection. Compare a new source record with its [delivered copy](08-delivery.md).

## Related lessons

- <span id="recognize-the-source-in-event-viewer"></span> [1.3 · Channels and file locations](channels.md).
- <span id="trace-one-component-with-etw"></span> [3.9 · Use an analytic or debug trace briefly](traces.md).
- <span id="preview-apply-and-check-one-area"></span> [3.4 · Preview, apply and undo a local change](local-policy.md).

## References

[Microsoft advanced audit policies](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/advanced-audit-policy-configuration) · [Audit policy recommendations](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/audit-policy-recommendations) · [auditpol get](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-get) · [auditpol set](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-set) · [wevtutil](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wevtutil) · [About ETW](https://learn.microsoft.com/en-us/windows/win32/etw/about-event-tracing) · [logman query](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/logman-query) · [Logging index](README.md)

---

**Next** · [3.3 · Apply one domain audit policy](group-policy.md)
