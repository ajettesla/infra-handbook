# 07 · Inventory local access and resources

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Inventory local accounts, groups, services, scheduled tasks, network configuration and storage on a member VM. Follow a system volume from disk number to partition and file system.

## Prerequisites

- One Windows member server or workstation with a 64-bit session.
- [Windows lab overview](../../overview/docs/00-index.md) and [06 · Handle errors and preview changes](06-errors.md).

## Steps

Use a 64-bit session on a member VM. Local accounts live in the local account database. A domain controller has a different identity model. The built-in Administrators SID [security identifier] is stable across display languages.

### 1. Inventory local accounts

```powershell
Get-LocalUser | Select-Object Name, Enabled, LastLogon
```

`Get-LocalUser` lists all local accounts. Compare `Name`, `Enabled` and `LastLogon` with the expected accounts. A domain controller uses a different identity model and may not have local accounts in the same way.

### 2. Inspect the Administrators group

```powershell
$group = Get-LocalGroup -SID 'S-1-5-32-544'
Get-LocalGroupMember -Group $group | Select-Object Name, ObjectClass, PrincipalSource
```

The built-in Administrators group has the stable SID `S-1-5-32-544`. `Get-LocalGroupMember` shows the members and their principal source. Compare the output with the expected group membership.

### 3. Inspect services

```powershell
Get-CimInstance Win32_Service | Select-Object -First 6 Name, StartName, StartMode, State
```

`Get-CimInstance Win32_Service` lists services. Compare `StartName` with the account signed in to the console. A service may run as `LocalSystem`, `LocalService`, `NetworkService` or a domain account.

### 4. Inspect scheduled tasks

```powershell
Get-ScheduledTask | Group-Object State
```

`Get-ScheduledTask` lists all scheduled tasks. `Group-Object State` shows how many tasks are in each state. Compare the counts with the expected task states.

### 5. Inspect network configuration

```powershell
Get-NetIPConfiguration
```

`Get-NetIPConfiguration` shows the IP configuration for all network adapters. Compare the output with the expected network settings.

### 6. Inspect folder permissions

```powershell
Get-Acl -LiteralPath $env:TEMP | Select-Object Owner, AccessToString
```

`Get-Acl` shows the access control list for a folder. Compare `Owner` and `AccessToString` with the expected permissions. For access errors, retain the exact failed operation in the inventory.

### 7. Inspect storage

```powershell
.\02-windows\storage\scripts\Get-StorageInventory.ps1
```

The storage inventory script follows a system volume from disk number to partition and file system. Offline and reserved partitions can have no drive letter. Check that a system volume can be followed from disk number to partition and file system.

## Verify

- Local accounts are listed with `Name`, `Enabled` and `LastLogon`.
- The Administrators group is identified by SID `S-1-5-32-544`.
- Services are listed with `StartName`, `StartMode` and `State`.
- Scheduled tasks are grouped by state.
- Network configuration is displayed for all adapters.
- Folder permissions are displayed with `Owner` and `AccessToString`.
- Storage inventory follows a system volume from disk to partition to file system.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| `Get-LocalUser` returns nothing | Domain controller or wrong identity model | Check `Get-CimInstance Win32_ComputerSystem` for domain role |
| Administrators group not found | Wrong SID or localized display name | Compare `Get-LocalGroup -SID 'S-1-5-32-544'` with the expected group |
| Service start name mismatch | Service runs as a different account | Compare `StartName` with the console account |
| Scheduled task count wrong | Tasks not registered or wrong state | Check `Get-ScheduledTask` output and task registration |
| Network configuration empty | Adapter disabled or not configured | Check `Get-NetAdapter` and adapter state |
| Storage inventory fails | Script not found or wrong path | Check the script path and permissions |

## References

- [Get-LocalUser](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.localaccounts/get-localuser) · Microsoft
- [Get-LocalGroupMember](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.localaccounts/get-localgroupmember) · Microsoft
- [Get-CimInstance Win32_Service](https://learn.microsoft.com/en-us/windows/win32/cimwin32prov/win32-service) · Microsoft
- [Get-ScheduledTask](https://learn.microsoft.com/en-us/powershell/module/psscheduledtask/get-scheduledtask) · Microsoft
- [Get-NetIPConfiguration](https://learn.microsoft.com/en-us/powershell/module/nettcpip/get-netipconfiguration) · Microsoft
- [Get-Acl](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.security/get-acl) · Microsoft
- Continue with [08 · Remote work, sessions and the second hop](08-remoting.md).
- [Course index](00-index.md)