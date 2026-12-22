# Shell, service and task execution contexts

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Create a report from named XML fields and run it in an unattended session. Distinguish the identity, working directory and return code of an interactive shell, a service and a scheduled task.

## Prerequisites

- One Windows member server or workstation with Windows PowerShell 5.1 and optionally PowerShell 7.
- [Windows lab overview](../../overview/docs/00-index.md) and [PowerShell and automation](03-powershell.md).
- [Service identity](../../services/docs/01-service-identity.md) and [Scheduled task history](../../scheduled-tasks/docs/01-task-history.md).

## Steps

A script can work in a console and fail overnight because it uses a mapped drive, profile or working directory present only in that interactive session. Keep the user, host, program path, arguments, working directory and return code together.

### 1. Establish which interpreter ran

```powershell
$PSVersionTable
$Host.Name
$ExecutionContext.SessionState.LanguageMode
$PROFILE | Format-List * -Force
Get-ExecutionPolicy -List
Get-Command powershell.exe, pwsh.exe, cscript.exe, wscript.exe -ErrorAction Continue
cmd.exe /d /c "echo %COMPUTERNAME% & whoami"
[System.Environment]::Is64BitProcess
Get-WinEvent -FilterHashtable @{LogName='Windows PowerShell'; Id=400, 403, 600} -MaxEvents 8
```

CMD expands percent-delimited environment variables. A batch program should propagate the child exit code and quote paths. Windows PowerShell 5.1 uses .NET Framework. PowerShell 7 has a separate executable, module compatibility rules, runtime and provider. Both can exchange .NET objects in a pipeline. Compare `Get-Command Get-Process` with `Get-Process | Get-Member`. Use `-NoProfile` for predictable scheduled execution and specify absolute paths.

