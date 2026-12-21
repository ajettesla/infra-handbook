# Processes, PowerShell, services, tasks and Sysmon

Use a dedicated Windows Server 2022 member or Windows 11 practice client. Start with [the saved state and computer GPO procedure](01-log-types.md). For central configuration select the corresponding **Audit** item under Advanced Audit Policy Configuration → Audit Policies. The local alternatives below are independent. Choose the single row needed for a test.

| Signal | Policy and outcome | Where to verify |
|---|---|---|
| Process created or exited | Detailed Tracking → Process Creation or Process Termination, Success | Security 4688 or 4689. Include start time when matching a reused process ID |
| Arguments | Administrative Templates → System → Audit Process Creation → Include command line in process creation events | CommandLine in the next 4688 |
| Service installed | System → Security System Extension, Success | Security 4697. Compare System Service Control Manager 7045, 7036 state and 7040 start type |
| Task definition changed | Object Access → Other Object Access Events, Success and Failure | Security 4698 create, 4699 delete, 4700 enable, 4701 disable, 4702 update |
| Task ran | Task Scheduler history | TaskScheduler/Operational 100/102 start/end and 200/201 action details where present |

```powershell
auditpol.exe /set /subcategory:"Process Creation" /success:enable
auditpol.exe /set /subcategory:"Process Termination" /success:enable
auditpol.exe /set /subcategory:"Security System Extension" /success:enable
auditpol.exe /set /subcategory:"Other Object Access Events" /success:enable /failure:enable
wevtutil.exe gl Microsoft-Windows-TaskScheduler/Operational
wevtutil.exe sl Microsoft-Windows-TaskScheduler/Operational /e:true
```

Enabling task history does not create 4698 and 4698 cannot prove a task ran. Use the [scheduled task lab](../../scheduled-tasks/docs/01-task-history.md) and [service lab](../../services/docs/01-service-identity.md). To verify command-line capture inspect `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Audit\ProcessCreationIncludeCmdLine_Enabled`, DWORD 1, and the actual new 4688. Avoid putting tokens or passwords in command lines. The setting can expose other users' arguments.

## Configure Windows PowerShell 5.1 by policy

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

## PowerShell 7 and protection

On a Windows installation of PowerShell 7 use `pwsh.exe` and check `$PSHOME`. Verify the PowerShellCore provider. If missing after a ZIP installation, run the matching installation's `& "$PSHOME\RegisterManifest.ps1"` from elevated **pwsh** where supplied. Use the shipped PowerShell Core policy templates under Administrative Templates → PowerShell Core. The `InstallPSCorePolicyDefinitions.ps1` helper, where shipped, installs templates locally. A domain central store needs its own reviewed template update. Select the equivalent policies or explicitly choose the Windows PowerShell policy fallback when supported. Inspect `HKLM\SOFTWARE\Policies\Microsoft\PowerShellCore`. Validate each executable with a new process.

For sensitive environments evaluate **Windows Components → Event Logging → Enable Protected Event Logging**. Provide the public document-encryption certificate using a supported policy format. Retain its private decryption key only on an authorized analysis system. Pilot decryption with `Unprotect-CmsMessage` there and check whether downstream detection still has the fields it requires. Protected Event Logging applies to participating providers. Separately secure transcripts, 4688 and Sysmon output.

## Prove one marker for each shell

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

## Sysmon as an independent source

Sysmon requires installation and a configuration. The [existing sample](../../collection/docs/16-sysmon-and-forwarding.md) selects a limited process example. For additional practice use [the separate visibility sample](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/sysmon-visibility.xml). Check the schema supported by your signed Microsoft binary with `Sysmon64.exe -s`. Review the complete configuration with the host owner. Applying a file replaces existing selection rules. Use only a dedicated test host with a known previous configuration file.

```powershell
.\Sysmon64.exe -c
.\Sysmon64.exe -c .\02-windows\logging\config\sysmon-visibility.xml
Get-WinEvent -FilterHashtable @{
    LogName='Microsoft-Windows-Sysmon/Operational'
    Id=1,11,12,13,14,16,19,20,21,22
    StartTime=(Get-Date).AddMinutes(-10)
} | Select-Object TimeCreated,Id,RecordId,Message
```

Confirm configuration change 16 where supported. Run the Registry and file lab against C:\LabAudit and HKLM\SOFTWARE\HandbookAudit. Query a lab name with powershell.exe. The sample includes selected shell processes, file creation, Registry, WMI registration and DNS events. It cannot reconstruct historical changes. Restore the previous reviewed file, check service state and repeat an approved control. Watch event volume. Avoid feeding full command or script contents to unrestricted indexes.

## References

[4688](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4688) · [4697](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4697) · [4698](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4698) · [PowerShell Core policies](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_group_policy_settings) · [Windows logging and protection](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_logging_windows?view=powershell-7.5) · [Sysmon event definitions](https://learn.microsoft.com/en-us/sysinternals/downloads/sysmon) · [Logging index](README.md)

