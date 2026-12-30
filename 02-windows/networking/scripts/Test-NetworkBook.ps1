#Requires -Version 5.1
# Parse the lessons as data. Never invoke a command copied from the book.
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$docs = Join-Path $PSScriptRoot '..\docs'
$files = @(Get-ChildItem -LiteralPath $docs -Filter '*.md' -File)
$expected = @('networking.md','interfaces-routing.md','transport-capture.md','dns-dhcp-implementation.md','firewall-vpn-routing.md')
if (Compare-Object ($expected | Sort-Object) ($files.Name | Sort-Object)) { throw 'Unexpected networking lesson set.' }
$text = Get-Content -LiteralPath (Join-Path $docs 'networking.md') -Raw -Encoding UTF8
$allText = ($files | ForEach-Object { Get-Content -LiteralPath $_.FullName -Raw -Encoding UTF8 }) -join [Environment]::NewLine

$chapters = [regex]::Matches($text, '(?m)^## Part (\d+) ')
if ($chapters.Count -ne 10) { throw 'Expected ten parts.' }
for ($i = 1; $i -le $chapters.Count; $i++) {
    if ([int]$chapters[$i-1].Groups[1].Value -ne $i) { throw "Check Part $i" }
    $sections = [regex]::Matches($text, "(?m)^### $i\.(\d+) ")
    if ($sections.Count -eq 0) { throw "Empty Part $i" }
    for ($j = 1; $j -le $sections.Count; $j++) {
        if ([int]$sections[$j-1].Groups[1].Value -ne $j) { throw "Check section $i.$j" }
    }
}
$blocks = [regex]::Matches($allText, '(?ms)^```powershell\r?\n(.*?)^```')
if ($blocks.Count -eq 0) { throw 'No PowerShell examples found' }
$commands = @{}
$parametersChecked = 0
foreach ($block in $blocks) {
    $tokens = $null
    $errors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseInput(
        $block.Groups[1].Value, [ref]$tokens, [ref]$errors
    )
    if ($errors.Count) { throw "Invalid PowerShell in Windows networking book: $errors" }
    $calls = $ast.FindAll({
        param($node)
        $node -is [System.Management.Automation.Language.CommandAst]
    }, $true)
    foreach ($call in $calls) {
        $name = $call.GetCommandName()
        if ($name -notmatch '^(Get|Set|New|Add|Remove|Find|Test|Resolve)-(Net|Dns|Dhcp|Smb|Vpn|VM|WinEvent|Computer|WSMan)') { continue }
        if (-not $commands.ContainsKey($name)) {
            $commands[$name] = Get-Command -Name $name -CommandType Cmdlet,Function -ErrorAction SilentlyContinue |
                Select-Object -First 1
        }
        $cmd = $commands[$name]
        if (-not $cmd) { continue } # Some server roles are absent on the hosted runner.
        foreach ($element in $call.CommandElements) {
            if ($element -is [System.Management.Automation.Language.CommandParameterAst]) {
                $key = $element.ParameterName
                if (-not $cmd.Parameters.ContainsKey($key)) { throw "Unknown parameter -$key on $name" }
                $parametersChecked++
            }
        }
    }
}
$available = @($commands.Keys | Where-Object { $commands[$_] })
$missing = @($commands.Keys | Where-Object { -not $commands[$_] })
if ($parametersChecked -lt 1) { throw 'No named parameters could be checked.' }
Write-Output "PASS Windows network book order, $($blocks.Count) parsed blocks, $parametersChecked named parameters on $($available.Count) available commands"
if ($missing.Count) { Write-Output "Syntax only for missing commands: $($missing -join ', ')" }

