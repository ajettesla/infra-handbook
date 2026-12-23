# PowerShell for Windows Administrators

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

This comprehensive PowerShell course combines all 13 lessons into a single reference. Each lesson builds on the previous ones, progressing from basic shell identification to advanced execution contexts.

---

## Lesson 01: Choose the shell and find commands

### Goal

Compare engine paths and command sources. Identify which PowerShell version runs a command and where it comes from.

### Prerequisites

- One Windows member server or workstation with Windows PowerShell 5.1 and optionally PowerShell 7.
- [Windows lab overview](../../overview/docs/00-index.md) and [Server editions and first lab](../../basics/docs/01-server-basics.md).

### Steps

Windows Terminal displays sessions. The executable decides which engine and modules run. Windows PowerShell 5.1 uses powershell.exe, while newer releases use pwsh.exe. Run this in each available engine from a clean window started with -NoProfile.

#### 1. Identify the running engine

```powershell
$PSVersionTable.PSVersion
$PSVersionTable.PSEdition
$PSHOME
$PROFILE | Select-Object *
```

Compare the version, edition and home directory. Windows PowerShell 5.1 uses .NET Framework. PowerShell 7 uses .NET Core or .NET 5+. The `$PROFILE` variable shows the startup script paths. A profile can create an alias that hides a command or change the execution policy.

#### 2. Find command sources

```powershell
Get-Command Get-Process -All | Select-Object Name, CommandType, Source
Get-Command -Verb Get -Noun '*Event*'
Get-Help Get-WinEvent -Examples
```

`Get-Command -All` shows the resolution order. A profile alias, function or module can override a built-in command. `Get-Command -Verb Get -Noun '*Event*'` lists all commands that retrieve events. `Get-Help` with `-Examples` shows practical usage.

#### 3. Inspect available modules

```powershell
Get-Module -ListAvailable | Sort-Object Name | Select-Object -First 10 Name, Version, Path
```

Compare module paths and versions. A role command may be absent if the matching management tools are not installed. Check module compatibility before installing anything.

### Verify

- The engine version, edition and home directory are recorded for each shell.
- Command sources are compared across engines.
- The resolution order shows which command runs first.
- Available modules and versions are inspected.

### Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Command behaves differently in 5.1 vs 7 | Module compatibility or .NET version difference | Compare `Get-Command -All`, module versions, and `$PSVersionTable` |
| Profile alias hides a command | Startup script creates an alias | `Get-Command name -All`, check `$PROFILE` paths |
| Help is missing | Offline help files not installed | Use `Get-Help -Online` or Microsoft Learn |
| Role command not found | Management tools not installed | Check `Get-Module -ListAvailable`, install matching RSAT or role tools |

### References

