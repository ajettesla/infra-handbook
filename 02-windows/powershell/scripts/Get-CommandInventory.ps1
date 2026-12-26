#requires -Version 5.1
<#
.SYNOPSIS
Enumerate commands discoverable in this PowerShell engine.
.DESCRIPTION
No discovered command is executed and no module is installed. PowerShell
command discovery may inspect installed module metadata. Output exposes paths,
so store privately. Inventory reflects the current engine, role, PATH and
available modules, not every possible PowerShell command.
#>
[CmdletBinding()]
param([string]$Name = '*')
$ErrorActionPreference = 'Stop'
foreach ($command in Get-Command -Name $Name -All) {
    $version = if ($command.Version) { [string]$command.Version } else { $null }
    $path = if ($command.PSObject.Properties['Path']) { $command.Path } else { $null }
    [pscustomobject]@{
        Computer = $env:COMPUTERNAME
        PowerShellVersion = [string]$PSVersionTable.PSVersion
        Edition = $PSVersionTable.PSEdition
        Name = $command.Name
        CommandType = [string]$command.CommandType
        Source = $command.Source
        ModuleName = $command.ModuleName
        Version = $version
        Path = $path
        Visibility = [string]$command.Visibility
    }
}
