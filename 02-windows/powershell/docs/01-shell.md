# 01 · Choose the shell and find commands

> **Draft lab** · Windows 11 or Server 2022 · Run from the checkout root · Live test pending

Windows Terminal displays sessions. The executable decides which engine and modules run. Windows PowerShell 5.1 uses powershell.exe, while newer releases use pwsh.exe. Run this in each available engine from a clean window started with -NoProfile.

## Lab

```powershell
$PSVersionTable.PSVersion
$PSVersionTable.PSEdition
$PSHOME
$PROFILE | Select-Object *
Get-Command Get-Process -All | Select-Object Name,CommandType,Source
Get-Command -Verb Get -Noun '*Event*'
Get-Help Get-WinEvent -Examples
Get-Module -ListAvailable | Sort-Object Name | Select-Object -First 10 Name,Version,Path
```

## Read the result and recover

Compare engine paths and command sources. A profile [startup script] can create an alias that hides a command. Use `Get-Command name -All` to see resolution order. Lack of local help can mean the offline help files are missing. Use the matching Microsoft Learn version. If a role command is absent, check the matching management tools and module compatibility before installing anything. No machine settings change.

## Reference

[Technical documentation](https://learn.microsoft.com/en-us/powershell/scripting/whats-new/differences-from-windows-powershell)

[Course index](00-index.md) · [02 · Keep objects through the pipeline](02-objects.md)
