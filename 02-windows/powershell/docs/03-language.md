# 03 · Build structured results with functions

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Write a function that accepts a hashtable and returns one custom object per entry. Distinguish a missing sample from zero.

## Prerequisites

- One Windows member server or workstation with Windows PowerShell 5.1 or PowerShell 7.
- [Windows lab overview](../../overview/docs/00-index.md) and [02 · Keep objects through the pipeline](02-objects.md).

## Steps

Use an array for ordered items and a hashtable [key and value collection] for lookups. Single quotes keep literal text. Double quotes expand variables. A function's local variables normally disappear on return, while any success output becomes part of its result.

### 1. Define a function with typed parameters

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

### 2. Call the function and inspect results

```powershell
$data = @(Measure-LabSpace -Free @{Data=9; Logs=10; Archive=$null})
$data
```

Wrap the call in `@()` to ensure the result is always an array, even when the function returns a single object. The `Data` volume should be `Low` (9 < 10), `Logs` should be `OK` (10 is not < 10), and `Archive` should be `Unknown` ($null).

### 3. Test boundary values

```powershell
Measure-LabSpace -Free @{Zero=0; Exact=10; Over=11} -Limit 10
```

Expect `Low`, `OK` and `OK` respectively. The exact boundary 10 is `OK` because the condition is `-lt` (less than), not `-le` (less than or equal).

### 4. Round-trip through JSON

```powershell
$data | ConvertTo-Json | ConvertFrom-Json | Where-Object State -eq 'Unknown'
```

JSON serialization preserves the custom object properties. The `Where-Object` filter confirms the `Unknown` state survived the round-trip.

### 5. Use Write-Verbose for diagnostics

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

## Verify

- The function returns one custom object per hashtable entry.
- `Data=9` produces `Low`, `Logs=10` produces `OK`, `Archive=$null` produces `Unknown`.
- Boundary test with `Zero=0`, `Exact=10`, `Over=11` produces `Low`, `OK`, `OK`.
- JSON round-trip preserves the `State` property.
- `Write-Verbose` output does not appear in the success stream.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Function returns nothing | All entries filtered out or no output emitted | Check the `foreach` loop and confirm at least one entry exists |
| `Unknown` state not produced | `$null` check missing or wrong | Compare `$null -eq $value` with `$value -eq $null` |
| Boundary 10 shows `Low` | Using `-le` instead of `-lt` | Check the comparison operator |
| JSON loses `State` property | Property name case or serialization issue | Compare `ConvertTo-Json` output with the original object |
| Verbose output appears in results | Using `Write-Output` instead of `Write-Verbose` | Check the diagnostic stream |

## References

- [About Functions](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_functions) · Microsoft
- [About Common Parameters](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_commonparameters) · Microsoft
- Continue with [04 · Work with paths, Registry and certificates](04-providers.md).
- [Course index](00-index.md)