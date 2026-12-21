# Registry, services and scheduled tasks

[Registry security settings and auditing](08-security-reference.md)

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11
>
> **Files:** [`02-windows/powershell/scripts/ChannelHealth.ps1`](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/powershell/scripts/ChannelHealth.ps1)

## Goal

Observe a Registry write and verify a scheduled report under a known identity.

## Prerequisites

- A member test VM, a unique Registry key and the PowerShell report script.
- [Windows lab overview](../../overview/docs/00-index.md) and [Storage, file systems and SMB](../../storage/docs/06-storage-and-shares.md).

## Steps

An application needs to remember a user's preferences. The OS needs to load driver settings before that user signs in. An administrator may also enforce a common policy. The Registry supplies a typed, permission-controlled hierarchy with machine and user views. Software can also use files in ProgramData, AppData, its installation folder or a database. Trace the actual read before changing a setting.

### 1. Where values come from

A key resembles a folder. A value has a name, type and data. The default value is unnamed. A hive [collection of backed Registry keys] is loaded into a larger view. HKLM and HKCU are views, not single files to copy from a live system.

| View | Contents and common confusion |
|---|---|
| `HKLM\SYSTEM` | Hardware, services, boot configuration dependencies. `CurrentControlSet` points to the active numbered control set. Inspect `HKLM\SYSTEM\Select` when interpreting an offline SYSTEM hive. |
| `HKLM\SOFTWARE` | Machine application settings and policy. Selected areas have separate 32-bit and 64-bit views. |
| `HKLM\SAM`, `HKLM\SECURITY` | Protected account and local security information. Use supported administration tools. |
| `HKEY_USERS` | Loaded user hives by SID. An absent SID may mean a profile is unloaded. `.DEFAULT` is not the new-user template. |
| `HKCU` | Current user's view, mostly from NTUSER.DAT. Another account, including a scheduled task, can see different values. |
| `HKCR` | Combined user and machine class registrations for file associations and COM. Check the originating key before editing. |
| `HKCC` | Current hardware profile view. |

Machine hive files commonly reside under `%SystemRoot%\System32\Config`. User class settings can come from `AppData\Local\Microsoft\Windows\UsrClass.dat`. Transaction logs help recover consistent changes. A key's last-write time does not establish who changed a particular value. `REG_SZ` stores text, `REG_EXPAND_SZ` can contain variables, `REG_MULTI_SZ` stores several strings, `DWORD` and `QWORD` store 32 and 64 bit integers, `BINARY` holds bytes. An application expecting DWORD 1 may ignore the text “1”.

#### Observe one change

Use an elevated member lab. Enable Object Access → Audit Registry → Success beforehand. Confirm `HKLM:\SOFTWARE\WinLabOnly` is unused. Use 64-bit PowerShell.

```powershell
$key = 'HKLM:\SOFTWARE\WinLabOnly'
if (Test-Path $key) { throw 'Choose an unused exercise key' }
New-Item -Path $key
New-ItemProperty -Path $key -Name SampleLevel -PropertyType DWord -Value 1
Get-ItemProperty -Path $key
```

Open `regedit.exe` at that exact key → Permissions → Advanced → Auditing → Add. Select your test operator, successful **Set Value**, This key only. Record current settings. Then run the following in the same console.

```powershell
$start = Get-Date
Set-ItemProperty -Path $key -Name SampleLevel -Value 2
Get-ItemPropertyValue -Path $key -Name SampleLevel
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4657;StartTime=$start} |
    Where-Object { $_.ToXml() -match 'WinLabOnly' } |
    Select-Object TimeCreated, RecordId, Message
reg.exe query HKLM\SOFTWARE\WinLabOnly /reg:64
reg.exe query HKLM\SOFTWARE\WinLabOnly /reg:32
```

Expect 2 from the PowerShell read. The 32-bit query may find no key. Check `ObjectName` for a native path like `\REGISTRY\MACHINE\SOFTWARE\WinLabOnly`, plus ObjectValueName, process, previous and new data. 4657 is about a value operation. For key creation or renaming compare filtered Sysmon 12–14. Restore SampleLevel to 1, remove only the test audit entry, then remove the disposable value and empty key with `Remove-ItemProperty -Path $key -Name SampleLevel` and `Remove-Item -Path $key` after verifying no other entries exist.

For a real change export the narrow key using Registry Editor → Export → Selected branch. Document type, missing versus present state and permissions separately. Importing a REG file merges entries, can leave new entries in place and is not a complete ACL backup. Prefer the supported policy or service interface. A value below Policies can return on refresh. A running program can cache a setting. Compare active behavior, the effective policy and the correct user and bitness before restarting anything.

### 2. Services

The Service Control Manager maintains registered services, starts dependencies and records state transitions. A service can run in its own process or share `svchost.exe`. Driver services load kernel components. Automatic, delayed automatic, manual, trigger start and disabled affect startup. A manual service can start when a trigger fires. “Stopped” is not by itself a fault.

```powershell
Get-CimInstance Win32_Service -Filter "Name='W32Time'" |
    Select-Object Name, State, StartMode, StartName, PathName, ProcessId
Get-Service W32Time -RequiredServices
Get-Service W32Time -DependentServices
sc.exe qc W32Time
sc.exe qtriggerinfo W32Time
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time'
```

