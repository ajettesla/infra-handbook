# 02 · Keep objects through the pipeline

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Sort actual numbers, not display strings. Inspect object properties and preserve structured data through the pipeline.

## Prerequisites

- One Windows member server or workstation with Windows PowerShell 5.1 or PowerShell 7.
- [Windows lab overview](../../overview/docs/00-index.md) and [01 · Choose the shell and find commands](01-shell.md).

## Steps

A pipeline [sequence passing results between commands] normally passes typed objects. Display formatting is a final step. Sorting strings that contain sizes produces a different order from sorting actual numbers.

### 1. Inspect object properties

```powershell
$p = Get-Process
$p | Get-Member -MemberType Property | Select-Object -First 8
```

`Get-Member` shows the properties and methods available on the object type. `Process` objects have properties like `WorkingSet64`, `PagedMemorySize64`, `CPU` and `StartTime`. These are typed values, not strings.

### 2. Sort by actual numbers

```powershell
$rows = $p | Where-Object WorkingSet64 -gt 0 |
    Sort-Object WorkingSet64 -Descending |
    Select-Object -First 8 Name, Id, @{Name='MiB'; Expression={[math]::Round($_.WorkingSet64/1MB, 1)}}
$rows | Format-Table -AutoSize
```

The calculated `MiB` property still holds a number. `Format-Table` is a display step, not a data transformation. Sorting strings like `"1,234 MiB"` produces alphabetical order, not numeric order.

### 3. Group and count

```powershell
$p | Group-Object ProcessName | Sort-Object Count -Descending | Select-Object -First 5 Count, Name
```

`Group-Object` creates groups based on a property. Each group has a `Count` property and a `Name` property. The original objects are preserved inside each group.

### 4. Export structured data

```powershell
$rows | ConvertTo-Json -Depth 3
$rows | ConvertTo-Csv -NoTypeInformation
$rows | Export-Csv -Path "$env:TEMP\processes.csv" -NoTypeInformation
```

`ConvertTo-Json` and `ConvertTo-Csv` preserve the structured data. `Export-Csv` writes to a file. Use `-NoTypeInformation` to avoid the type header line.

## Verify

- The calculated `MiB` property holds a number, not a formatted string.
- Sorting by `WorkingSet64` produces numeric order.
- `Group-Object` counts match the original captured list.
- Exported JSON or CSV preserves the original fields.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Sort order looks wrong | Sorting strings instead of numbers | Compare `$rows[0].GetType()` with `($rows | Format-Table | Select-Object -First 1).GetType()` |
| Calculated property lost after export | Formatted output exported instead of objects | Use `ConvertTo-Json` or `Export-Csv` before formatting |
| Process list changes between reads | Processes exit or start between snapshots | Take a fresh snapshot with `$p = Get-Process` before each comparison |
| `Group-Object` count seems wrong | Grouping on a property that changes | Check the grouping property and inspect individual groups |

## References

- [About Pipelines](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_pipelines) · Microsoft
- [About Calculated Properties](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_calculated_properties) · Microsoft
- Continue with [03 · Build structured results with functions](03-language.md).
- [Course index](00-index.md)