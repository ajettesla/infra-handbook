# 01 · Choose the shell and find commands

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Compare engine paths and command sources. Identify which PowerShell version runs a command and where it comes from.

## Prerequisites

- One Windows member server or workstation with Windows PowerShell 5.1 and optionally PowerShell 7.
- [Windows lab overview](../../overview/docs/00-index.md) and [Server editions and first lab](../../basics/docs/01-server-basics.md).

## Steps

Windows Terminal displays sessions. The executable decides which engine and modules run. Windows PowerShell 5.1 uses powershell.exe, while newer releases use pwsh.exe. Run this in each available engine from a clean window started with -NoProfile.

### 1. Identify the running engine

```powershell
$PSVersionTable.PSVersion
$PSVersionTable.PSEdition
$PSHOME
$PROFILE | Select-Object *
```

Compare the version, edition and home directory. Windows PowerShell 5.1 uses .NET Framework. PowerShell 7 uses .NET Core or .NET 5+. The `$PROFILE` variable shows the startup script paths. A profile can create an alias that hides a command or change the execution policy.

### 2. Find command sources

```powershell
Get-Command Get-Process -All | Select-Object Name, CommandType, Source
Get-Command -Verb Get -Noun '*Event*'
Get-Help Get-WinEvent -Examples
```

`Get-Command -All` shows the resolution order. A profile alias, function or module can override a built-in command. `Get-Command -Verb Get -Noun '*Event*'` lists all commands that retrieve events. `Get-Help` with `-Examples` shows practical usage.

### 3. Inspect available modules

```powershell
Get-Module -ListAvailable | Sort-Object Name | Select-Object -First 10 Name, Version, Path
```

Compare module paths and versions. A role command may be absent if the matching management tools are not installed. Check module compatibility before installing anything.

## Verify

- The engine version, edition and home directory are recorded for each shell.
- Command sources are compared across engines.
- The resolution order shows which command runs first.
- Available modules and versions are inspected.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Command behaves differently in 5.1 vs 7 | Module compatibility or .NET version difference | Compare `Get-Command -All`, module versions, and `$PSVersionTable` |
| Profile alias hides a command | Startup script creates an alias | `Get-Command name -All`, check `$PROFILE` paths |
| Help is missing | Offline help files not installed | Use `Get-Help -Online` or Microsoft Learn |
| Role command not found | Management tools not installed | Check `Get-Module -ListAvailable`, install matching RSAT or role tools |

## References

- [Differences between Windows PowerShell and PowerShell](https://learn.microsoft.com/en-us/powershell/scripting/whats-new/differences-from-windows-powershell) · Microsoft
- [About Command Execution Order](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_command_execution_order) · Microsoft
- Continue with [02 · Keep objects through the pipeline](02-objects.md).
- [Course index](00-index.md)