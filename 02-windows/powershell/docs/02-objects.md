# 02 · Keep objects through the pipeline

> **Draft lab** · Windows 11 or Server 2022 · Run from the checkout root · Live test pending

A pipeline [sequence passing results between commands] normally passes typed objects. Display formatting is a final step. Sorting strings that contain sizes produces a different order from sorting actual numbers.

## Lab

```powershell
$p = Get-Process
$p | Get-Member -MemberType Property | Select-Object -First 8
$rows = $p | Where-Object WorkingSet64 -gt 0 |
    Sort-Object WorkingSet64 -Descending |
    Select-Object -First 8 Name,Id,@{Name='MiB';Expression={[math]::Round($_.WorkingSet64/1MB,1)}}
$rows | Format-Table -AutoSize
$p | Group-Object ProcessName | Sort-Object Count -Descending | Select-Object -First 5 Count,Name
$rows | ConvertTo-Json -Depth 3
```

## Read the result and recover

The calculated MiB property still holds a number. Group counts describe the same captured list. Processes may exit between readings. Compare `($rows | Format-Table | Select-Object -First 1).GetType()` with `$rows[0].GetType()` to see why exporting formatted output loses the original fields. Take a fresh snapshot when comparing timestamps. No cleanup required.

## Reference

[Technical documentation](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_pipelines)

[Course index](00-index.md) · [01 · Choose the shell and find commands](01-shell.md) · [03 · Build structured results with functions](03-language.md)
