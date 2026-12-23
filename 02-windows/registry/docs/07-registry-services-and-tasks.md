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

Read the saved service key with `Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time'`. Compare the program path with the running process. Use supported service controls for changes. Follow [Windows services](../../services/docs/01-service-identity.md) to check startup, account rights, time accuracy and event history.

### 3. Task Scheduler exercise

A task can read another user's Registry settings. Compare the signed-in account with the identity recorded in the output. The [scheduled report exercise](../../scheduled-tasks/docs/01-task-history.md) covers folder permissions, registration, timed and manual runs, XML, Security auditing and cleanup. Use its unique task name throughout.

## Verify

Inspect 4657 and compare the task execution identity, fresh output file and action result.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Task runs manually only | Missing interactive session or batch right | Check the task principal and trigger conditions. |
| Value appears missing | Different user or bitness | Check HKCU ownership and both Registry views. |

## References

- Continue with [Windows networking book](../../networking/docs/00-index.md).
- [Registry Hives - Win32 apps](https://learn.microsoft.com/en-us/windows/win32/sysinfo/registry-hives) · Microsoft
- [Registry Redirector - Win32 apps](https://learn.microsoft.com/en-us/windows/desktop/WinProg64/registry-redirector) · Microsoft
- [Audit Registry - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-registry) · Microsoft
- [Audit Other Object Access Events - Windows 10](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-other-object-access-events) · Microsoft archive
- [Security Contexts for Tasks - Win32 apps](https://learn.microsoft.com/en-us/windows/win32/TaskSchd/security-contexts-for-running-tasks) · Microsoft
- [4697(S) A service was installed in the system. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4697) · Microsoft
- [4698(S) A scheduled task was created. - Windows 10](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/event-4698) · Microsoft archive
- [4657(S) A registry value was modified. - Windows 10](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4657) · Microsoft
- [Windows Task Scheduler | NXLog Documentation](https://docs.nxlog.com/integrations/os/windows-task-scheduler.html) · docs.nxlog.com