- [Differences between Windows PowerShell and PowerShell](https://learn.microsoft.com/en-us/powershell/scripting/whats-new/differences-from-windows-powershell) · Microsoft
- [About Command Execution Order](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_command_execution_order) · Microsoft

---

## Lesson 02: Keep objects through the pipeline

### Goal

Sort actual numbers, not display strings. Inspect object properties and preserve structured data through the pipeline.

### Prerequisites

- One Windows member server or workstation with Windows PowerShell 5.1 or PowerShell 7.
- [Windows lab overview](../../overview/docs/00-index.md) and [Lesson 01](#lesson-01-choose-the-shell-and-find-commands).

### Steps

A pipeline [sequence passing results between commands] normally passes typed objects. Display formatting is a final step. Sorting strings that contain sizes produces a different order from sorting actual numbers.

#### 1. Inspect object properties

```powershell
$p = Get-Process
$p | Get-Member -MemberType Property | Select-Object -First 8
```

`Get-Member` shows the properties and methods available on the object type. `Process` objects have properties like `WorkingSet64`, `PagedMemorySize64`, `CPU` and `StartTime`. These are typed values, not strings.

#### 2. Sort by actual numbers

```powershell
$rows = $p | Where-Object WorkingSet64 -gt 0 |
    Sort-Object WorkingSet64 -Descending |
    Select-Object -First 8 Name, Id, @{Name='MiB'; Expression={[math]::Round($_.WorkingSet64/1MB, 1)}}
$rows | Format-Table -AutoSize
```

The calculated `MiB` property still holds a number. `Format-Table` is a display step, not a data transformation. Sorting strings like `"1,234 MiB"` produces alphabetical order, not numeric order.

#### 3. Group and count

```powershell
$p | Group-Object ProcessName | Sort-Object Count -Descending | Select-Object -First 5 Count, Name
```

`Group-Object` creates groups based on a property. Each group has a `Count` property and a `Name` property. The original objects are preserved inside each group.

#### 4. Export structured data

```powershell
$rows | ConvertTo-Json -Depth 3
$rows | ConvertTo-Csv -NoTypeInformation
$rows | Export-Csv -Path "$env:TEMP\processes.csv" -NoTypeInformation
```

`ConvertTo-Json` and `ConvertTo-Csv` preserve the structured data. `Export-Csv` writes to a file. Use `-NoTypeInformation` to avoid the type header line.

### Verify

- The calculated `MiB` property holds a number, not a formatted string.
- Sorting by `WorkingSet64` produces numeric order.
- `Group-Object` counts match the original captured list.
- Exported JSON or CSV preserves the original fields.

### Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Sort order looks wrong | Sorting strings instead of numbers | Compare `$rows[0].GetType()` with `($rows | Format-Table | Select-Object -First 1).GetType()` |
| Calculated property lost after export | Formatted output exported instead of objects | Use `ConvertTo-Json` or `Export-Csv` before formatting |
| Process list changes between reads | Processes exit or start between snapshots | Take a fresh snapshot with `$p = Get-Process` before each comparison |
| `Group-Object` count seems wrong | Grouping on a property that changes | Check the grouping property and inspect individual groups |

### References

- [About Pipelines](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_pipelines) · Microsoft
- [About Calculated Properties](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_calculated_properties) · Microsoft

---

## Lesson 03: Build structured results with functions

### Goal

Write a function that accepts a hashtable and returns one custom object per entry. Distinguish a missing sample from zero.

### Prerequisites

- One Windows member server or workstation with Windows PowerShell 5.1 or PowerShell 7.
- [Windows lab overview](../../overview/docs/00-index.md) and [Lesson 02](#lesson-02-keep-objects-through-the-pipeline).

### Steps

Use an array for ordered items and a hashtable [key and value collection] for lookups. Single quotes keep literal text. Double quotes expand variables. A function's local variables normally disappear on return, while any success output becomes part of its result.

#### 1. Define a function with typed parameters

```powershell
function Measure-LabSpace {
    param([hashtable]$Free, [int]$Limit = 10)
    foreach ($name in @($Free.Keys | Sort-Object)) {
        $value = $Free[$name]
        if ($null -eq $value) { $state = 'Unknown' }
        elseif ($value -lt $Limit) { $state = 'Low' }
        else { $state = 'OK' }
        [pscustomobject]@{Volume=$name; FreeGiB=$value; State=$state}
    }
}
```

The function accepts a hashtable and an optional integer limit. Each iteration emits one `[pscustomobject]`. The `$null -eq $value` check distinguishes a missing sample from zero.

#### 2. Call the function and inspect results

```powershell
$data = @(Measure-LabSpace -Free @{Data=9; Logs=10; Archive=$null})
$data
```

Wrap the call in `@()` to ensure the result is always an array, even when the function returns a single object. The `Data` volume should be `Low` (9 < 10), `Logs` should be `OK` (10 is not < 10), and `Archive` should be `Unknown` ($null).

#### 3. Test boundary values

```powershell
Measure-LabSpace -Free @{Zero=0; Exact=10; Over=11} -Limit 10
```

Expect `Low`, `OK` and `OK` respectively. The exact boundary 10 is `OK` because the condition is `-lt` (less than), not `-le` (less than or equal).

#### 4. Round-trip through JSON

```powershell
$data | ConvertTo-Json | ConvertFrom-Json | Where-Object State -eq 'Unknown'
```

JSON serialization preserves the custom object properties. The `Where-Object` filter confirms the `Unknown` state survived the round-trip.

#### 5. Use Write-Verbose for diagnostics

```powershell
function Measure-LabSpaceVerbose {
    param([hashtable]$Free, [int]$Limit = 10)
    foreach ($name in @($Free.Keys | Sort-Object)) {
        Write-Verbose "Checking volume: $name"
        $value = $Free[$name]
        if ($null -eq $value) { $state = 'Unknown' }
        elseif ($value -lt $Limit) { $state = 'Low' }
        else { $state = 'OK' }
        [pscustomobject]@{Volume=$name; FreeGiB=$value; State=$state}
    }
}
Measure-LabSpaceVerbose -Free @{Data=9; Logs=10} -Verbose
```

`Write-Verbose` output goes to the verbose stream, not the success stream. Callers can count only result objects. Use `-Verbose` to see diagnostics.

### Verify

- The function returns one custom object per hashtable entry.
- `Data=9` produces `Low`, `Logs=10` produces `OK`, `Archive=$null` produces `Unknown`.
- Boundary test with `Zero=0`, `Exact=10`, `Over=11` produces `Low`, `OK`, `OK`.
- JSON round-trip preserves the `State` property.
- `Write-Verbose` output does not appear in the success stream.

### Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Function returns nothing | All entries filtered out or no output emitted | Check the `foreach` loop and confirm at least one entry exists |
| `Unknown` state not produced | `$null` check missing or wrong | Compare `$null -eq $value` with `$value -eq $null` |
| Boundary 10 shows `Low` | Using `-le` instead of `-lt` | Check the comparison operator |
| JSON loses `State` property | Property name case or serialization issue | Compare `ConvertTo-Json` output with the original object |
| Verbose output appears in results | Using `Write-Output` instead of `Write-Verbose` | Check the diagnostic stream |

### References

- [About Functions](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_functions) · Microsoft
- [About Common Parameters](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_commonparameters) · Microsoft

---

## Lesson 04: Work with paths, Registry and certificates

### Goal

Use the file system, Registry and certificate store providers through a common interface. Handle literal paths, CSV type conversion and encoding differences.

### Prerequisites

- One Windows member server or workstation with Windows PowerShell 5.1 or PowerShell 7.
- [Windows lab overview](../../overview/docs/00-index.md) and [Lesson 03](#lesson-03-build-structured-results-with-functions).

### Steps

A provider [adapter exposing a store as named paths] gives the file system, Registry, environment and certificate store a common interface. Properties and permissions differ by store. The example writes only a new temporary file.

#### 1. Inspect available providers

```powershell
Get-PSDrive | Select-Object Name, Provider
```

`Get-PSDrive` shows the drives and their providers. Common providers include `FileSystem`, `Registry`, `Environment`, `Certificate`, `Function`, `Variable` and `Alias`. Each provider has different properties and permissions.

#### 2. Read Registry values

```powershell
Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' |
    Select-Object ProductName, CurrentBuild
```

Registry paths use the `HKLM:` or `HKCU:` prefix. `Get-ItemProperty` returns the values as properties on a single object. Compare `CurrentBuild` with the expected OS build.

#### 3. Inspect the certificate store

```powershell
Get-ChildItem Cert:\CurrentUser\My | Select-Object NotAfter, HasPrivateKey
```

The certificate store provider uses `Cert:\` followed by the store location. `CurrentUser\My` is the personal certificate store for the current user. `NotAfter` shows the expiry date and `HasPrivateKey` indicates whether the private key is present.

#### 4. Write and read a CSV file

```powershell
$f = Join-Path $env:TEMP ("report-[{0}].csv" -f [guid]::NewGuid())
try {
    Get-Process | Select-Object -First 3 Name, Id |
        Export-Csv -LiteralPath $f -NoTypeInformation -Encoding UTF8 -NoClobber
    Import-Csv -LiteralPath $f | ForEach-Object { [int]$_.Id }
} finally {
    if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f }
}
```

The file name contains brackets `[` and `]`, which have wildcard meaning under `Path`. Use `LiteralPath` to treat them as literal characters. `Export-Csv` writes the objects as CSV rows. `Import-Csv` reads them back, but all values come back as strings. Convert with `[int]$_.Id` before numeric comparison.

#### 5. Understand encoding differences

```powershell
# Check the encoding used
$bytes = [System.IO.File]::ReadAllBytes($f)
$bytes[0..2] -join ','
```

Windows PowerShell 5.1 uses UTF-16LE by default for `Export-Csv`. PowerShell 7 uses UTF-8 without BOM by default. A byte order mark (BOM) is the three bytes `239,187,191` at the start of a UTF-8 file. Check an accented sample through the downstream parser to confirm encoding compatibility.

### Verify

- `Get-PSDrive` shows the expected providers.
- Registry values are read correctly from `HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion`.
- Certificate store listing works for `Cert:\CurrentUser\My`.
- The CSV file is written, read and removed without error.
- Brackets in the file name are handled by `LiteralPath`.
- CSV values are converted to the correct type before comparison.

### Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| `LiteralPath` not found | File name mismatch or path typo | Compare `Test-Path -LiteralPath $f` with the actual file |
| CSV values are strings | `Import-Csv` returns strings by default | Convert with `[int]`, `[double]` or `[datetime]` before comparison |
| Accented characters garbled | Encoding mismatch between engines | Check BOM, compare `Export-Csv` encoding with the downstream parser |
| Certificate store empty | New user or store not populated | Check `Cert:\CurrentUser\My` and `Cert:\LocalMachine\My` separately |
| Registry access denied | Permissions or 32/64-bit redirection | Check `Get-ItemProperty` with `-ErrorAction Stop`, compare WOW64 view |

### References

- [About Providers](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_providers) · Microsoft
- [About wildcard characters](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_wildcard_characters) · Microsoft

---

## Lesson 05: Validate input and package a command

### Goal

Write an advanced function that accepts pipeline input, validates parameter values and packages into a module. Document accepted input so future users know whether the function needs elevated access.

### Prerequisites

- One Windows member server or workstation with Windows PowerShell 5.1 or PowerShell 7.
- [Windows lab overview](../../overview/docs/00-index.md) and [Lesson 04](#lesson-04-work-with-paths-registry-and-certificates).

### Steps

An advanced function [function with cmdlet-style parameter handling] can accept one value at a time from a pipeline. Begin runs once, process runs per item and end can summarize. Document accepted input so future users know whether the function needs elevated access.

#### 1. Define an advanced function with pipeline input

```powershell
function Get-LabChannel {
    <# .SYNOPSIS
    Inspect selected local channels without changing their settings.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory, ValueFromPipeline)]
          [ValidateSet('System', 'Application')][string]$Name)
    process {
        Get-WinEvent -ListLog $Name -ErrorAction Stop |
            Select-Object LogName, IsEnabled, RecordCount
    }
}
```

`[CmdletBinding()]` makes the function an advanced function with common parameters like `-Verbose` and `-ErrorAction`. `[Parameter(Mandatory, ValueFromPipeline)]` marks the parameter as required and accepts pipeline input. `[ValidateSet('System', 'Application')]` restricts accepted values. The `process` block runs once per pipeline item.

#### 2. Test pipeline input and validation

```powershell
'System', 'Application' | Get-LabChannel
'Security' | Get-LabChannel
```

The first command should produce one row per channel. The second command should fail validation because `Security` is not in the `ValidateSet`. This constrained example demonstrates input validation.

#### 3. Inspect help

```powershell
Get-Help Get-LabChannel
Get-Help Get-LabChannel -Examples
```

`Get-Help` shows the comment-based help. Add `.EXAMPLE`, `.PARAMETER` and `.OUTPUTS` sections for complete documentation.

#### 4. Package into a module

```powershell
# Create a new module file
$modulePath = Join-Path $env:TEMP 'LabTools.psm1'
@'
function Get-LabChannel {
    <# .SYNOPSIS
    Inspect selected local channels without changing their settings.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory, ValueFromPipeline)]
          [ValidateSet('System', 'Application')][string]$Name)
    process {
        Get-WinEvent -ListLog $Name -ErrorAction Stop |
            Select-Object LogName, IsEnabled, RecordCount
    }
}
Export-ModuleMember -Function Get-LabChannel
'@ | Set-Content -Path $modulePath -Encoding UTF8

