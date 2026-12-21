# Save settings before a change

<span id="identify-the-log-and-the-setting-that-creates-it"></span>

**How-to** · Intermediate · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A copy of the starting state tells you precisely what you can restore. Capture it on the machine you plan to change.

## Choose one exercise

Use a spare Windows machine. Do not run this book as one script. **Elevated** means you started PowerShell using Run as administrator. Read the output after each block.

A **backup** saves settings you might need again. A **rollback** restores only your change. A read-only report can prove the old state even when the report cannot restore it.

| Situation | Where to go after saving the current state |
|---|---|
| One standalone Windows computer | [Local policy exercise](local-policy.md) |
| Domain test computer managed by a GPO | [Group Policy exercise](group-policy.md) |
| Read access only | [Read existing records](query-events.md) |
| A server whose owner or policy you cannot identify | Keep the read-only result. Establish who manages it before making changes |

The **repository root** is the top folder of a downloaded copy of [infra-handbook](https://github.com/ajettesla/infra-handbook). The PowerShell examples using `$tools` need its [scripts](https://github.com/ajettesla/infra-handbook/tree/main/02-windows/logging/scripts). You can use the built-in Windows commands without those helpers. Treat script examples as separate choices.

`$out` is your private evidence folder. `$tools` points to the scripts. Define both again when you change machines or start a different PowerShell window. Never reuse a backup from another machine.

> **Privacy before collection.** A process command line [program name and supplied arguments] can include passwords or customer data. Scripts and identity records can expose people and private paths. Use made-up data, limit access and agree on deletion dates. Check your organisation's legal and privacy requirements before expanding collection.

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
