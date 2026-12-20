# 11 · Test and protect scripts

> **Draft lab** · Windows 11 or Server 2022 · Run from the checkout root · Live test pending

Use approved Pester 5 [PowerShell testing framework] and PSScriptAnalyzer [static code checks] modules. Record their versions. The test uses synthetic event XML, so it needs no Security log rights. Run in each supported PowerShell engine before scheduling a script.

## Lab

```powershell
$d = '.\02-windows\powershell\scripts'
Get-Module -ListAvailable Pester,PSScriptAnalyzer | Select-Object Name,Version
Invoke-ScriptAnalyzer -Path $d -Recurse
$r = Invoke-Pester -Path "$d\AuditXml.Tests.ps1" -PassThru
if ($r.FailedCount -or !$r.PassedCount) { throw 'Event tests failed or missing' }
Get-AuthenticodeSignature "$d\ChannelHealth.ps1" | Select-Object Status,StatusMessage
```

## Read the result and recover

Verify named actor and target fields, missing process fields and alternate payloads. An unsigned example needs review against local execution policy before use. Sign reviewed release files with the organization's approved code-signing identity. Recheck after editing. Use a limited administration endpoint to expose only necessary actions.

For logging, compare Windows PowerShell and PowerShellCore Operational channels. Test script block logging with an innocuous marker and check 4104. Review 4103 when module logging is configured. Transcripts and script text may contain private data. Restrict read access, set retention and redact examples. Restore the pilot policy after testing.

## Reference

[Technical documentation](https://learn.microsoft.com/en-us/powershell/scripting/security/security-features)

[Course index](00-index.md) · [10 · Schedule a report and detect stale output](10-automation.md) · [12 · Report audit readiness on each host](12-readiness.md)