# Import from a clean session
Import-Module $modulePath -Force
Get-Command Get-LabChannel | Select-Object Name, Source, Version
```

`Export-ModuleMember` controls which functions are exported. `Import-Module` loads the module. `Get-Command` shows the `Source` column to confirm the module path.

#### 5. Remove the module

```powershell
Remove-Module LabTools
Get-Command Get-LabChannel -ErrorAction SilentlyContinue
```

`Remove-Module` unloads the module. The function should no longer be available. Use a module manifest to declare minimum versions and dependencies for production modules.

### Verify

- The function accepts pipeline input from `'System', 'Application'`.
- Validation rejects `Security` with a clear error.
- `Get-Help` shows the comment-based help.
- The module imports and exports `Get-LabChannel`.
- `Get-Command` shows the module as the source.
- `Remove-Module` unloads the function.

### Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Function not found after import | Module not exported or import failed | Check `Export-ModuleMember`, `Import-Module` output, and `Get-Command -ListImported` |
| Pipeline input ignored | `ValueFromPipeline` missing or `process` block not used | Compare parameter attributes and block structure |
| Validation accepts wrong values | `ValidateSet` missing or wrong | Check parameter attributes and test with invalid input |
| Help is empty | Comment-based help missing or malformed | Compare `.SYNOPSIS`, `.DESCRIPTION`, `.EXAMPLE` sections |
| Module version wrong | Manifest not updated or cached | Check `Import-Module -RequiredVersion`, `Remove-Module`, and reimport |

### References

- [About Functions Advanced Parameters](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_functions_advanced_parameters) · Microsoft
- [About Comment-Based Help](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_comment_based_help) · Microsoft

---

## Lesson 06: Handle errors and preview changes

### Goal

Use `-ErrorAction Stop` when a missing input makes the remaining operation invalid. Preview changes with `-WhatIf`. Capture native executable exit codes immediately.

### Prerequisites

- One Windows member server or workstation with Windows PowerShell 5.1 or PowerShell 7.
- [Windows lab overview](../../overview/docs/00-index.md) and [Lesson 05](#lesson-05-validate-input-and-package-a-command).

### Steps

Some cmdlet errors allow later operations to continue. Use `-ErrorAction Stop` when a missing input makes the remaining operation invalid. Native executables also return an exit code. Capture it immediately.

#### 1. Define a function with ShouldProcess

```powershell
function New-LabFolder {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)][string]$Path)
    if ($PSCmdlet.ShouldProcess($Path, 'Create directory')) {
        New-Item -ItemType Directory -Path $Path -ErrorAction Stop
    }
}
```

`[CmdletBinding(SupportsShouldProcess)]` enables `-WhatIf` and `-Confirm` parameters. `$PSCmdlet.ShouldProcess($Path, 'Create directory')` checks whether the operation should proceed. The `New-Item` cmdlet uses `-ErrorAction Stop` to throw a terminating error if the directory cannot be created.

#### 2. Test with -WhatIf

```powershell
$dir = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
New-LabFolder $dir -WhatIf
Test-Path -LiteralPath $dir
```

`-WhatIf` shows what would happen without making changes. `Test-Path` should return `False` because the directory was not created.

#### 3. Catch a missing item error

```powershell
try { Get-Item -LiteralPath $dir -ErrorAction Stop }
catch { $_.CategoryInfo.Category }
```

`Get-Item` with `-ErrorAction Stop` throws a terminating error when the path does not exist. The `catch` block captures the error and `$_.CategoryInfo.Category` shows the error category, which should be `ObjectNotFound`.

#### 4. Capture native executable exit code

```powershell
cmd.exe /d /c 'exit 7'
$code = $LASTEXITCODE
$code
```

Native executables do not throw PowerShell exceptions. They return an exit code in `$LASTEXITCODE`. Capture it immediately before another native command runs. The exit code should be `7`.

#### 5. Understand dry run limitations

A dry run works only when the function checks `ShouldProcess` before each change. If the function makes multiple changes, check `ShouldProcess` before each one. Keep non-reversible work outside retries. For batches record one outcome per input, including errors, and fail the job when required outputs are incomplete.

### Verify

- `New-LabFolder $dir -WhatIf` shows a preview without creating the directory.
- `Test-Path -LiteralPath $dir` returns `False`.
- `Get-Item -LiteralPath $dir -ErrorAction Stop` throws a terminating error.
- The `catch` block captures the error category as `ObjectNotFound`.
- `cmd.exe /d /c 'exit 7'` returns exit code `7` in `$LASTEXITCODE`.
- No folder should exist after the test.

### Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| `-WhatIf` still creates the directory | `ShouldProcess` not checked or wrong condition | Compare `$PSCmdlet.ShouldProcess($Path, 'Create directory')` with the actual change |
| Error not caught by `try/catch` | `-ErrorAction Stop` missing or wrong error action | Check the cmdlet parameters and error action preference |
| `$LASTEXITCODE` is wrong | Another native command ran first | Capture `$LASTEXITCODE` immediately after the native command |
| Function ignores `-Confirm` | `SupportsShouldProcess` missing or `ShouldProcess` not used | Compare `[CmdletBinding(SupportsShouldProcess)]` and the `if` condition |
| Batch continues after error | Non-terminating error or missing `-ErrorAction Stop` | Check the error action and whether the operation should continue |

### References

- [About ShouldProcess](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_shouldprocess) · Microsoft
- [About Try Catch Finally](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_try_catch_finally) · Microsoft
- [About Automatic Variables](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_automatic_variables) · Microsoft

---

## Lesson 07: Inventory local access and resources

### Goal

Inventory local accounts, groups, services, scheduled tasks, network configuration and storage on a member VM. Follow a system volume from disk number to partition and file system.

### Prerequisites

- One Windows member server or workstation with a 64-bit session.
- [Windows lab overview](../../overview/docs/00-index.md) and [Lesson 06](#lesson-06-handle-errors-and-preview-changes).

### Steps

Use a 64-bit session on a member VM. Local accounts live in the local account database. A domain controller has a different identity model. The built-in Administrators SID [security identifier] is stable across display languages.

#### 1. Inventory local accounts

```powershell
Get-LocalUser | Select-Object Name, Enabled, LastLogon
```

`Get-LocalUser` lists all local accounts. Compare `Name`, `Enabled` and `LastLogon` with the expected accounts. A domain controller uses a different identity model and may not have local accounts in the same way.

#### 2. Inspect the Administrators group

```powershell
$group = Get-LocalGroup -SID 'S-1-5-32-544'
Get-LocalGroupMember -Group $group | Select-Object Name, ObjectClass, PrincipalSource
```

The built-in Administrators group has the stable SID `S-1-5-32-544`. `Get-LocalGroupMember` shows the members and their principal source. Compare the output with the expected group membership.

#### 3. Inspect services

```powershell
Get-CimInstance Win32_Service | Select-Object -First 6 Name, StartName, StartMode, State
```

`Get-CimInstance Win32_Service` lists services. Compare `StartName` with the account signed in to the console. A service may run as `LocalSystem`, `LocalService`, `NetworkService` or a domain account.

#### 4. Inspect scheduled tasks

```powershell
Get-ScheduledTask | Group-Object State
```

`Get-ScheduledTask` lists all scheduled tasks. `Group-Object State` shows how many tasks are in each state. Compare the counts with the expected task states.

#### 5. Inspect network configuration

```powershell
Get-NetIPConfiguration
```

`Get-NetIPConfiguration` shows the IP configuration for all network adapters. Compare the output with the expected network settings.

#### 6. Inspect folder permissions

```powershell
Get-Acl -LiteralPath $env:TEMP | Select-Object Owner, AccessToString
```

`Get-Acl` shows the access control list for a folder. Compare `Owner` and `AccessToString` with the expected permissions. For access errors, retain the exact failed operation in the inventory.

#### 7. Inspect storage

```powershell
.\02-windows\storage\scripts\Get-StorageInventory.ps1
```

The storage inventory script follows a system volume from disk number to partition and file system. Offline and reserved partitions can have no drive letter. Check that a system volume can be followed from disk number to partition and file system.

### Verify

- Local accounts are listed with `Name`, `Enabled` and `LastLogon`.
- The Administrators group is identified by SID `S-1-5-32-544`.
- Services are listed with `StartName`, `StartMode` and `State`.
- Scheduled tasks are grouped by state.
- Network configuration is displayed for all adapters.
- Folder permissions are displayed with `Owner` and `AccessToString`.
- Storage inventory follows a system volume from disk to partition to file system.

### Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| `Get-LocalUser` returns nothing | Domain controller or wrong identity model | Check `Get-CimInstance Win32_ComputerSystem` for domain role |
| Administrators group not found | Wrong SID or localized display name | Compare `Get-LocalGroup -SID 'S-1-5-32-544'` with the expected group |
| Service start name mismatch | Service runs as a different account | Compare `StartName` with the console account |
| Scheduled task count wrong | Tasks not registered or wrong state | Check `Get-ScheduledTask` output and task registration |
| Network configuration empty | Adapter disabled or not configured | Check `Get-NetAdapter` and adapter state |
| Storage inventory fails | Script not found or wrong path | Check the script path and permissions |

### References

- [Get-LocalUser](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.localaccounts/get-localuser) · Microsoft
- [Get-LocalGroupMember](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.localaccounts/get-localgroupmember) · Microsoft
- [Get-CimInstance Win32_Service](https://learn.microsoft.com/en-us/windows/win32/cimwin32prov/win32-service) · Microsoft
- [Get-ScheduledTask](https://learn.microsoft.com/en-us/powershell/module/psscheduledtask/get-scheduledtask) · Microsoft
- [Get-NetIPConfiguration](https://learn.microsoft.com/en-us/powershell/module/nettcpip/get-netipconfiguration) · Microsoft
- [Get-Acl](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.security/get-acl) · Microsoft

---

## Lesson 08: Remote work, sessions and the second hop

### Goal

Prepare a scoped WinRM endpoint on an authorized domain lab member. Create persistent PowerShell sessions, CIM sessions and background jobs. Understand the second hop problem and avoid wildcard TrustedHosts.

### Prerequisites

- One Windows member server or workstation with an authorized domain lab member.
- [Windows lab overview](../../overview/docs/00-index.md) and [Lesson 07](#lesson-07-inventory-local-access-and-resources).
- [WinRM lab](../../remote-management/docs/11-remote-management.md) for endpoint preparation.

### Steps

On an authorized domain lab member prepare a scoped endpoint using the [WinRM lab](../../remote-management/docs/11-remote-management.md). Use a DNS name and the current domain identity. A persistent PowerShell session retains remote state. CIM [Common Information Model] sessions query managed objects. SSH remoting needs PowerShell 7 and its configured SSH subsystem.

#### 1. Test WSMan transport

```powershell
$node = Read-Host 'Approved lab server FQDN'
Test-WSMan $node
```

`Test-WSMan` establishes transport only. A successful response does not prove endpoint permissions or remote identity. Compare the output with the expected WSMan version.

#### 2. Create a persistent PowerShell session

```powershell
$s = New-PSSession -ComputerName $node -Authentication Kerberos -ErrorAction Stop
try {
    Invoke-Command -Session $s -ScriptBlock { hostname.exe; whoami.exe }
} finally { Remove-PSSession $s }
```

`New-PSSession` creates a persistent session that retains remote state. `-Authentication Kerberos` uses Kerberos for authentication. `Invoke-Command` runs commands in the remote session. The `finally` block ensures the session is removed.

#### 3. Run a background job

```powershell
$job = Invoke-Command -Session $s -AsJob -ScriptBlock { Get-Service W32Time }
$job | Wait-Job -Timeout 30 | Receive-Job
$job | Select-Object State
```

`-AsJob` runs the command as a background job. `Wait-Job -Timeout 30` waits up to 30 seconds. `Receive-Job` retrieves the results. A job still `Running` after the timeout needs inspection before cleanup.

#### 4. Create a CIM session

```powershell
$c = New-CimSession -ComputerName $node
try {
    Get-CimInstance Win32_OperatingSystem -CimSession $c | Select-Object Caption, LastBootUpTime
} finally { Remove-CimSession $c }
```

`New-CimSession` creates a CIM session for querying managed objects. `Get-CimInstance` with `-CimSession` queries the remote system. The `finally` block ensures the session is removed.

#### 5. Understand the second hop problem

A remote process may be unable to access a third server because the original credentials were not delegated. Prefer collecting locally and transferring through the authorized caller. Avoid wildcard TrustedHosts, embedded credentials and unrestricted delegation.

#### 6. Compare SSH remoting

```powershell
# SSH remoting requires PowerShell 7 and a configured SSH subsystem
New-PSSession -HostName $node -UserName $account
```

SSH remoting needs PowerShell 7 and its configured SSH subsystem. Verify the host key before connecting. Compare `New-PSSession -HostName` with `New-PSSession -ComputerName` for different transport mechanisms.

### Verify

- `Test-WSMan` establishes transport to the remote node.
- `New-PSSession` creates a persistent session with Kerberos authentication.
- `Invoke-Command` runs commands in the remote session.
- Background jobs run and complete within the timeout.
- `New-CimSession` queries managed objects on the remote system.
- Sessions are removed in the `finally` block.

### Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| `Test-WSMan` fails | WinRM not configured or firewall blocking | Check `winrm qc`, firewall rules, and network connectivity |
| `New-PSSession` fails | Endpoint permissions or authentication mismatch | Compare `Test-WSMan`, endpoint configuration, and Kerberos tickets |
| Job still `Running` after timeout | Long-running command or resource contention | Inspect job state with `Get-Job`, check remote system load |
| Second hop fails | Credentials not delegated | Check delegation settings, prefer local collection and transfer |
| SSH remoting fails | PowerShell 7 or SSH subsystem not configured | Check `pwsh` version, SSH subsystem configuration, and host key |
| CIM session fails | WMI not accessible or permissions wrong | Check `Get-CimInstance` with `-ErrorAction Stop`, compare namespace permissions |

### References

- [PS Remoting Second Hop](https://learn.microsoft.com/en-us/powershell/scripting/learn/remoting/ps-remoting-second-hop) · Microsoft
- [New-PSSession](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/new-pssession) · Microsoft
- [Invoke-Command](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/invoke-command) · Microsoft
- [New-CimSession](https://learn.microsoft.com/en-us/powershell/module/cimcmdlets/new-cimsession) · Microsoft

---

## Lesson 09: Parse Windows events by field name

### Goal

Query Security events by field name using a helper script. Compare 4624 logon sessions with 4688 process creation. Inspect 5136 directory changes and AD FS federation events.

### Prerequisites

- One Windows member server or workstation with authorized log access.
- [Windows lab overview](../../overview/docs/00-index.md) and [Lesson 08](#lesson-08-remote-work-sessions-and-the-second-hop).
- [Audit policy matrix](../../logging/docs/00-index.md#75-audit-settings-by-role) to create evidence first.

### Steps

Use the [audit policy matrix](../../logging/docs/00-index.md#75-audit-settings-by-role) to create evidence first. Generate a lab sign-in and a harmless process. On the DC, Directory Service Changes also needs an appropriate object SACL [audit entries describing which access to record]. On the federation node verify the [AD FS service rights, checkboxes and audit level](../../ad-fs/docs/13-ad-fs.md). Query each host separately with authorized log access.

#### 1. Load the helper script

```powershell
. .\02-windows\powershell\scripts\ConvertFrom-AuditXml.ps1
```

The helper script `ConvertFrom-AuditXml.ps1` converts audit XML into structured rows. Dot-source it to load the function into the current session.

#### 2. Query events by field

```powershell
$f = @{LogName='Security'; Id=4624,4688,5136,1200,1201,1202,1203; StartTime=(Get-Date).AddHours(-1)}
$e = @(Get-WinEvent -FilterHashtable $f -MaxEvents 200 -ErrorAction Stop)
$rows = $e | ForEach-Object { ConvertFrom-AuditXml -Document ([xml]$_.ToXml()) }
$rows | Group-Object Provider,Id,Version | Select-Object Count,Name
$rows | Select-Object -First 8 TimeUtc,HostName,Provider,Id,Actor,Target,Session,ActorSession,NewProcess,Attribute,ActivityId
```

`Get-WinEvent -FilterHashtable` queries events by log name, event ID and start time. `ConvertFrom-AuditXml` converts the XML payload into structured rows. `Group-Object` shows the count by provider, ID and version. `Select-Object` shows the first 8 rows with key fields.

#### 3. Compare 4624 with 4688

4624 describes the new session. Compare `TargetLogonId` with 4688 `SubjectLogonId` on the same machine and boot within a bounded time. Check explicit target identities when the process runs under a different token.

#### 4. Inspect 5136 directory changes

For 5136 inspect the attribute and paired value operations. Compare `AttributeValue` with the old and new values. Check `OperationType` to distinguish create, modify and delete operations.

#### 5. Inspect AD FS events

AD FS events can use another payload structure. Check the provider and XML locally. The reader marks `UserData` without inventing a target. Preserve the original XML securely.

#### 6. Handle high-volume events

High-volume process events can crowd out rare events in a 200-record sample. Repeat with one provider and ID before concluding a source was silent. Record IDs are local to a log. See [the session workbook](../../logging/docs/00-index.md#81-read-xml-and-follow-a-session).

### Verify

- The helper script loads without error.
- `Get-WinEvent` returns events for the specified IDs and time range.
- `ConvertFrom-AuditXml` converts XML into structured rows.
- `Group-Object` shows the count by provider, ID and version.
- 4624 `TargetLogonId` matches 4688 `SubjectLogonId` on the same machine.
- 5136 shows attribute and paired value operations.
- AD FS events are inspected with the correct payload structure.

### Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Helper script not found | Wrong path or script not downloaded | Check the script path and permissions |
| `Get-WinEvent` returns nothing | Wrong log name, ID, or time range | Compare `FilterHashtable` with the expected log and IDs |
| `ConvertFrom-AuditXml` fails | XML payload not in expected format | Check the provider and XML structure locally |
| 4624 and 4688 don't match | Different machine, boot, or time range | Compare `MachineName`, `BootId`, and `TimeCreated` |
| 5136 missing attributes | SACL not configured or wrong object | Check the audit policy matrix and object SACL |
| AD FS events empty | Service rights, checkboxes, or audit level wrong | Check [AD FS configuration](../../ad-fs/docs/13-ad-fs.md) |

### References

- [Get-WinEvent](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent) · Microsoft
- [Windows Security Event Log](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/events) · Microsoft
- [AD FS events](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/audit-message-reference) · Microsoft

---

## Lesson 10: Schedule a report and detect stale output

### Goal

Schedule a daily report using a registered task. Detect stale or incomplete output. Confirm the selected engine, working directory, time zone, profile and maximum run time.

### Prerequisites

- One Windows member server or workstation with a registered scheduled task.
- [Windows lab overview](../../overview/docs/00-index.md) and [Lesson 09](#lesson-09-parse-windows-events-by-field-name).
- [Registration walkthrough](../../registry/docs/07-registry-services-and-tasks.md) for task setup.

### Steps

Use the [registration walkthrough](../../registry/docs/07-registry-services-and-tasks.md). Keep code in a folder writable only by maintainers. Give the task identity read and execute access to the script and permission to create reports in a separate restricted folder. Confirm the selected engine, working directory, time zone, profile and maximum run time.

#### 1. Inspect the scheduled task

```powershell
Get-ScheduledTask -TaskName LabChannelHealth | Select-Object TaskName, State, Principal
```

`Get-ScheduledTask` shows the task definition. Compare `TaskName`, `State` and `Principal` with the expected task configuration. The principal determines which account runs the task.

#### 2. Check task execution history

```powershell
Get-ScheduledTaskInfo -TaskName LabChannelHealth | Select-Object LastRunTime, LastTaskResult, NextRunTime
```

`Get-ScheduledTaskInfo` shows the last run time, last task result and next run time. A result code of zero without a new report needs investigation. Compare the task start time, action exit and file creation.

#### 3. Detect stale or missing reports

```powershell
$latest = Get-ChildItem C:\LabReports -File -Filter "$env:COMPUTERNAME-*.csv" |
    Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
