# 04 · Work with paths, Registry and certificates

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Use the file system, Registry and certificate store providers through a common interface. Handle literal paths, CSV type conversion and encoding differences.

## Prerequisites

- One Windows member server or workstation with Windows PowerShell 5.1 or PowerShell 7.
- [Windows lab overview](../../overview/docs/00-index.md) and [03 · Build structured results with functions](03-language.md).

## Steps

A provider [adapter exposing a store as named paths] gives the file system, Registry, environment and certificate store a common interface. Properties and permissions differ by store. The example writes only a new temporary file.

### 1. Inspect available providers

```powershell
Get-PSDrive | Select-Object Name, Provider
```

`Get-PSDrive` shows the drives and their providers. Common providers include `FileSystem`, `Registry`, `Environment`, `Certificate`, `Function`, `Variable` and `Alias`. Each provider has different properties and permissions.

### 2. Read Registry values

```powershell
Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' |
    Select-Object ProductName, CurrentBuild
```

Registry paths use the `HKLM:` or `HKCU:` prefix. `Get-ItemProperty` returns the values as properties on a single object. Compare `CurrentBuild` with the expected OS build.

### 3. Inspect the certificate store

```powershell
Get-ChildItem Cert:\CurrentUser\My | Select-Object NotAfter, HasPrivateKey
```

The certificate store provider uses `Cert:\` followed by the store location. `CurrentUser\My` is the personal certificate store for the current user. `NotAfter` shows the expiry date and `HasPrivateKey` indicates whether the private key is present.

### 4. Write and read a CSV file

```powershell
$f = Join-Path $env:TEMP ("report-[{0}].csv" -f [guid]::NewGuid())
try {
    Get-Process | Select-Object -First 3 Name, Id |
        Export-Csv -LiteralPath $f -NoTypeInformation -Encoding UTF8 -NoClobber
    Import-Csv -LiteralPath $f | ForEach-Object { [int]$_.Id }
} finally {
    if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f }
}
```

The file name contains brackets `[` and `]`, which have wildcard meaning under `Path`. Use `LiteralPath` to treat them as literal characters. `Export-Csv` writes the objects as CSV rows. `Import-Csv` reads them back, but all values come back as strings. Convert with `[int]$_.Id` before numeric comparison.

### 5. Understand encoding differences

```powershell
# Check the encoding used
$bytes = [System.IO.File]::ReadAllBytes($f)
$bytes[0..2] -join ','
```

Windows PowerShell 5.1 uses UTF-16LE by default for `Export-Csv`. PowerShell 7 uses UTF-8 without BOM by default. A byte order mark (BOM) is the three bytes `239,187,191` at the start of a UTF-8 file. Check an accented sample through the downstream parser to confirm encoding compatibility.

## Verify

- `Get-PSDrive` shows the expected providers.
- Registry values are read correctly from `HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion`.
- Certificate store listing works for `Cert:\CurrentUser\My`.
- The CSV file is written, read and removed without error.
- Brackets in the file name are handled by `LiteralPath`.
- CSV values are converted to the correct type before comparison.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| `LiteralPath` not found | File name mismatch or path typo | Compare `Test-Path -LiteralPath $f` with the actual file |
| CSV values are strings | `Import-Csv` returns strings by default | Convert with `[int]`, `[double]` or `[datetime]` before comparison |
| Accented characters garbled | Encoding mismatch between engines | Check BOM, compare `Export-Csv` encoding with the downstream parser |
| Certificate store empty | New user or store not populated | Check `Cert:\CurrentUser\My` and `Cert:\LocalMachine\My` separately |
| Registry access denied | Permissions or 32/64-bit redirection | Check `Get-ItemProperty` with `-ErrorAction Stop`, compare WOW64 view |

## References

- [About Providers](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_providers) · Microsoft
- [About wildcard characters](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_wildcard_characters) · Microsoft
- Continue with [05 · Validate input and package a command](05-functions.md).
- [Course index](00-index.md)