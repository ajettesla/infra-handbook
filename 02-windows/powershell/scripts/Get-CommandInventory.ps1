#requires -Version 5.1
<#
.SYNOPSIS
Enumerate commands discoverable in this PowerShell engine.
.DESCRIPTION
No discovered administrative operation is intentionally invoked and no module
is installed. PowerShell command discovery/metadata access may load modules
and run initialization; use the trusted lab account. Output exposes paths,
so store privately. Inventory reflects the current engine, role, PATH and
available modules, not every possible PowerShell command.
#>
[CmdletBinding()]
param([string]$Name = '*',[switch]$IncludeSyntax)
$ErrorActionPreference = 'Stop'
foreach ($command in Get-Command -Name $Name -All) {
    $version = if ($command.Version) { [string]$command.Version } else { $null }
    $path = if ($command.PSObject.Properties['Path']) { $command.Path } else { $null }
    $syntax = $null
    $syntaxStatus = 'NotRequested'
    if ($IncludeSyntax) {
        if ($command.CommandType -in 'Cmdlet','Function','Filter','ExternalScript','Script') {
            try {
                $sets = @($command.ParameterSets)
                if ($sets.Count) {
                    $syntax = ($sets | ForEach-Object { "$($command.Name) $_" }) -join [Environment]::NewLine
                    $syntaxStatus = 'DeclaredParameterSets'
                } else { $syntaxStatus = 'NotAvailable' }
            } catch { $syntaxStatus = "MetadataError:$($_.FullyQualifiedErrorId)" }
        } else { $syntaxStatus = 'NotApplicable' }
    }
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
        SyntaxStatus = $syntaxStatus
        Syntax = $syntax
    }
}
