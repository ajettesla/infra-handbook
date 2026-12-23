# Windows Registry: Services and Security Reference

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

This chapter provides a complete guide to the Windows Registry, from understanding its hierarchy and value types to observing writes and capturing audit evidence (4657). Learn how to identify the owner and view, read paths with context, and exercise with a safe target.

## 1. Identify the Owner and View

### Root Scopes

| Root | Scope and backing data |
|---|---|
| **HKLM, HKEY_LOCAL_MACHINE** | Machine configuration. SYSTEM, SOFTWARE, SAM and SECURITY use separate files under `%SystemRoot%\System32\Config`. Use supported account and policy tools for protected data |
| **HKU, HKEY_USERS** | Loaded profiles by SID. `.DEFAULT` is the system default desktop context backed by DEFAULT. The default new user profile is separate |
| **HKCU, HKEY_CURRENT_USER** | Current process user's profile. Most settings come from NTUSER.DAT. Class registrations can involve `AppData\Local\Microsoft\Windows\UsrClass.dat` |
| **HKCR, HKEY_CLASSES_ROOT** | Merged classes view from machine and user software registrations. Inspect both origins when explaining file associations or COM activation |
| **HKCC, HKEY_CURRENT_CONFIG** | Current hardware configuration view under SYSTEM |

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

## 2. Read Paths with Context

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
| **Event service** | `SYSTEM\CurrentControlSet\Services\EventLog` and `SOFTWARE\Microsoft\Windows\CurrentVersion\WINEVT\Channels` | Compare `wevtul gl` with actual channel settings |
| **Audit and UAC** | `SYSTEM\CurrentControlSet\Control\Lsa`, `SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System` | Check SCENoApplyLegacyAuditPolicy and EnableLUA where present. Confirm with auditpol and token |
| **DNS** | `SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\<GUID>` | Compare effective adapters, DHCP and name resolution policy |
| **Proxy** | HKCU `Software\Microsoft\Windows\CurrentVersion\Internet Settings` | Compare user proxy with `netsh winhttp show proxy` for services |
| **Certificate stores** | `SOFTWARE\Microsoft\SystemCertificates` and user counterpart | Check `Cert:\LocalMachine` and `Cert:\CurrentUser` separately |
| **Program overrides** | `SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options` and sibling `Windows` for AppInit settings | Review approved debugging and compatibility tooling before alerting |
| **COM registrations** | `SOFTWARE\Classes\CLSID` and user counterpart | Compare both views, approved binary and signature |
| **Updates and software** | `SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate` and `SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall` | Compare service logs and inventory. An uninstall entry alone cannot prove execution |
| **Devices** | `SYSTEM\CurrentControlSet\Enum\USB` and `USBSTOR` | Compare device IDs, SetupAPI and 6416. Presence does not establish file transfer |
| **Network** | `SOFTWARE\Microsoft\Windows NT\CurrentVersion\NetworkList\Profiles` | Compare NetworkProfile events and adapter state before attributing a connection |

## 3. Exercise with a Safe Target

### Using the 4657 Lab

Use only the disposable key in [the 4657 lab](../../logging/docs/00-index.md#614-registry-value-auditing). Inspect `(Get-Acl $testKey).Access` and, with the right to read auditing, `(Get-Acl $testKey -Audit).Audit`. A value write uses the key's Set Value permission. An audited permissions change can produce 4670. A SACL change can produce 4907 with the relevant Audit Policy Change coverage. Verify the event's object name and outcome.

### Group Policy Preferences

For Group Policy Preferences use **Computer Configuration → Preferences → Windows Settings → Registry** on a test OU. Create an Update action setting a harmless string on that disposable key. Record the value before refresh, compare 4657 and Sysmon 13 with the GroupPolicy activity, and compare Defender DeviceRegistryEvents if available. The actor can be the policy service. Use the GPO change record to identify the administrator. A preference can leave the value behind after unlinking. Remove the test item, restore the old value and verify another refresh. Avoid Replace on shared keys.

## Sources and Next Steps

- [Registry hives](https://learn.microsoft.com/en-us/windows/desktop/SysInfo/registry-hives) · Microsoft
- [Registry redirector](https://learn.microsoft.com/en-us/windows/desktop/WinProg64/registry-redirector) · Microsoft
- [Registry virtualization](https://learn.microsoft.com/en-us/windows/win32/sysinfo/registry-virtualization) · Microsoft
- [Autoruns](https://learn.microsoft.com/en-us/sysinternals/downloads/autoruns) · Microsoft
- [File system redirector](https://learn.microsoft.com/en-us/windows/desktop/winprog64/file-system-redirector) · Microsoft
- [Windows course map](../../overview/docs/01-course-map.md] · [Windows logging book](../../logging/docs/00-index.md]

---

*This chapter consolidates and expands upon the following source materials:*
- *07-registry-services-and-tasks.md: Registry hierarchy, value types, observing changes, services, task scheduler*
- *08-security-reference.md: Registry paths by area, value types, exercise with safe target*