Windows Script Host runs installed engines such as VBScript or JScript through WScript (windowed) or CScript (console). Availability differs by release and installed feature. Inventory existing jobs before retiring an engine. PowerShell 4104 cannot account for every script host. Inspect process creation, signer, parent, command line and file evidence. Classic Windows PowerShell 400/403 can show engine transitions and 600 provider activity. Use [module, script block and transcript settings](../../logging/docs/README.md#37-powershell-logging-across-two-shells) separately.

### 2. Check language mode and security controls

Execution policy helps manage script trust. Validate signatures with `Get-AuthenticodeSignature` and check trusted publishers before using signed scripts. Application control can place untrusted PowerShell in ConstrainedLanguage, limiting type and method access. AMSI [Antimalware Scan Interface] allows participating hosts to submit content to a security product. JEA [Just Enough Administration] limits the commands exposed by a management endpoint.

Review `Get-PSSessionConfiguration` with authorized local rights, its role definitions and the permitted command surface with a test account. Verify a harmless allowed query and a read outside the granted set. Keep transcripts private.

### 3. Inspect a service failure

```powershell
$service = 'W32Time'
sc.exe qc $service
sc.exe qfailure $service
sc.exe qtriggerinfo $service
sc.exe sdshow $service
Get-Service $service -RequiredServices
Get-Service $service -DependentServices
Get-CimInstance Win32_Service -Filter "Name='W32Time'" |
    Select-Object State, StartMode, StartName, ProcessId, PathName, ExitCode
Get-CimInstance Win32_SystemDriver | Select-Object -First 8 Name, State, StartMode
```

Service Control Manager controls service state. Automatic, delayed automatic, manual, trigger-start and disabled behavior differ. A stopped trigger-start service can be healthy. Read dependencies in both directions. Recovery options can restart a service after failure and hide an outage between checks. Driver services run under different constraints from user-mode applications. Check effective service-control permissions separately from executable and folder permissions.

Use the [service lab](../../services/docs/01-service-identity.md). For a real installation use the supported signed product installer on a disposable member, note account, service name and starting state, and compare 4697 with System 7045. Check start-type changes under 7040, crashes under 7031/7034 and vendor logs. Review the configured recovery delay and reset period in services.msc. Do not change the clock service to create a failure. For remote inventory query Win32_Service via an approved CIM session and confirm the account has only required query rights.

### 4. Explain a task from its XML

Complete the [scheduled task exercise](../../registry/docs/07-registry-services-and-tasks.md). Substitute its exact name and folder, then examine the registered definition.

```powershell
$task = Get-ScheduledTask | Where-Object TaskName -eq 'LabChannelHealth' | Select-Object -First 1
if (!$task) { throw 'Select the actual lab task name first.' }
[xml]$xml = Export-ScheduledTask -TaskName $task.TaskName -TaskPath $task.TaskPath
$xml.Task.Principals.Principal | Format-List *
$xml.Task.Triggers.ChildNodes | Select-Object LocalName, Enabled, StartBoundary
$xml.Task.Actions.Exec | Select-Object Command, Arguments, WorkingDirectory
$xml.Task.Settings | Format-List *
$task | Get-ScheduledTaskInfo
```

A BootTrigger needs no interactive user. A LogonTrigger can select one user. An EventTrigger embeds a subscription query. Verify the channel and filter against an existing record and avoid a trigger that matches its own output. Check idle, battery, network, missed-start and overlapping-instance settings. An action can finish with code zero yet produce the wrong report. Check its contents and creation time. Use task 4698/4702 for definition changes and 100/102 plus 200/201 for execution. Compare a manual test with a normal trigger. Restore the test definition and verify deletion with 4699 when finished.

### 5. Select the management path

| Method | Access boundary and proof |
|---|---|
| PowerShell remoting or WinRS [Windows Remote Shell] | WinRM listener, approved authentication and endpoint rights. Confirm `Test-WSMan`, then query the intended endpoint. For HTTPS verify listener certificate and hostname |
| WMI or CIM | The repository holds class definitions. Providers supply live values. WQL filters an instance set. DCOM needs RPC reachability and activation rights. WS-Management uses WinRM. Check namespace rights in either case |
| Remote Registry or administrative shares | Authorize separately. Inspect the RemoteRegistry service state and SMB share access. A remote login alone proves neither operation |
| RDP, Remote Assistance, Quick Assist | Separate interactive sessions from user-consented support. Verify identity, consent and approved support tooling. Quick Assist does not imply an RDP listener |
| OpenSSH and Windows Admin Center | Check the SSH service and key policy or gateway role and managed-node credentials. A gateway can change which host appears as the source |

Use `Get-CimClass -Namespace root/cimv2 -ClassName Win32_OperatingSystem` followed by `Get-CimInstance -Query 'SELECT Caption,Version FROM Win32_OperatingSystem'` instead of depending on WMIC. A temporary event listener ends with its session. A permanent WMI definition links a filter, consumer and binding in the repository. Inspect [namespace security and evidence](../../logging/docs/README.md#610-wmi-and-winrm-logging). For a process attributed to WMI verify provider activity, client machine, user, timestamp, parent process and approved job history. A provider process alone cannot establish remote execution.

## Verify

- The interpreter, version, language mode and execution policy are recorded.
- A service failure is inspected with configuration, dependencies and recovery settings.
- A task definition is exported to XML and its principal, trigger, action and settings are examined.
- The management path is selected with the appropriate access boundary and proof.
- A script works in an interactive console and in an unattended session.
- User, host, program path, arguments, working directory and return code are kept together.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Script works interactively but fails in a task | Mapped drive, profile, or working directory missing | Compare `$PROFILE`, `Get-PSDrive`, and `$PWD` in both contexts |
| Service starts but script fails | Wrong account, missing logon right, or path not accessible | Check `StartName`, `sc.exe qc`, and folder permissions for the service account |
| Task runs but produces no output | Action finished with code zero but wrong result | Check action contents, creation time, and working directory |
| PowerShell 7 module not found | Module compatibility rules or separate runtime | Compare `Get-Module -ListAvailable` in 5.1 and 7, check module path |
| ConstrainedLanguage blocks type access | Application control or JEA endpoint | Check `$ExecutionContext.SessionState.LanguageMode`, `Get-PSSessionConfiguration` |
| WMI query fails remotely | Namespace rights, DCOM, or WinRM not configured | Check `Test-WSMan`, namespace security, and firewall rules |

## References

- [PowerShell language modes](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_language_modes) · Microsoft
- [PowerShell security features](https://learn.microsoft.com/en-us/powershell/scripting/security/security-features) · Microsoft
- [Task Scheduler XML](https://learn.microsoft.com/en-us/windows/win32/taskschd/logon-trigger-example--xml-) · Microsoft
- [Troubleshooting scheduled tasks](https://learn.microsoft.com/en-us/troubleshoot/windows-server/system-management-components/troubleshoot-scheduled-tasks-not-running) · Microsoft
- [WMI concepts](https://learn.microsoft.com/en-us/windows/win32/WmiSdk/about-wmi) · Microsoft
- [Windows Remote Management](https://learn.microsoft.com/en-us/windows/win32/winrm/installation-and-configuration-for-windows-remote-management) · Microsoft
- Continue with [PowerShell course](00-index.md).
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging book](../../logging/docs/README.md)