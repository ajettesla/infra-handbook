# 03 · Build structured results with functions

> **Draft lab** · Windows 11 or Server 2022 · Run from the checkout root · Live test pending

Use an array for ordered items and a hashtable [key and value collection] for lookups. Single quotes keep literal text. Double quotes expand variables. A function's local variables normally disappear on return, while any success output becomes part of its result.

## Lab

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
$data = @(Measure-LabSpace -Free @{Data=9; Logs=10; Archive=$null})
$data
$data | ConvertTo-Json | ConvertFrom-Json | Where-Object State -eq 'Unknown'
```

## Read the result and recover

Expect Low, OK and Unknown for Data, Logs and Archive respectively. The exact boundary 10 is OK. A missing sample must stay separate from zero. Test 0, 10 and 11. Use Write-Verbose for diagnostics so callers can count only result objects. Close the practice session to remove the function.

## Reference

[Technical documentation](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_functions)

[Course index](00-index.md) · [02 · Keep objects through the pipeline](02-objects.md) · [04 · Work with paths, Registry and certificates](04-providers.md)
