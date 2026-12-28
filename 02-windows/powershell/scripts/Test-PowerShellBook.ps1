#Requires -Version 5.1
# Run the reviewed module. Treat all Markdown as data.
[CmdletBinding()]
param([switch]$IncludeDsc)
$ErrorActionPreference = 'Stop'
$docs = Join-Path $PSScriptRoot '..\docs'
$files = @(Get-ChildItem -LiteralPath $docs -File -Filter '*.md')
$expected = 'powershell-complete.md','language-and-engine.md','command-reference.md','terminal-administration.md','dsc.md','jea.md','runspaces.md'
if (@(Compare-Object ($files.Name | Sort-Object) ($expected | Sort-Object)).Count) { throw 'Unexpected PowerShell references' }
$book = (Get-Content -LiteralPath (Join-Path $docs 'powershell-complete.md') -Raw -Encoding UTF8).Replace([string][char]13,'')
# DSC Configuration blocks use installed 5.1 resources during parsing.
# Never attempt to apply configuration or register JEA endpoints from Markdown.
$parseFiles = $files
if (-not $IncludeDsc) {
    $parseFiles = @($files | Where-Object Name -ne 'dsc.md')
    Write-Output 'SKIP DSC parser (use -IncludeDsc on a compatible lab with classic DSC)'
} elseif ($PSVersionTable.PSEdition -ne 'Desktop' -or -not (Get-Module -ListAvailable PSDesiredStateConfiguration)) {
    throw 'DSC parsing requires Windows PowerShell 5.1 and installed classic DSC resources'
}
$all = ($parseFiles | ForEach-Object { (Get-Content -LiteralPath $_.FullName -Raw -Encoding UTF8).Replace([string][char]13,'') }) -join [Environment]::NewLine
$blocks = [regex]::Matches($all,'(?ms)^```powershell\n(.*?)^```')
if (!$blocks.Count) { throw 'Missing examples' }
foreach ($block in $blocks) {
    $tokens = $null
    $errors = $null
    $null = [System.Management.Automation.Language.Parser]::ParseInput(
        $block.Groups[1].Value,[ref]$tokens,[ref]$errors
    )
    if ($errors.Count) { throw "Example failed parsing: $errors" }
}
Write-Output "PASS $($blocks.Count) PowerShell examples in $($parseFiles.Count) lessons parsed under $($PSVersionTable.PSVersion)"
$catalog = @(& (Join-Path $PSScriptRoot 'Get-CommandInventory.ps1') -Name Get-Date -IncludeSyntax)
if (-not ($catalog | Where-Object { $_.Name -eq 'Get-Date' -and $_.SyntaxStatus -eq 'DeclaredParameterSets' -and $_.Syntax })) {
    throw 'Get-Date inventory lacks declared syntax'
}
Write-Output 'PASS command inventory syntax metadata'
$known = @(
    [pscustomobject]@{Host='CL01';Count=0;Status='Known'}
    [pscustomobject]@{Host='FS01';Count=$null;Status='Unknown'}
    [pscustomobject]@{Host='DC01';Count=12;Status='Known'}
)
$numeric = @($known | Where-Object Status -eq 'Known' | Sort-Object Count -Descending)
if ($numeric.Count -ne 2 -or $numeric[0].Count -ne 12 -or $numeric[1].Count -ne 0 -or
    ($numeric | Measure-Object Count -Sum).Sum -ne 12) { throw 'Synthetic object pipeline failed' }
Write-Output 'PASS synthetic pipeline and missing-versus-zero checks'
$module = Import-Module (Join-Path $PSScriptRoot 'LabTools.psm1') -PassThru -ErrorAction Stop
try {
    foreach ($command in 'Measure-LabSpace','Get-LabChannel','New-LabFolder') {
        $functionText = $module.ExportedFunctions[$command].Definition.Replace([string][char]13,'').Trim()
        if (!$functionText -or !$book.Contains($functionText)) { throw "Book and module differ for $command" }
    }
    $trial = @(Measure-LabSpace -Free @{A=0; B=10; C=11; D=$null})
    if (($trial.State -join ',') -ne 'Low,OK,OK,Unknown') { throw 'Incorrect limit behavior' }
    $readings = @('System','Application','Lab-Does-Not-Exist' | Get-LabChannel)
    if ($readings.Count -ne 3 -or $readings[0].State -ne 'Enabled' -or $readings[1].State -ne 'Enabled' -or
        $readings[2].State -ne 'Unreadable' -or $null -ne $readings[2].Records -or !$readings[2].Problem) {
        throw 'A failed read must remain distinct from zero'
    }
    $path = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
    New-LabFolder -Path $path -WhatIf
    if (Test-Path -LiteralPath $path) { throw 'Preview changed the machine' }
    Write-Output 'PASS all three book functions, boundary values, missing data, two real channels and preview'
} finally {
    Remove-Module -ModuleInfo $module
}
