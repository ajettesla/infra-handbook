# PowerShell logging across two shells

<span id="processes-powershell-services-tasks-and-sysmon"></span>

**How-to** · Intermediate · Windows PowerShell 5.1 and PowerShell 7  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Windows PowerShell and PowerShell 7 can write to different channels. Process creation alone cannot show which script blocks ran.

## Three different records of a command

A **module** packages PowerShell commands. A **script block** is a unit of PowerShell code. A **transcript** is a text record of a shell session.

| Question | Evidence | What it misses |
|---|---|---|
| Did the shell start? | Security 4688 for the shell process | Commands later typed into that session |
| Which selected module command ran? | Module logging, 4103 where enabled | Other modules outside the selection |
| What code did the engine process? | Script block logging, 4104 | Successful completion of every operation |
| What appeared in the shell? | Transcript text file | A complete account of every background operation |

Do not collect real secrets. Review access to both event channels and transcript folders.

## Prerequisites

Start on a Windows practice host with Windows PowerShell 5.1. PowerShell 7 is optional. Check [privacy controls](protect-logs.md) first.

[Save the earlier policy and channel state](01-log-types.md). Keep the Windows build, shell version and test time with your observations.

## Steps

For other execution evidence use [process creation](process-creation.md), [services](services.md), [tasks](tasks.md) or [Sysmon](sysmon.md).

### Configure Windows PowerShell 5.1 by policy

Use **Computer Configuration → Policies → Administrative Templates → Windows Components → Windows PowerShell**. On a single locally managed VM use `gpedit.msc` and the same path without Policies. On a domain host check gpresult before editing anything.

| Policy | Pilot selection | Evidence |
|---|---|---|
| Turn on Module Logging | Enabled → Show → Microsoft.PowerShell.Management and Microsoft.PowerShell.Utility | 4103 pipeline and command details for selected modules |
| Turn on PowerShell Script Block Logging | Enabled | 4104 script text. One script block can span many messages |
| Log script block invocation start / stop events | Option inside Script Block Logging. Temporary only | 4105 start, 4106 stop. Very high volume on automation servers |
| Turn on PowerShell Transcription | Enabled. Specify a restricted output directory and Include invocation headers | Text files containing input and output. Collect separately and restrict readers |

The selected path must already allow intended writers to create transcript files without giving users broad read access to other sessions. Test with the real execution identity, including scheduled tasks. Protect the destination, retention, backup and transit. A missing transcript can be a permissions or path problem independent of 4104.

```powershell
$root = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell'
Get-ItemProperty "$root\ModuleLogging" -ErrorAction Continue
Get-ItemProperty "$root\ModuleLogging\ModuleNames" -ErrorAction Continue
Get-ItemProperty "$root\ScriptBlockLogging" -ErrorAction Continue
Get-ItemProperty "$root\Transcription" -ErrorAction Continue
Get-WinEvent -ListLog 'Microsoft-Windows-PowerShell/Operational','PowerShellCore/Operational' -ErrorAction Continue
```

Inspect EnableModuleLogging, selected module strings, EnableScriptBlockLogging, EnableScriptBlockInvocationLogging, EnableTranscripting, OutputDirectory and EnableInvocationHeader. A missing path means that particular policy key is absent. An isolated VM can set the 5.1 script policy directly after backing up the original values. Use one configuration owner.

```powershell
$key = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging'
if (!(Test-Path $key)) { New-Item -Path $key -Force | Out-Null }
New-ItemProperty -Path $key -Name EnableScriptBlockLogging -PropertyType DWord -Value 1 -Force
wevtutil.exe sl Microsoft-Windows-PowerShell/Operational /e:true
```

### PowerShell 7 and protection

On a Windows installation of PowerShell 7 use `pwsh.exe` and check `$PSHOME`. Verify the PowerShellCore provider. If missing after a ZIP installation, run the matching installation's `& "$PSHOME\RegisterManifest.ps1"` from elevated **pwsh** where supplied. Use the shipped PowerShell Core policy templates under Administrative Templates → PowerShell Core. The `InstallPSCorePolicyDefinitions.ps1` helper, where shipped, installs templates locally. A domain central store needs its own reviewed template update. Select the equivalent policies or explicitly choose the Windows PowerShell policy fallback when supported. Inspect `HKLM\SOFTWARE\Policies\Microsoft\PowerShellCore`. Validate each executable with a new process.

For sensitive environments evaluate **Windows Components → Event Logging → Enable Protected Event Logging**. Provide the public document-encryption certificate using a supported policy format. Retain its private decryption key only on an authorized analysis system. Pilot decryption with `Unprotect-CmsMessage` there and check whether downstream detection still has the fields it requires. Protected Event Logging applies to participating providers. Separately secure transcripts, 4688 and Sysmon output.

### Prove one marker for each shell

```powershell
$since = Get-Date
powershell.exe -NoProfile -Command "Write-Output 'LAB-PS51-042'; Get-Process -Id 0"
if (Get-Command pwsh.exe -ErrorAction SilentlyContinue) {
    pwsh.exe -NoProfile -Command "Write-Output 'LAB-PS7-042'; Get-Process -Id 0"
}
foreach ($log in 'Microsoft-Windows-PowerShell/Operational','PowerShellCore/Operational') {
    Get-WinEvent -FilterHashtable @{LogName=$log;Id=4103,4104,4105,4106;StartTime=$since} -ErrorAction Continue |
        Select-Object TimeCreated,ProviderName,Id,RecordId,Message
}
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4688,4689;StartTime=$since} |
    Where-Object { $_.ToXml() -match 'powershell.exe|pwsh.exe' } |
    Select-Object TimeCreated,Id,RecordId,Message
```

Expect the markers in the matching provider's 4104 if script logging is active and unencrypted. Group fragments by original computer, provider and ScriptBlockId, order by MessageNumber and compare MessageTotal. Do not join by the text alone. An occasional automatic warning is insufficient to prove that full logging is enabled. For transcripts check the secured folder and timestamp. Test a new process after every policy change. Compare the original XML with the [collected record](08-delivery.md).

## What you should see

Look for the correct shell marker in 4104 where enabled. Module logging uses 4103. A transcript is a separate text file.

## If it goes wrong

Check the executable and provider, policy scope and fresh shell start. Inspect the full message sequence if the script spans several events.

## Restore and verify

Restore only the lab policy and prior channel state. Restore any earlier Registry value or remove only a value introduced for this exercise. Close the test sessions and verify a new shell. Protect transcript files.

## Related lessons

- <span id="sysmon-as-an-independent-source"></span> [3.8 · Choose a Sysmon test configuration](sysmon.md).

## References

[Windows PowerShell 5.1 logging](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_logging?view=powershell-5.1) · [PowerShell Core policies](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_group_policy_settings) · [Windows logging and protection](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_logging_windows?view=powershell-7.5)

---

**Next** · [3.8 · Choose a Sysmon test configuration](sysmon.md)
