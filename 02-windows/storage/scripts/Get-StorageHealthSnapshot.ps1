<#
.SYNOPSIS
Read-only Windows storage health snapshot; use ConvertTo-Json or inspect the object.
.DESCRIPTION
Collects locally visible disks/partitions/volumes, pools, virtual disks, jobs,
optionally reliability counters, and a bounded slice of System storage events.
Each section records errors rather than silently interpreting missing data as healthy.
No configuration, disk, event, or repair operation is performed.
#>
[CmdletBinding()]
param(
    [ValidateRange(1,168)][int]$Hours = 24,
    [ValidateRange(1,500)][int]$MaxEvents = 100,
    [switch]$IncludeReliability
)

function Read-Section {
    param([string]$Name, [scriptblock]$Query)
    try {
        $records = @(& $Query)
        [pscustomobject]@{ Name=$Name; State='Queried'; Count=$records.Count; Items=$records; Error=$null }
    } catch {
        [pscustomobject]@{ Name=$Name; State='QueryFailed'; Count=$null; Items=@(); Error=$_.Exception.Message }
    }
}

$start = (Get-Date).AddHours(-$Hours)
$sections = @(
    Read-Section 'Disks' {
        Get-Disk -ErrorAction Stop | Select-Object Number,FriendlyName,UniqueId,SerialNumber,BusType,
            Size,LogicalSectorSize,PhysicalSectorSize,PartitionStyle,IsBoot,IsSystem,IsOffline,
            IsReadOnly,HealthStatus,OperationalStatus
    }
    Read-Section 'Partitions' {
        Get-Partition -ErrorAction Stop | Select-Object DiskNumber,PartitionNumber,DriveLetter,
            Offset,Size,Type,GptType,AccessPaths
    }
    Read-Section 'Volumes' {
        Get-Volume -ErrorAction Stop | Select-Object DriveLetter,Path,FileSystemLabel,FileSystem,
            AllocationUnitSize,Size,SizeRemaining,HealthStatus,OperationalStatus
    }
    Read-Section 'PhysicalDisks' {
        Get-PhysicalDisk -ErrorAction Stop | Select-Object UniqueId,FriendlyName,SerialNumber,
            MediaType,CanPool,CannotPoolReason,Size,HealthStatus,OperationalStatus
    }
    Read-Section 'Pools' {
        Get-StoragePool -IsPrimordial $false -ErrorAction Stop | Select-Object FriendlyName,
            UniqueId,Size,AllocatedSize,HealthStatus,OperationalStatus
    }
    Read-Section 'VirtualDisks' {
        Get-VirtualDisk -ErrorAction Stop | Select-Object FriendlyName,UniqueId,
            ResiliencySettingName,ProvisioningType,Size,FootprintOnPool,HealthStatus,OperationalStatus
    }
    Read-Section 'Jobs' {
        Get-StorageJob -ErrorAction Stop | Select-Object Name,JobState,PercentComplete,ElapsedTime
    }
    Read-Section 'SystemEvents' {
        # Bounded candidate IDs; intentionally preserve provider name for later validation.
        try {
            Get-WinEvent -FilterHashtable @{
                LogName='System'; StartTime=$start; Id=7,51,55,98,129,153,157
            } -MaxEvents $MaxEvents -ErrorAction Stop |
                Select-Object TimeCreated,ProviderName,Id,RecordId,LevelDisplayName
        } catch {
            # No matching events differs from access denied or an unavailable channel.
            if ($_.FullyQualifiedErrorId -notlike 'NoMatchingEventsFound*') { throw }
        }
    }
)
if ($IncludeReliability) {
    $sections += Read-Section 'Reliability' {
        Get-PhysicalDisk -ErrorAction Stop | Get-StorageReliabilityCounter -ErrorAction Stop |
            Select-Object DeviceId,Temperature,Wear,PowerOnHours,ReadErrorsTotal,WriteErrorsTotal
    }
}

[pscustomobject]@{
    Computer = $env:COMPUTERNAME
    CollectedUtc = [datetime]::UtcNow.ToString('o')
    WindowStartUtc = $start.ToUniversalTime().ToString('o')
    CandidateEventLimit = $MaxEvents
    Sections = $sections
}
