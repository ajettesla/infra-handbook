[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
foreach ($disk in Get-Disk) {
    $base = [ordered]@{
        Computer = $env:COMPUTERNAME
        DiskNumber = $disk.Number
        BusType = [string]$disk.BusType
        PartitionStyle = [string]$disk.PartitionStyle
        DiskBytes = $disk.Size
        DiskHealth = [string]$disk.HealthStatus
        Offline = $disk.IsOffline
        Partition = $null
        PartitionBytes = $null
        Letter = $null
        FileSystem = $null
        FreeBytes = $null
        State = 'NoPartitions'
    }
    if ($disk.IsOffline -or $disk.PartitionStyle -eq 'RAW' -or !$disk.NumberOfPartitions) {
        if ($disk.IsOffline) { $base.State = 'Offline' }
        [pscustomobject]$base
        continue
    }
    foreach ($part in Get-Partition -DiskNumber $disk.Number) {
        $row = [pscustomobject]$base
        $row.Partition = $part.PartitionNumber
        $row.PartitionBytes = $part.Size
        $row.Letter = $part.DriveLetter
        $row.State = 'NoVolume'
        try {
            $vol = $part | Get-Volume -ErrorAction Stop | Select-Object -First 1
            if ($null -ne $vol) {
                $row.FileSystem = $vol.FileSystem
                $row.FreeBytes = $vol.SizeRemaining
                $row.State = 'Volume'
            }
        } catch {
            $row.State = 'VolumeQueryFailed'
            Write-Warning $_.Exception.Message
        }
        $row
    }
}