Use `sc.exe` explicitly because `sc` can resolve to a PowerShell alias. In `services.msc` inspect General, Log On, Recovery and Dependencies. The account must have sign-in rights and access to the executable, files, certificates and network resources it uses. A service control ACL governs who may change or start it. The binary and configuration files have their own ACLs. Review all three before trusting a privileged service.

For a controlled state change use a disposable application service installed through its vendor installer. Record current status, dependencies and user impact. Restart it from Services with permission. Compare System Service Control Manager 7036 state events where emitted, 7040 start-type changes and 7045 installation. Security 4697 requires Audit Security System Extension. Installation and successful start are separate facts. A 7000-series error can indicate a missing binary, logon failure, timeout or dependency. Read the full message. Avoid restarting core identity or time services for a demonstration.

### 3. Task Scheduler exercise

A task combines a principal [execution identity], trigger, action, conditions and retry rules. A trigger can be time, boot, logon or matching event XML. Choose Task Scheduler for finite jobs. A service is usually a better fit for an always-on process that accepts control requests.

1. Prepare `ChannelHealth.ps1` and both folders as described in [PowerShell](../../powershell/docs/03-powershell.md). Run it successfully under the chosen ordinary account. In Task Scheduler enable **All Tasks History** for the lab if permitted. Enable Security → Advanced Audit Policy → Object Access → Audit Other Object Access Events, Success.
2. In `taskschd.msc` choose Create Task → General → LabChannelHealth. Set the ordinary test user. For the first test choose **Run only when user is logged on**. Leave highest privileges unchecked.
3. Triggers → New → Daily at 09:00 local time. Actions → Start a program. Program is `C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe`. Arguments are `-NoProfile -NonInteractive -File "C:\LabScripts\ChannelHealth.ps1"`. Start in is `C:\LabScripts`. Avoid mapped drives.
4. Review battery, idle, missed-start and network conditions. Set a short maximum runtime and choose Do not start a new instance. Save, right-click Run, wait for completion and inspect the new report. Check its identity and timestamp.
5. Change only the start time and inspect 4702. Disable and re-enable the test task, then export XML and delete the disposable registration when finished. A saved task XML can contain sensitive arguments. It cannot serve as a password backup.

The following is an alternative registration in the current test user's session. Use it **instead of** the GUI creation.

```powershell
$action = New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -Argument '-NoProfile -NonInteractive -File "C:\LabScripts\ChannelHealth.ps1"' -WorkingDirectory 'C:\LabScripts'
$trigger = New-ScheduledTaskTrigger -Daily -At '09:00'
$principal = New-ScheduledTaskPrincipal -UserId (whoami.exe) -LogonType Interactive -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 5)
Register-ScheduledTask -TaskName LabChannelHealth -Action $action -Trigger $trigger -Principal $principal -Settings $settings
Start-ScheduledTask -TaskName LabChannelHealth
Get-ScheduledTask -TaskName LabChannelHealth
Get-ScheduledTaskInfo -TaskName LabChannelHealth
```

Interactive execution requires an existing session. For unattended scheduling select an appropriate noninteractive identity with batch rights. S4U [a passwordless task logon mechanism] generally lacks network and encrypted-file access. A password-backed task can fail after password changes. Use supported managed accounts for suitable recurring workloads. Never store a password in arguments.

Compare 4698 creation, 4699 deletion, 4700 enabling, 4701 disabling and 4702 change with TaskScheduler/Operational 106 registration, 100 start, 200 action start, 201 action finish and 102 completion when present. Join by task name, instance identifier and time. Capture XML command, arguments, principal and author separately. LastTaskResult 0 means the action reported success. Verify the file is fresh, has both rows and the intended identity. A stale CSV can otherwise disguise a failed task.

## Verify

Inspect 4657 and compare the task execution identity, fresh output file and action result.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Task runs manually only | Missing interactive session or batch right | Check the task principal and trigger conditions. |
| Value appears missing | Different user or bitness | Check HKCU ownership and both Registry views. |

## References

- Continue with [DNS, DHCP and time](../../networking/docs/08-dns-dhcp-and-networking.md).
- [Registry Hives - Win32 apps](https://learn.microsoft.com/en-us/windows/win32/sysinfo/registry-hives) · Microsoft
- [Registry Redirector - Win32 apps](https://learn.microsoft.com/en-us/windows/desktop/WinProg64/registry-redirector) · Microsoft
- [Audit Registry - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-registry) · Microsoft
- [Audit Other Object Access Events - Windows 10](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-other-object-access-events) · Microsoft archive
- [Security Contexts for Tasks - Win32 apps](https://learn.microsoft.com/en-us/windows/win32/TaskSchd/security-contexts-for-running-tasks) · Microsoft
- [4697(S) A service was installed in the system. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4697) · Microsoft
- [4698(S) A scheduled task was created. - Windows 10](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/event-4698) · Microsoft archive
- [4657(S) A registry value was modified. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4657) · Microsoft
- [Windows Task Scheduler | NXLog Documentation](https://docs.nxlog.com/integrations/os/windows-task-scheduler.html) · docs.nxlog.com
