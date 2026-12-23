[CmdletBinding()]
param([string]$OutputDirectory='C:\LabReports')
$ErrorActionPreference = 'Stop'
try {
    $stamp = [datetime]::UtcNow.ToString('yyyyMMddTHHmmssfffZ',[Globalization.CultureInfo]::InvariantCulture)
    $rows = foreach ($name in 'System','Application') {
        $c = Get-WinEvent -ListLog $name
        [pscustomobject]@{
            Utc=$stamp
            Computer=$env:COMPUTERNAME
            Identity=[Security.Principal.WindowsIdentity]::GetCurrent().Name
            Channel=$name
            Enabled=$c.IsEnabled
            Count=$c.RecordCount
            CapacityBytes=$c.MaximumSizeInBytes
            Mode=[string]$c.LogMode
        }
    }
    $path = Join-Path $OutputDirectory "$env:COMPUTERNAME-$stamp.csv"
    $rows | Export-Csv -LiteralPath $path -Encoding UTF8 -NoTypeInformation -NoClobber
    if (@(Import-Csv -LiteralPath $path).Count -ne 2) { throw 'Incomplete report' }
    exit 0
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 1
}
