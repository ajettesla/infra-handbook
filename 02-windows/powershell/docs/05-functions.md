# 05 · Validate input and package a command

> **Draft lab** · Windows 11 or Server 2022 · Run from the checkout root · Live test pending

An advanced function [function with cmdlet-style parameter handling] can accept one value at a time from a pipeline. Begin runs once, process runs per item and end can summarize. Document accepted input so future users know whether the function needs elevated access.

## Lab

```powershell
function Get-LabChannel {
    <# .SYNOPSIS
    Inspect selected local channels without changing their settings.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory,ValueFromPipeline)]
          [ValidateSet('System','Application')][string]$Name)
    process {
        Get-WinEvent -ListLog $Name -ErrorAction Stop |
            Select-Object LogName,IsEnabled,RecordCount
    }
}
'System','Application' | Get-LabChannel
Get-Help Get-LabChannel
```

## Read the result and recover

Expect one row per channel. Supplying `Security` should fail validation in this constrained example. To package it, save the function in a new `LabTools.psm1` and add `Export-ModuleMember -Function Get-LabChannel`. Import by full path with `Import-Module .\LabTools.psm1` from a clean session. Check the Source column of Get-Command. Remove the module with `Remove-Module LabTools`. Use a module manifest to declare minimum versions and dependencies.

## Reference

[Technical documentation](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_functions_advanced_parameters)

[Course index](00-index.md) · [04 · Work with paths, Registry and certificates](04-providers.md) · [06 · Handle errors and preview changes](06-errors.md)
