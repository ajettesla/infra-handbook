# 06 · Handle errors and preview changes

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Use `-ErrorAction Stop` when a missing input makes the remaining operation invalid. Preview changes with `-WhatIf`. Capture native executable exit codes immediately.

## Prerequisites

- One Windows member server or workstation with Windows PowerShell 5.1 or PowerShell 7.
- [Windows lab overview](../../overview/docs/00-index.md) and [05 · Validate input and package a command](05-functions.md).

## Steps

Some cmdlet errors allow later operations to continue. Use `-ErrorAction Stop` when a missing input makes the remaining operation invalid. Native executables also return an exit code. Capture it immediately.

### 1. Define a function with ShouldProcess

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

### 2. Test with -WhatIf

```powershell
$dir = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
New-LabFolder $dir -WhatIf
Test-Path -LiteralPath $dir
```

`-WhatIf` shows what would happen without making changes. `Test-Path` should return `False` because the directory was not created.

### 3. Catch a missing item error

```powershell
try { Get-Item -LiteralPath $dir -ErrorAction Stop }
catch { $_.CategoryInfo.Category }
```

`Get-Item` with `-ErrorAction Stop` throws a terminating error when the path does not exist. The `catch` block captures the error and `$_.CategoryInfo.Category` shows the error category, which should be `ObjectNotFound`.

### 4. Capture native executable exit code

```powershell
cmd.exe /d /c 'exit 7'
$code = $LASTEXITCODE
$code
```

Native executables do not throw PowerShell exceptions. They return an exit code in `$LASTEXITCODE`. Capture it immediately before another native command runs. The exit code should be `7`.

### 5. Understand dry run limitations

A dry run works only when the function checks `ShouldProcess` before each change. If the function makes multiple changes, check `ShouldProcess` before each one. Keep non-reversible work outside retries. For batches record one outcome per input, including errors, and fail the job when required outputs are incomplete.

## Verify

- `New-LabFolder $dir -WhatIf` shows a preview without creating the directory.
- `Test-Path -LiteralPath $dir` returns `False`.
- `Get-Item -LiteralPath $dir -ErrorAction Stop` throws a terminating error.
- The `catch` block captures the error category as `ObjectNotFound`.
- `cmd.exe /d /c 'exit 7'` returns exit code `7` in `$LASTEXITCODE`.
- No folder should exist after the test.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| `-WhatIf` still creates the directory | `ShouldProcess` not checked or wrong condition | Compare `$PSCmdlet.ShouldProcess($Path, 'Create directory')` with the actual change |
| Error not caught by `try/catch` | `-ErrorAction Stop` missing or wrong error action | Check the cmdlet parameters and error action preference |
| `$LASTEXITCODE` is wrong | Another native command ran first | Capture `$LASTEXITCODE` immediately after the native command |
| Function ignores `-Confirm` | `SupportsShouldProcess` missing or `ShouldProcess` not used | Compare `[CmdletBinding(SupportsShouldProcess)]` and the `if` condition |
| Batch continues after error | Non-terminating error or missing `-ErrorAction Stop` | Check the error action and whether the operation should continue |

## References

- [About ShouldProcess](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_shouldprocess) · Microsoft
- [About Try Catch Finally](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_try_catch_finally) · Microsoft
- [About Automatic Variables](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_automatic_variables) · Microsoft
- Continue with [07 · Inventory local access and resources](07-local.md).
- [Course index](00-index.md)