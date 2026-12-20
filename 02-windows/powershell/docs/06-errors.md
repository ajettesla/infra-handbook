# 06 · Handle errors and preview changes

> **Draft lab** · Windows 11 or Server 2022 · Run from the checkout root · Live test pending

Some cmdlet errors allow later operations to continue. Use -ErrorAction Stop when a missing input makes the remaining operation invalid. Native executables also return an exit code. Capture it immediately.

## Lab

```powershell
function New-LabFolder {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)][string]$Path)
    if ($PSCmdlet.ShouldProcess($Path,'Create directory')) {
        New-Item -ItemType Directory -Path $Path -ErrorAction Stop
    }
}
$dir = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
New-LabFolder $dir -WhatIf
Test-Path -LiteralPath $dir
try { Get-Item -LiteralPath $dir -ErrorAction Stop }
catch { $_.CategoryInfo.Category }
cmd.exe /d /c 'exit 7'
$code = $LASTEXITCODE
$code
```

## Read the result and recover

Expect a preview, False, an item lookup error and exit 7 under default native command handling. A dry run works only when the function checks ShouldProcess before each change. Keep non-reversible work outside retries. For batches record one outcome per input, including errors, and fail the job when required outputs are incomplete. No folder should exist.

## Reference

[Technical documentation](https://learn.microsoft.com/en-us/powershell/scripting/learn/deep-dives/everything-about-shouldprocess)

[Course index](00-index.md) · [05 · Validate input and package a command](05-functions.md) · [07 · Inventory local access and resources](07-local.md)
