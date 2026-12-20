# 07 · Inventory local access and resources

> **Draft lab** · Windows 11 or Server 2022 · Run from the checkout root · Live test pending

Use a 64-bit session on a member VM. Local accounts live in the local account database. A domain controller has a different identity model. The built-in Administrators SID [security identifier] is stable across display languages.

## Lab

```powershell
Get-LocalUser | Select-Object Name,Enabled,LastLogon
$group = Get-LocalGroup -SID 'S-1-5-32-544'
Get-LocalGroupMember -Group $group | Select-Object Name,ObjectClass,PrincipalSource
Get-CimInstance Win32_Service | Select-Object -First 6 Name,StartName,StartMode,State
Get-ScheduledTask | Group-Object State
Get-NetIPConfiguration
Get-Acl -LiteralPath $env:TEMP | Select-Object Owner,AccessToString
.\02-windows\storage\scripts\Get-StorageInventory.ps1
```

## Read the result and recover

Check that a system volume can be followed from disk number to partition and file system. Offline and reserved partitions can have no drive letter. Compare the service identity with the account signed in to the console. For access errors, retain the exact failed operation in the inventory. A failed query says nothing about how many users exist. Follow [accounts](../../accounts/docs/05-accounts-and-permissions.md) and [storage](../../storage/docs/06-storage-and-shares.md) for changes.

## Reference

[Technical documentation](https://learn.microsoft.com/en-us/windows-server/storage/storage-spaces/overview)

[Course index](00-index.md) · [06 · Handle errors and preview changes](06-errors.md) · [08 · Remote work, sessions and the second hop](08-remoting.md)
