# 05 · Validate input and package a command

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Write an advanced function that accepts pipeline input, validates parameter values and packages into a module. Document accepted input so future users know whether the function needs elevated access.

## Prerequisites

- One Windows member server or workstation with Windows PowerShell 5.1 or PowerShell 7.
- [Windows lab overview](../../overview/docs/00-index.md) and [04 · Work with paths, Registry and certificates](04-providers.md).

## Steps

An advanced function [function with cmdlet-style parameter handling] can accept one value at a time from a pipeline. Begin runs once, process runs per item and end can summarize. Document accepted input so future users know whether the function needs elevated access.

### 1. Define an advanced function with pipeline input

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

### 2. Test pipeline input and validation

```powershell
'System', 'Application' | Get-LabChannel
'Security' | Get-LabChannel
```

The first command should produce one row per channel. The second command should fail validation because `Security` is not in the `ValidateSet`. This constrained example demonstrates input validation.

### 3. Inspect help

```powershell
Get-Help Get-LabChannel
Get-Help Get-LabChannel -Examples
```

`Get-Help` shows the comment-based help. Add `.EXAMPLE`, `.PARAMETER` and `.OUTPUTS` sections for complete documentation.

### 4. Package into a module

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

### 5. Remove the module

```powershell
Remove-Module LabTools
Get-Command Get-LabChannel -ErrorAction SilentlyContinue
```

`Remove-Module` unloads the module. The function should no longer be available. Use a module manifest to declare minimum versions and dependencies for production modules.

## Verify

- The function accepts pipeline input from `'System', 'Application'`.
- Validation rejects `Security` with a clear error.
- `Get-Help` shows the comment-based help.
- The module imports and exports `Get-LabChannel`.
- `Get-Command` shows the module as the source.
- `Remove-Module` unloads the function.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Function not found after import | Module not exported or import failed | Check `Export-ModuleMember`, `Import-Module` output, and `Get-Command -ListImported` |
| Pipeline input ignored | `ValueFromPipeline` missing or `process` block not used | Compare parameter attributes and block structure |
| Validation accepts wrong values | `ValidateSet` missing or wrong | Check parameter attributes and test with invalid input |
| Help is empty | Comment-based help missing or malformed | Compare `.SYNOPSIS`, `.DESCRIPTION`, `.EXAMPLE` sections |
| Module version wrong | Manifest not updated or cached | Check `Import-Module -RequiredVersion`, `Remove-Module`, and reimport |

## References

- [About Functions Advanced Parameters](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_functions_advanced_parameters) · Microsoft
- [About Comment-Based Help](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_comment_based_help) · Microsoft
- Continue with [06 · Handle errors and preview changes](06-errors.md).
- [Course index](00-index.md)