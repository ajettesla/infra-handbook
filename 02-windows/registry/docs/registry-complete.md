# Windows Registry: Services, Security and Change Evidence

**Chapter 07 — Registry**

[← 06 Task Scheduler](../../scheduled-tasks/docs/scheduled-tasks-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [08 Storage, file systems and SMB →](../../storage/docs/storage-complete.md)

> **Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

This chapter provides a complete guide to the Windows Registry, from understanding its hierarchy and value types to observing writes and capturing audit evidence (4657). Learn how to identify the owner and view, read paths with context, and exercise with a safe target.

## Goal

Compare both Registry views and capture a change to a disposable value. Identify the owner, view, permission and audit evidence for a key or value change. Observe a Registry write and verify a scheduled report under a known identity.

## Prerequisites

- One Windows member server or workstation with an elevated console.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Server editions and first lab](../../basics/docs/01-server-basics.md).
- [Registry value auditing](../../logging/docs/logging.md#614-registry-value-auditing) for the 4657 exercise.

## 1. Identify the Owner and View

**Registry views and consumers.**

```mermaid
flowchart TD
    A["Process or admin tool"] --> B["Registry API or PowerShell provider"]
    B --> H["Hive and logical key path"]
    H --> V{"Scope or architecture view"}
    V -->|Computer| M["HKLM"]
    V -->|User| U["HKCU maps to loaded user hive"]
    V -->|Redirected key on x64| R["32-bit or 64-bit registry view"]
    M --> S["Service and system configuration"]
    U --> P["User and app configuration"]
    R --> D["View-specific application data"]
    S --> X["Owner service reads configuration"]
    P --> X
    D --> X
```

### Root Scopes

| Root | Scope and backing data |
|---|---|
| **HKLM, HKEY_LOCAL_MACHINE** | Machine configuration. SYSTEM, SOFTWARE, SAM and SECURITY use separate files under `%SystemRoot%\System32\Config`. Use supported account and policy tools for protected data |
| **HKU, HKEY_USERS** | Loaded profiles by SID. `.DEFAULT` is the system default desktop context backed by DEFAULT. The default new user profile is separate |
| **HKCU, HKEY_CURRENT_USER** | Current process user's profile. Most settings come from NTUSER.DAT. Class registrations can involve `AppData\Local\Microsoft\Windows\UsrClass.dat` |
| **HKCR, HKEY_CLASSES_ROOT** | Merged classes view from machine and user software registrations. Inspect both origins when explaining file associations or COM activation |
| **HKCC, HKEY_CURRENT_CONFIG** | Current hardware configuration view under SYSTEM |

A key resembles a folder. A value has a name, type and data. The default value is unnamed. A **hive** [related keys stored as one logical unit] is loaded into a larger view. HKLM and HKCU are views, not single files to copy from a live system.

| View | Contents and common confusion |
|---|---|
| `HKLM\SYSTEM` | Hardware, services, boot configuration dependencies. `CurrentControlSet` points to the active numbered control set. Inspect `HKLM\SYSTEM\Select` when interpreting an offline SYSTEM hive. |
| `HKLM\SOFTWARE` | Machine application settings and policy. Selected areas have separate 32-bit and 64-bit views. |
| `HKLM\SAM`, `HKLM\SECURITY` | Protected account and local security information. Use supported administration tools. |
| `HKEY_USERS` | Loaded user hives by SID. An absent SID may mean a profile is unloaded. `.DEFAULT` is not the new-user template. |
| `HKCU` | Current user's view, mostly from NTUSER.DAT. Another account, including a scheduled task, can see different values. |
| `HKCR` | Combined user and machine class registrations for file associations and COM. Check the originating key before editing. |
| `HKCC` | Current hardware profile view. |

Machine hive files commonly reside under `%SystemRoot%\System32\Config`. User class settings can come from `AppData\Local\Microsoft\Windows\UsrClass.dat`. Transaction logs help recover consistent changes. Setting a Registry value updates its containing key's last-write timestamp. That is a key-level timestamp, not a per-value timestamp, and does not establish which value changed or who changed it. `REG_SZ` stores text, `REG_EXPAND_SZ` can contain variables, `REG_MULTI_SZ` stores several strings, `DWORD` and `QWORD` store 32 and 64 bit integers, `BINARY` holds bytes. An application expecting DWORD 1 may ignore the text "1".

### Hive Transaction Logs

A hive [related keys stored as one logical unit] can have transaction logs such as LOG1 and LOG2 for recovery of pending changes. These files do not provide a complete change history or a dependable operator identity. Preserve a consistent copy with associated logs during an authorized investigation. A key's last-write timestamp does not uniquely identify a changed value.

### Value Types

REG_SZ is text, REG_EXPAND_SZ holds references such as `%SystemRoot%`, REG_MULTI_SZ holds multiple strings, DWORD and QWORD hold 32-bit and 64-bit numbers, and REG_BINARY contains bytes with component-specific meaning. Compare kind and unexpanded data as well as display text. A missing value can cause the application to use a default different from an explicitly stored zero.

```powershell
# Inspect value kinds
$k = Get-Item 'HKLM:\SYSTEM\CurrentControlSet\Services\EventLog'
$k.GetValueNames() | ForEach-Object {
    [pscustomobject]@{Name=$_;Kind=$k.GetValueKind($_)}
}

# Query uninstall registry keys
reg.exe query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall" /reg:64
reg.exe query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall" /reg:32

# Check current user
whoami.exe /user
```

Compare the two queries on a 64-bit host. Selected software keys are redirected and others are shared. Virtualization can redirect certain denied legacy application writes into a per-user virtual store. It has eligibility restrictions and is unsuitable for new applications. A service running as SYSTEM sees its own HKCU. Check process architecture, identity and effective policy before declaring a value missing.

## 2. Compare 64-bit and 32-bit Views

Selected software keys are redirected and others are shared. Separately, virtualization can redirect certain denied legacy application writes into a per-user virtual store. It has eligibility restrictions and is unsuitable for new applications. A service running as SYSTEM sees its own HKCU. Check process architecture, identity and effective policy before declaring a value missing.

```powershell
# Inspect value kinds on a key
$k = Get-Item 'HKLM:\SYSTEM\CurrentControlSet\Services\EventLog'
$k.GetValueNames() | ForEach-Object {
    [pscustomobject]@{Name=$_; Kind=$k.GetValueKind($_)}
}

# Compare the two views on a 64-bit host
reg.exe query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall" /reg:64
reg.exe query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall" /reg:32

# Confirm the current identity
whoami.exe /user
```

## 3. Read Paths with Context

Unless otherwise marked the following paths are relative to HKLM. These are inspection points. Managed policy, runtime services, protected storage and version differences can change interpretation.

### Inspection Point Table

| Area | Key or branch | Independent evidence |
|---|---|---|
| **Startup** | `SOFTWARE\Microsoft\Windows\CurrentVersion\Run` and `RunOnce`, also HKCU | Compare publisher, approved software and next interactive sign-in |
| **User shell** | `SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon` | Compare shell and profile behavior with managed desktop baseline |
| **Service and driver** | `SYSTEM\CurrentControlSet\Services\<name>` | Check ImagePath, Start, ObjectName where present, `sc.exe qc` and 7040/7045 |
| **Security authority** | `SYSTEM\CurrentControlSet\Control\Lsa` | Compare authentication package configuration and NTLM policy with security baseline. Avoid reading protected secrets |
| **Kerberos** | `SYSTEM\CurrentControlSet\Control\Lsa\Kerberos\Parameters` and `SYSTEM\CurrentControlSet\Services\Kdc` | Compare log level, ticket events and role |
| **Defender** | `SOFTWARE\Policies\Microsoft\Windows Defender` | Confirm with Get-MpPreference, product state and 5007 |
| **Firewall** | `SOFTWARE\Policies\Microsoft\WindowsFirewall` | Query active firewall profiles and effective policy store |
| **Remote Desktop** | `SYSTEM\CurrentControlSet\Control\Terminal Server` and `WinStations\RDP-Tcp` below it | Compare fDenyTSConnections, UserAuthentication, service, listener and firewall |
| **PowerShell** | `SOFTWARE\Policies\Microsoft\Windows\PowerShell` and `SOFTWARE\Policies\Microsoft\PowerShellCore` | New process, relevant provider and 4103/4104 |
| **Event service** | `SYSTEM\CurrentControlSet\Services\EventLog` and `SOFTWARE\Microsoft\Windows\CurrentVersion\WINEVT\Channels` | Compare `wevtutil gl` with actual channel settings |
| **Audit and UAC** | `SYSTEM\CurrentControlSet\Control\Lsa`, `SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System` | Check SCENoApplyLegacyAuditPolicy and EnableLUA where present. Confirm with auditpol and token |
| **DNS** | `SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\<GUID>` | Compare effective adapters, DHCP and name resolution policy |
| **Proxy** | HKCU `Software\Microsoft\Windows\CurrentVersion\Internet Settings` | Compare user proxy with `netsh winhttp show proxy` for services |
| **Certificate stores** | `SOFTWARE\Microsoft\SystemCertificates` and user counterpart | Check `Cert:\LocalMachine` and `Cert:\CurrentUser` separately |
| **Program overrides** | `SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options` and sibling `Windows` for AppInit settings | Review approved debugging and compatibility tooling before alerting |
| **COM registrations** | `SOFTWARE\Classes\CLSID` and user counterpart | Compare both views, approved binary and signature |
| **Updates and software** | `SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate` and `SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall` | Compare service logs and inventory. An uninstall entry alone cannot prove execution |
| **Devices** | `SYSTEM\CurrentControlSet\Enum\USB` and `USBSTOR` | Compare device IDs, SetupAPI and 6416. Presence does not establish file transfer |
| **Networks** | `SOFTWARE\Microsoft\Windows NT\CurrentVersion\NetworkList\Profiles` | Compare NetworkProfile events and adapter state before attributing a connection |

#### Why attackers target startup entries

Windows can launch configured applications when a user signs in. Run entries represent recurring logon startup, while RunOnce entries are intended for one-time execution with documented exceptions. A user-writable entry can allow unwanted software to start again at a later sign-in. Machine-wide placement does not automatically grant administrator privileges: execution typically inherits the signing-in user's context. Legitimate software also uses these keys.

Inspect, without creating or changing any startup entry, from the intended user's session. On a 64-bit system compare both supported registry views where relevant.

```powershell
reg.exe query 'HKCU\Software\Microsoft\Windows\CurrentVersion\Run'
reg.exe query 'HKCU\Software\Microsoft\Windows\CurrentVersion\RunOnce'
reg.exe query 'HKLM\Software\Microsoft\Windows\CurrentVersion\Run' /reg:64
reg.exe query 'HKLM\Software\Microsoft\Windows\CurrentVersion\Run' /reg:32
```

A missing key can be normal. Use Sysinternals Autoruns (Logon tab) to review publisher, path and signature against an approved inventory. In an audited environment, Sysmon 12/13/14 can report registry object creation/deletion, value set and rename when configured; Security 4657 requires Registry auditing and a matching SACL. Later correlate a startup program with Sysmon 1 or Security 4688 when process recording was enabled. The key's last-write time changes when a value is set, but does not tell you which value changed, who changed it or whether the application ran. Preserve evidence before any approved cleanup.

References: [Run and RunOnce](https://learn.microsoft.com/en-us/windows/win32/setupapi/run-and-runonce-registry-keys), [RegQueryInfoKey](https://learn.microsoft.com/en-us/windows/win32/api/winreg/nf-winreg-regqueryinfokeya), [Autoruns](https://learn.microsoft.com/en-us/sysinternals/downloads/autoruns), [Sysmon](https://learn.microsoft.com/en-us/sysinternals/downloads/sysmon).

## 4. Exercise with a Safe Target

### Using the 4657 Lab

Use only the disposable key in [the 4657 lab](../../logging/docs/logging.md#614-registry-value-auditing). Inspect `(Get-Acl $testKey).Access` and, with the right to read auditing, `(Get-Acl $testKey -Audit).Audit`. A value write uses the key's Set Value permission. An audited permissions change can produce 4670. A SACL change can produce 4907 with the relevant Audit Policy Change coverage. Verify the event's object name and outcome.

```powershell
# Check access rules
(Get-Acl $testKey).Access | Select-Object IdentityReference, RegistryRights, AccessControlType, IsInherited

# Check audit rules (requires right to read auditing)
(Get-Acl $testKey -Audit).Audit | Select-Object IdentityReference, RegistryRights, AccessControlType
```

### Observe one change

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

## 5. Services

Read the saved service key with `Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time'`. Compare the program path with the running process. Use supported service controls for changes. Follow [Windows services configuration](../../services/docs/services-complete.md#33-where-configuration-lives) to check startup, account rights, time accuracy and event history.

## 6. Task Scheduler Exercise

A task can read another user's Registry settings. Compare the signed-in account with the identity recorded in the output. The [scheduled report exercise](../../scheduled-tasks/docs/scheduled-tasks-complete.md) covers folder permissions, registration, timed and manual runs, XML, Security auditing and cleanup. Use its unique task name throughout.

## 7. Group Policy Preferences and Registry

For Group Policy Preferences use **Computer Configuration → Preferences → Windows Settings → Registry** on a test OU. Create an Update action setting a harmless string on that disposable key.

1. Record the value before refresh.
2. Apply the GPO and compare 4657 and Sysmon 13 with the GroupPolicy activity.
3. Compare Defender DeviceRegistryEvents if available.
4. The actor can be the policy service. Use the GPO change record to identify the administrator.
5. A preference can leave the value behind after unlinking. Remove the test item, restore the old value and verify another refresh.
6. Avoid Replace on shared keys.

## Registry architecture, tools and safe configuration

Registry is a database organized as hives [persisted groups of keys]. Root names are views, not all separate disk files: HKCU maps to the currently loaded user hive under HKU, HKCR merges machine and user Classes views, HKCC reflects a current hardware profile. HKLM\SYSTEM contains computer/system settings (CurrentControlSet defines the active view). HKLM\SOFTWARE contains OS/application settings. SECURITY and SAM contain protected material: do not copy, load or extract them. NTUSER.DAT contains per-user settings. Configuration Manager keeps hive state and transaction data; supported Registry APIs and providers update it. Registry ACLs are separate from file system ACLs.

| Interface | Use | Caveat |
|---|---|---|
| regedit.exe | GUI edit, export, permissions | review exact key and correct view |
| reg.exe | query/add/delete/export/import/compare | /reg:32 or /reg:64 as applicable; use exact named value |
| PowerShell Registry provider | Get-Item, Get-ChildItem, Get-ItemProperty, New-ItemProperty, Set-ItemProperty, Remove-ItemProperty | keys are items, values are properties; -LiteralPath where supported |
| .NET RegistryKey | explicit RegistryView and ValueKind | close handles; 32/64 views differ |
| GPO Preferences | managed Registry configuration | policy refresh may reapply; preference removal behavior depends on settings |

String REG_SZ, expandable REG_EXPAND_SZ, DWORD (32-bit), QWORD (64-bit), MULTI_SZ (string array), BINARY and NONE are different value types. Expansion and interpretation are consumer-specific. Not every change applies immediately: application reload, service restart or reboot may be required. Avoid direct modifications to TaskCache, SCM service configuration or policies managed by another owner.

### Lab: exact key, value lifecycle and rollback

Use ordinary Windows PowerShell, not elevated; choose unique private HKCU key. Do not import a large exported subtree over current settings.

```powershell
$key = 'HKCU:\Software\Handbook-' + [guid]::NewGuid().ToString('N')
New-Item -Path $key -ErrorAction Stop | Out-Null
try {
    New-ItemProperty -LiteralPath $key -Name IntervalSeconds -PropertyType DWord -Value 30 -ErrorAction Stop
    New-ItemProperty -LiteralPath $key -Name InputPaths -PropertyType MultiString -Value @('C:\Temp','C:\Reports') -ErrorAction Stop
    Get-ItemProperty -LiteralPath $key
    (Get-Item -LiteralPath $key).GetValueKind('IntervalSeconds')
    Set-ItemProperty -LiteralPath $key -Name IntervalSeconds -Value 60 -ErrorAction Stop
    Get-ItemPropertyValue -LiteralPath $key -Name IntervalSeconds
    Get-Acl -LiteralPath $key | Format-List Owner,Access
    Remove-ItemProperty -LiteralPath $key -Name IntervalSeconds -ErrorAction Stop
} finally {
    # Only the GUID-named newly created lab key, not the Software parent.
    Remove-Item -LiteralPath $key -ErrorAction Stop
}
Test-Path -LiteralPath $key
```

For existing managed keys, capture before state and type, distinguish absent value from present zero, back up relevant config and document restoring absence vs old value. A .reg export does not capture every security setting and does not undo extra keys introduced later. Audit Registry plus SACL where required; compare Security 4657 and provider-specific evidence, not just Registry values. Use Procmon filters from [tools](../../tools/docs/sysinternals.md) when trying to learn which key a process reads.

Refs: [Registry](https://learn.microsoft.com/windows/win32/sysinfo/registry), [Registry provider](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_registry_provider), [reg commands](https://learn.microsoft.com/windows-server/administration/windows-commands/reg).

## Verify

- The key owner, view and permission are recorded before any change.
- Both 64-bit and 32-bit views are compared where redirection applies.
- A value write produces the expected 4657 event with the correct object name and outcome.
- A permission change produces 4670 where audited.
- A SACL change produces 4907 where audited.
- The disposable test key is restored or removed after testing.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Value appears missing | Wrong view (64 vs 32), wrong identity, or virtualization redirect | Compare `/reg:64` and `/reg:32`, check `whoami /user` |
| No 4657 for a known write | Audit Object Access not enabled, or SACL missing on the key | `auditpol /get /subcategory:"Registry"`, check `(Get-Acl $key -Audit).Audit` |
| 4657 shows wrong actor | Policy service or SYSTEM wrote the value | Compare GPO change record, check the subject SID in the event |
| Value reverts after change | GPO preference overwrites local setting | Check Group Policy Results, unlink the test GPO, restore the value |
| Key last-write time changed, but which value? | Setting a value updates its containing key’s last-write time; there is no separate per-value timestamp in that field | Compare value-specific audit records, snapshots and process evidence |
| Task runs manually only | Missing interactive session or batch right | Check the task principal and trigger conditions. |

## References

- [Registry hives](https://learn.microsoft.com/en-us/windows/desktop/SysInfo/registry-hives) · Microsoft
- [Registry redirector](https://learn.microsoft.com/en-us/windows/desktop/WinProg64/registry-redirector) · Microsoft
- [Registry virtualization](https://learn.microsoft.com/en-us/windows/win32/sysinfo/registry-virtualization) · Microsoft
- [Autoruns](https://learn.microsoft.com/en-us/sysinternals/downloads/autoruns) · Microsoft
- [File system redirector](https://learn.microsoft.com/en-us/windows/desktop/winprog64/file-system-redirector) · Microsoft
- Related lesson: [Users, groups and permissions](../../accounts/docs/accounts-complete.md).
- [Windows course map](../../overview/docs/overview-complete.md) · [Windows logging book](../../logging/docs/logging.md]
