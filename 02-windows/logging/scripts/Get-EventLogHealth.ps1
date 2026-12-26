#requires -Version 5.1
[CmdletBinding()]
param([string[]]$LogName = @('Application','System','Security'))
$ErrorActionPreference = 'Stop'
foreach ($name in $LogName) {
    $log = $null
    $old = $null
    $new = $null
    $status = 'Read'
    try {
        $log = Get-WinEvent -ListLog $name -ErrorAction Stop
        if ($log.RecordCount -eq 0) { $status = 'Empty' }
        elseif ($null -eq $log.RecordCount) { $status = 'Unknown' }
        else {
            $old = Get-WinEvent -LogName $name -Oldest -MaxEvents 1 -ErrorAction Stop
            $new = Get-WinEvent -LogName $name -MaxEvents 1 -ErrorAction Stop
        }
    } catch { $status = 'Unavailable or partial' }
    [pscustomobject]@{
        Computer = $env:COMPUTERNAME
        CollectedUtc = [datetime]::UtcNow.ToString('o')
        LogName = $name
        Enabled = if ($log) { $log.IsEnabled } else { $null }
        LogMode = if ($log) { [string]$log.LogMode } else { $null }
        SizeMiB = if ($log -and $null -ne $log.FileSize) { [math]::Round($log.FileSize / 1MB, 2) } else { $null }
        MaxMiB = if ($log) { [math]::Round($log.MaximumSizeInBytes / 1MB, 2) } else { $null }
        RecordCount = if ($log) { $log.RecordCount } else { $null }
        OldestUtc = if ($old) { $old.TimeCreated.ToUniversalTime().ToString('o') } else { $null }
        NewestUtc = if ($new) { $new.TimeCreated.ToUniversalTime().ToString('o') } else { $null }
        ReadStatus = $status
    }
}
