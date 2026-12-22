# Validate one local ChannelHealth export. Reading an existing file is the only operation.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$LiteralPath,
    [Parameter(Mandatory)][DateTimeOffset]$Since,
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$ExpectedIdentity,
    [ValidateNotNullOrEmpty()][string]$ExpectedComputer = $env:COMPUTERNAME,
    [DateTimeOffset]$Until = [DateTimeOffset]::UtcNow
)
$ErrorActionPreference = 'Stop'
if ($Since -gt $Until) { throw 'Invalid time window' }
$item = Get-Item -LiteralPath $LiteralPath
if ($item -isnot [System.IO.FileInfo]) { throw 'Expected one local report file' }
$rows = @(Import-Csv -LiteralPath $item.FullName -Encoding UTF8)
if ($rows.Count -ne 2) { throw 'Expected exactly two rows' }
foreach ($name in 'Application','System') {
    if (@($rows | Where-Object { $_.Channel -ceq $name }).Count -ne 1) {
        throw 'Expected one Application row and one System row'
    }
}
$stamp = [string]$rows[0].Utc
$format = "yyyyMMdd'T'HHmmssfff'Z'"
$style = [Globalization.DateTimeStyles]::AssumeUniversal -bor [Globalization.DateTimeStyles]::AdjustToUniversal
$time = [DateTimeOffset]::ParseExact($stamp, $format, [Globalization.CultureInfo]::InvariantCulture, $style)
if ($time -lt $Since -or $time -gt $Until) { throw 'Report timestamp outside the requested run' }
foreach ($row in $rows) {
    if ($row.Utc -cne $stamp) { throw 'Rows from different runs' }
    if ($row.Computer -ne $ExpectedComputer) { throw 'Unexpected computer' }
    if ($row.Identity -ne $ExpectedIdentity) { throw 'Unexpected account' }
    if ($row.Enabled -notin 'True','False' -or $row.CapacityBytes -notmatch '^[1-9][0-9]*$' -or
        !$row.Mode -or ($row.Count -and $row.Count -notmatch '^[0-9]+$')) {
        throw 'Invalid channel details'
    }
}
if ($item.Name -ne "$ExpectedComputer-$stamp.csv") { throw 'Filename disagrees with report' }
[pscustomobject]@{
    Result = 'Matched'
    Computer = $ExpectedComputer
    Identity = $ExpectedIdentity
    TimeUtc = $time.UtcDateTime
    ChannelCount = $rows.Count
}
