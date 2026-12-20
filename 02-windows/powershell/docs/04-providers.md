# 04 · Work with paths, Registry and certificates

> **Draft lab** · Windows 11 or Server 2022 · Run from the checkout root · Live test pending

A provider [adapter exposing a store as named paths] gives the file system, Registry, environment and certificate store a common interface. Properties and permissions differ by store. The example writes only a new temporary file.

## Lab

```powershell
Get-PSDrive | Select-Object Name,Provider
Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' |
    Select-Object ProductName,CurrentBuild
Get-ChildItem Cert:\CurrentUser\My | Select-Object NotAfter,HasPrivateKey
$f = Join-Path $env:TEMP ("report-[{0}].csv" -f [guid]::NewGuid())
try {
    Get-Process | Select-Object -First 3 Name,Id |
        Export-Csv -LiteralPath $f -NoTypeInformation -Encoding UTF8 -NoClobber
    Import-Csv -LiteralPath $f | ForEach-Object { [int]$_.Id }
} finally {
    if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f }
}
```

## Read the result and recover

Brackets have wildcard meaning under Path. LiteralPath handles them as characters. CSV types come back as strings, so convert before comparison. Encoding defaults and UTF-8 byte order marks differ between engines. Check an accented sample through the downstream parser. Certificate listings may be empty for a new user. Keep private keys and full environment dumps out of reports.

## Reference

[Technical documentation](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_providers)

[Course index](00-index.md) · [03 · Build structured results with functions](03-language.md) · [05 · Validate input and package a command](05-functions.md)