if (!$latest -or $latest.LastWriteTimeUtc -lt [datetime]::UtcNow.AddHours(-26)) {
    throw 'Missing or stale daily report'
}
```

`Get-ChildItem` finds the latest report file. `Sort-Object LastWriteTimeUtc -Descending` sorts by write time. The `if` statement throws an error if the report is missing or older than 26 hours.

#### 4. Validate report completeness

```powershell
$rows = @(Import-Csv -LiteralPath $latest.FullName)
if ($rows.Count -ne 2) { throw 'Incomplete report' }
$rows | Select-Object Identity, Computer, Channel, Enabled, Count
```

`Import-Csv` reads the report. The `if` statement throws an error if the report does not have exactly 2 rows. `Select-Object` shows the key fields.

#### 5. Test failure handling

Point a duplicate test action at a nonexistent output directory to verify failure handling, then delete the duplicate. Keep an approved retention limit. See [task history](../../scheduled-tasks/docs/01-task-history.md).

### Verify

- The scheduled task is registered with the correct principal.
- `Get-ScheduledTaskInfo` shows the last run time and result code.
- The latest report is found and is not stale.
- The report has exactly 2 rows for System and Application.
- The report shows `Identity`, `Computer`, `Channel`, `Enabled` and `Count`.
- Failure handling is tested with a nonexistent output directory.

### Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Task not found | Wrong task name or not registered | Check `Get-ScheduledTask` output and task registration |
| Last task result not zero | Script error, permissions, or wrong engine | Compare task start time, action exit, and file creation |
| Report missing or stale | Task not running or output directory wrong | Check `Get-ScheduledTaskInfo`, task trigger, and output path |
| Report incomplete | Script error or partial write | Compare row count with expected channels |
| Report has wrong fields | Script changed or wrong report selected | Compare `Select-Object` output with expected fields |
| Failure handling not triggered | Duplicate action not configured or wrong path | Check duplicate action configuration and output directory |

### References

- [Get-ScheduledTask](https://learn.microsoft.com/en-us/powershell/module/scheduledtasks/get-scheduledtask) · Microsoft
- [Get-ScheduledTaskInfo](https://learn.microsoft.com/en-us/powershell/module/scheduledtasks/get-scheduledtaskinfo) · Microsoft
- [Task Scheduler](https://learn.microsoft.com/en-us/windows/win32/taskschd/task-scheduler-start-page) · Microsoft

---

## Lesson 11: Test and protect scripts

### Goal

Use Pester 5 and PSScriptAnalyzer to test and protect scripts. Verify named actor and target fields, missing process fields and alternate payloads. Sign reviewed release files with the organization's approved code-signing identity.

### Prerequisites

- One Windows member server or workstation with approved Pester 5 and PSScriptAnalyzer modules.
- [Windows lab overview](../../overview/docs/00-index.md) and [Lesson 10](#lesson-10-schedule-a-report-and-detect-stale-output).

### Steps

Use approved Pester 5 [PowerShell testing framework] and PSScriptAnalyzer [static code checks] modules. Record their versions. The test uses synthetic event XML, so it needs no Security log rights. Run in each supported PowerShell engine before scheduling a script.

#### 1. Check module versions

```powershell
$d = '.\02-windows\powershell\scripts'
Get-Module -ListAvailable Pester, PSScriptAnalyzer | Select-Object Name, Version
```

`Get-Module -ListAvailable` shows the installed versions of Pester and PSScriptAnalyzer. Record the versions for reproducibility.

#### 2. Run static code analysis

```powershell
Invoke-ScriptAnalyzer -Path $d -Recurse
```

`Invoke-ScriptAnalyzer` runs static code checks on the scripts. Review the output for warnings and errors. Fix issues before scheduling the script.

#### 3. Run Pester tests

```powershell
$r = Invoke-Pester -Path "$d\AuditXml.Tests.ps1" -PassThru
if ($r.FailedCount -or !$r.PassedCount) { throw 'Event tests failed or missing' }
```

`Invoke-Pester` runs the Pester tests. `-PassThru` returns the test results. The `if` statement throws an error if any tests failed or no tests passed.

#### 4. Verify script signature

```powershell
Get-AuthenticodeSignature "$d\ChannelHealth.ps1" | Select-Object Status, StatusMessage
```

`Get-AuthenticodeSignature` checks the script signature. An unsigned example needs review against local execution policy before use. Sign reviewed release files with the organization's approved code-signing identity. Recheck after editing.

#### 5. Use a limited administration endpoint

Use a limited administration endpoint to expose only necessary actions. This reduces the attack surface and prevents accidental misuse.

#### 6. Test logging

For logging, compare Windows PowerShell and PowerShellCore Operational channels. Test script block logging with an innocuous marker and check 4104. Review 4103 when module logging is configured. Transcripts and script text may contain private data. Restrict read access, set retention and redact examples. Restore the pilot policy after testing.

### Verify

- Pester and PSScriptAnalyzer module versions are recorded.
- `Invoke-ScriptAnalyzer` runs without warnings or errors.
- `Invoke-Pester` runs all tests and passes.
- `Get-AuthenticodeSignature` shows the expected signature status.
- Script block logging is tested with an innocuous marker.
- Module logging is reviewed when configured.
- Transcripts and script text are restricted and redacted.

### Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Module not found | Pester or PSScriptAnalyzer not installed | Check `Get-Module -ListAvailable` and install missing modules |
| Static analysis shows warnings | Code style or best practice issues | Review `Invoke-ScriptAnalyzer` output and fix issues |
| Pester tests fail | Test logic or script behavior changed | Compare test expectations with actual behavior |
| Signature status not Valid | Script unsigned or wrong certificate | Check `Get-AuthenticodeSignature` and sign with approved identity |
| Script block logging not working | Policy not configured or wrong channel | Check Windows PowerShell and PowerShellCore Operational channels |
| Module logging not working | Policy not configured | Check module logging configuration and 4103 events |

### References

- [Pester](https://github.com/pester/Pester) · Pester
- [PSScriptAnalyzer](https://github.com/PowerShell/PSScriptAnalyzer) · PSScriptAnalyzer
- [PowerShell Security Features](https://learn.microsoft.com/en-us/powershell/scripting/security/security-features) · Microsoft
- [Scripting Guidance](https://learn.microsoft.com/en-us/powershell/scripting/dev-cross-plat/scripting-guidance) · Microsoft

---

## Lesson 12: Report audit readiness on each host

### Goal

Run the audit readiness script on each authorized lab host. Interpret the report states and verify each audit source separately. Retain only authorized evidence.

### Prerequisites

- One Windows member server or workstation with the reviewed script.
- [Windows lab overview](../../overview/docs/00-index.md) and [Lesson 11](#lesson-11-test-and-protect-scripts).

### Steps

Copy the reviewed script to each authorized lab host or run locally from the checkout. Select DC only for a domain controller and ADFS only for a federation node. The member checks always run. A missing expected service suggests a role mismatch. The script queries the last matching event without exporting messages.

#### 1. Run the readiness script

```powershell
$script = '.\02-windows\powershell\scripts\Get-AuditReadiness.ps1'
$report = & $script -Role Member -Hours 24
$report | Format-Table Check, State, EventId, LatestUtc, Detail -AutoSize
```

`Get-AuditReadiness.ps1` queries the last matching event without exporting messages. `-Role Member` runs the member checks. `-Hours 24` limits the query window. `Format-Table` shows the report in a readable format.

#### 2. Run role-specific checks

```powershell
# On the corresponding server, select one of these
# $report = & $script -Role DC -Hours 24
# $report = & $script -Role ADFS -Hours 24
$report | Group-Object State | Select-Object Count, Name
```

`-Role DC` runs domain controller checks. `-Role ADFS` runs federation node checks. `Group-Object State` shows the count by state.

#### 3. Interpret the report states

| Result | Interpretation and next action |
|---|---|
| Observed | At least one matching event. Compare it with the controlled test and collected copy. |
| Disabled | Inspect channel configuration and effective policy. |
| NoEvents | Repeat a benign action in a short window and compare filters. |
| AccessDenied | Check the reader's rights. Record the gap. |
| ChannelMissing or RoleMissing | Confirm the OS, engine, expected role and installed services. |
| QueryFailed | Inspect Detail and repeat the failed call locally. |

#### 4. Compare reader and regular account

Compare the same machine under an approved reader and a regular account. A readable Security log does not prove 4688 command lines, directory SACL coverage, AD FS success and failure coverage or delivery to a collector. Verify each separately using [the investigation workbook](../../labs/docs/19-investigation-workbook.md). Retain only authorized evidence.

### Verify

- The readiness script runs on each authorized lab host.
- Member checks always run.
- Role-specific checks are selected for DC and ADFS.
- The report states are interpreted correctly.
- The same machine is compared under an approved reader and a regular account.
- Each audit source is verified separately.

### Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Script not found | Wrong path or script not copied | Check the script path and permissions |
| Role mismatch | Wrong role selected or missing services | Compare `-Role` with the expected role and installed services |
| State is Disabled | Channel configuration or policy wrong | Inspect channel configuration and effective policy |
| State is NoEvents | No matching events or wrong filters | Repeat a benign action in a short window and compare filters |
| State is AccessDenied | Reader rights insufficient | Check the reader's rights and record the gap |
| State is ChannelMissing or RoleMissing | OS, engine, role or services wrong | Confirm the OS, engine, expected role and installed services |
| State is QueryFailed | Query error or missing detail | Inspect Detail and repeat the failed call locally |

### References

- [Get-WinEvent](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent) · Microsoft
- [Windows Security Event Log](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/events) · Microsoft
- [Investigation Workbook](../../labs/docs/19-investigation-workbook.md)

---

## Lesson 13: Shell, service and task execution contexts

### Goal

Create a report from named XML fields and run it in an unattended session. Distinguish the identity, working directory and return code of an interactive shell, a service and a scheduled task.

### Prerequisites

- One Windows member server or workstation with Windows PowerShell 5.1 and optionally PowerShell 7.
- [Windows lab overview](../../overview/docs/00-index.md) and [PowerShell and automation](03-powershell.md).
- [Service identity](../../services/docs/01-service-identity.md) and [Scheduled task history](../../scheduled-tasks/docs/01-task-history.md).

### Steps

A script can work in a console and fail overnight because it uses a mapped drive, profile or working directory present only in that interactive session. Keep the user, host, program path, arguments, working directory and return code together.

#### 1. Establish which interpreter ran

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

Windows Script Host runs installed engines such as VBScript or JScript through WScript (windowed) or CScript (console). Availability differs by release and installed feature. Inventory existing jobs before retiring an engine. PowerShell 4104 cannot account for every script host. Inspect process creation, signer, parent, command line and file evidence. Classic Windows PowerShell 400/403 can show engine transitions and 600 provider activity. Use [module, script block and transcript settings](../../logging/docs/00-index.md#37-powershell-logging-across-two-shells) separately.

#### 2. Check language mode and security controls

Execution policy helps manage script trust. Validate signatures with `Get-AuthenticodeSignature` and check trusted publishers before using signed scripts. Application control can place untrusted PowerShell in ConstrainedLanguage, limiting type and method access. AMSI [Antimalware Scan Interface] allows participating hosts to submit content to a security product. JEA [Just Enough Administration] limits the commands exposed by a management endpoint.

Review `Get-PSSessionConfiguration` with authorized local rights, its role definitions and the permitted command surface with a test account. Verify a harmless allowed query and a read outside the granted set. Keep transcripts private.

#### 3. Inspect a service failure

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

#### 4. Explain a task from its XML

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

#### 5. Select the management path

| Method | Access boundary and proof |
|---|---|
| PowerShell remoting or WinRS [Windows Remote Shell] | WinRM listener, approved authentication and endpoint rights. Confirm `Test-WSMan`, then query the intended endpoint. For HTTPS verify listener certificate and hostname |
| WMI or CIM | The repository holds class definitions. Providers supply live values. WQL filters an instance set. DCOM needs RPC reachability and activation rights. WS-Management uses WinRM. Check namespace rights in either case |
| Remote Registry or administrative shares | Authorize separately. Inspect the RemoteRegistry service state and SMB share access. A remote login alone proves neither operation |
| RDP, Remote Assistance, Quick Assist | Separate interactive sessions from user-consented support. Verify identity, consent and approved support tooling. Quick Assist does not imply an RDP listener |
| OpenSSH and Windows Admin Center | Check the SSH service and key policy or gateway role and managed-node credentials. A gateway can change which host appears as the source |

Use `Get-CimClass -Namespace root/cimv2 -ClassName Win32_OperatingSystem` followed by `Get-CimInstance -Query 'SELECT Caption,Version FROM Win32_OperatingSystem'` instead of depending on WMIC. A temporary event listener ends with its session. A permanent WMI definition links a filter, consumer and binding in the repository. Inspect [namespace security and evidence](../../logging/docs/00-index.md#610-wmi-and-winrm-logging). For a process attributed to WMI verify provider activity, client machine, user, timestamp, parent process and approved job history. A provider process alone cannot establish remote execution.

### Verify

- The interpreter, version, language mode and execution policy are recorded.
- A service failure is inspected with configuration, dependencies and recovery settings.
- A task definition is exported to XML and its principal, trigger, action and settings are examined.
- The management path is selected with the appropriate access boundary and proof.
- A script works in an interactive console and in an unattended session.
- User, host, program path, arguments, working directory and return code are kept together.

### Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Script works interactively but fails in a task | Mapped drive, profile, or working directory missing | Compare `$PROFILE`, `Get-PSDrive`, and `$PWD` in both contexts |
| Service starts but script fails | Wrong account, missing logon right, or path not accessible | Check `StartName`, `sc.exe qc`, and folder permissions for the service account |
| Task runs but produces no output | Action finished with code zero but wrong result | Check action contents, creation time, and working directory |
| PowerShell 7 module not found | Module compatibility rules or separate runtime | Compare `Get-Module -ListAvailable` in 5.1 and 7, check module path |
| ConstrainedLanguage blocks type access | Application control or JEA endpoint | Check `$ExecutionContext.SessionState.LanguageMode`, `Get-PSSessionConfiguration` |
| WMI query fails remotely | Namespace rights, DCOM, or WinRM not configured | Check `Test-WSMan`, namespace security, and firewall rules |

### References

- [PowerShell language modes](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_language_modes) · Microsoft
- [PowerShell security features](https://learn.microsoft.com/en-us/powershell/scripting/security/security-features) · Microsoft
- [Task Scheduler XML](https://learn.microsoft.com/en-us/windows/win32/taskschd/logon-trigger-example--xml-) · Microsoft
- [Troubleshooting scheduled tasks](https://learn.microsoft.com/en-us/troubleshoot/windows-server/system-management-components/troubleshoot-scheduled-tasks-not-running) · Microsoft
- [WMI concepts](https://learn.microsoft.com/en-us/windows/win32/WmiSdk/about-wmi) · Microsoft
- [Windows Remote Management](https://learn.microsoft.com/en-us/windows/win32/winrm/installation-and-configuration-for-windows-remote-management) · Microsoft

---

## Course Completion

You have completed all 13 PowerShell lessons. You should now be able to:

- Identify PowerShell engines and command sources
- Work with objects through the pipeline
- Build structured results with functions
- Use providers for paths, Registry and certificates
- Validate input and package commands into modules
- Handle errors and preview changes
- Inventory local access and resources
- Work remotely with sessions and the second hop
- Parse Windows events by field name
- Schedule reports and detect stale output
- Test and protect scripts
- Report audit readiness on each host
- Distinguish shell, service and task execution contexts

**Next steps:** Continue with [Windows logging](../../logging/docs/00-index.md), [Active Directory](../../active-directory/docs/09-active-directory.md), or [Security](../../security/docs/17-protection-and-recovery.md).