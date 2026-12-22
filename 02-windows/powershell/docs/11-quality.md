# 11 · Test and protect scripts

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Use Pester 5 and PSScriptAnalyzer to test and protect scripts. Verify named actor and target fields, missing process fields and alternate payloads. Sign reviewed release files with the organization's approved code-signing identity.

## Prerequisites

- One Windows member server or workstation with approved Pester 5 and PSScriptAnalyzer modules.
- [Windows lab overview](../../overview/docs/00-index.md) and [10 · Schedule a report and detect stale output](10-automation.md).

## Steps

Use approved Pester 5 [PowerShell testing framework] and PSScriptAnalyzer [static code checks] modules. Record their versions. The test uses synthetic event XML, so it needs no Security log rights. Run in each supported PowerShell engine before scheduling a script.

### 1. Check module versions

```powershell
$d = '.\02-windows\powershell\scripts'
Get-Module -ListAvailable Pester, PSScriptAnalyzer | Select-Object Name, Version
```

`Get-Module -ListAvailable` shows the installed versions of Pester and PSScriptAnalyzer. Record the versions for reproducibility.

### 2. Run static code analysis

```powershell
Invoke-ScriptAnalyzer -Path $d -Recurse
```

`Invoke-ScriptAnalyzer` runs static code checks on the scripts. Review the output for warnings and errors. Fix issues before scheduling the script.

### 3. Run Pester tests

```powershell
$r = Invoke-Pester -Path "$d\AuditXml.Tests.ps1" -PassThru
if ($r.FailedCount -or !$r.PassedCount) { throw 'Event tests failed or missing' }
```

`Invoke-Pester` runs the Pester tests. `-PassThru` returns the test results. The `if` statement throws an error if any tests failed or no tests passed.

### 4. Verify script signature

```powershell
Get-AuthenticodeSignature "$d\ChannelHealth.ps1" | Select-Object Status, StatusMessage
```

`Get-AuthenticodeSignature` checks the script signature. An unsigned example needs review against local execution policy before use. Sign reviewed release files with the organization's approved code-signing identity. Recheck after editing.

### 5. Use a limited administration endpoint

Use a limited administration endpoint to expose only necessary actions. This reduces the attack surface and prevents accidental misuse.

### 6. Test logging

For logging, compare Windows PowerShell and PowerShellCore Operational channels. Test script block logging with an innocuous marker and check 4104. Review 4103 when module logging is configured. Transcripts and script text may contain private data. Restrict read access, set retention and redact examples. Restore the pilot policy after testing.

## Verify

- Pester and PSScriptAnalyzer module versions are recorded.
- `Invoke-ScriptAnalyzer` runs without warnings or errors.
- `Invoke-Pester` runs all tests and passes.
- `Get-AuthenticodeSignature` shows the expected signature status.
- Script block logging is tested with an innocuous marker.
- Module logging is reviewed when configured.
- Transcripts and script text are restricted and redacted.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Module not found | Pester or PSScriptAnalyzer not installed | Check `Get-Module -ListAvailable` and install missing modules |
| Static analysis shows warnings | Code style or best practice issues | Review `Invoke-ScriptAnalyzer` output and fix issues |
| Pester tests fail | Test logic or script behavior changed | Compare test expectations with actual behavior |
| Signature status not Valid | Script unsigned or wrong certificate | Check `Get-AuthenticodeSignature` and sign with approved identity |
| Script block logging not working | Policy not configured or wrong channel | Check Windows PowerShell and PowerShellCore Operational channels |
| Module logging not working | Policy not configured | Check module logging configuration and 4103 events |

## References

- [Pester](https://github.com/pester/Pester) · Pester
- [PSScriptAnalyzer](https://github.com/PowerShell/PSScriptAnalyzer) · PSScriptAnalyzer
- [PowerShell Security Features](https://learn.microsoft.com/en-us/powershell/scripting/security/security-features) · Microsoft
- [Scripting Guidance](https://learn.microsoft.com/en-us/powershell/scripting/dev-cross-plat/scripting-guidance) · Microsoft
- Continue with [12 · Report audit readiness on each host](12-readiness.md).
- [Course index](00-index.md)