# Bounded, local, read-only diagnostic view. No messages, command lines or dump contents.
[CmdletBinding()]
param(
    [ValidateRange(1,500)][int]$MaxRows = 40,
    [ValidateRange(1,1440)][int]$Minutes = 15,
    [ValidateCount(0,8)][string[]]$CounterPath = @()
)
$since = (Get-Date).AddMinutes(-$Minutes)
function Get-BoundedDiagnosticRows {
    param([string]$Name,[scriptblock]$Query)
    try {
        $items = @(& $Query | Select-Object -First ($MaxRows+1))
        $state = 'OK'
        if ($items.Count -eq 0) { $state = 'NoRows' }
        elseif ($items.Count -gt $MaxRows) { $state = 'PossiblyTruncated' }
        [pscustomobject]@{ Name=$Name; Status=$state; Rows=@($items | Select-Object -First $MaxRows) }
    } catch {
        [pscustomobject]@{ Name=$Name; Status='QueryFailed'; ErrorId=$_.FullyQualifiedErrorId; Rows=@() }
    }
}
function Get-DiagnosticEvents {
    param([string]$Channel)
    try {
        $meta = Get-WinEvent -ListLog $Channel -ErrorAction Stop
        if (-not $meta.IsEnabled) {
            return [pscustomobject]@{Name=$Channel; Status='ChannelDisabled'; Rows=@()}
        }
        $events = @(Get-WinEvent -FilterHashtable @{LogName=$Channel;Level=1,2,3;StartTime=$since} -MaxEvents ($MaxRows+1) -ErrorAction Stop)
        $state = 'OK'
        if ($events.Count -eq 0) { $state = 'NoEvents' }
        elseif ($events.Count -gt $MaxRows) { $state = 'PossiblyTruncated' }
        [pscustomobject]@{Name=$Channel; Status=$state; Rows=@($events | Select-Object -First $MaxRows TimeCreated,MachineName,LogName,ProviderName,Id,RecordId,Level)}
    } catch {
        $state = 'QueryFailed'
        if ($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound*') { $state='NoEvents' }
        [pscustomobject]@{Name=$Channel; Status=$state; ErrorId=$_.FullyQualifiedErrorId; Rows=@()}
    }
}
$os = Get-BoundedDiagnosticRows 'Operating system' {
    Get-CimInstance Win32_OperatingSystem -ErrorAction Stop | Select Caption,Version,BuildNumber,LastBootUpTime,TotalVisibleMemorySize,FreePhysicalMemory
}
$procs = Get-BoundedDiagnosticRows 'Processes sorted by cumulative CPU seconds' {
    Get-Process -ErrorAction Stop | Sort-Object CPU -Descending |
        Select-Object Id,ProcessName,StartTime,CPU,WorkingSet64,PrivateMemorySize64,Handles
}
$services = Get-BoundedDiagnosticRows 'Services (running)' {
    Get-CimInstance Win32_Service -Filter "State='Running'" -ErrorAction Stop |
        Sort-Object Name | Select Name,State,ProcessId,StartMode
}
$tcp = Get-BoundedDiagnosticRows 'TCP listeners' {
    Get-NetTCPConnection -State Listen -ErrorAction Stop | Select LocalAddress,LocalPort,OwningProcess,State
}
$udp = Get-BoundedDiagnosticRows 'UDP endpoints' {
    Get-NetUDPEndpoint -ErrorAction Stop | Select LocalAddress,LocalPort,OwningProcess
}
$disks = Get-BoundedDiagnosticRows 'Volumes' {
    Get-Volume -ErrorAction Stop | Select DriveLetter,FileSystem,Size,SizeRemaining,HealthStatus
}
$counters = if ($CounterPath.Count -gt 0) {
    # Reject remote paths and wildcard expansions to keep cost and scope bounded.
    if (@($CounterPath | Where-Object { $_ -notmatch '^\\[^\\]' -or $_.Contains('*') }).Count -gt 0) {
        [pscustomobject]@{Name='Counters';Status='QueryFailed';ErrorId='OnlyExplicitLocalCounterPaths';Rows=@()}
    } else {
        Get-BoundedDiagnosticRows 'Counter samples (3, 1-second interval)' {
            Get-Counter -Counter $CounterPath -SampleInterval 1 -MaxSamples 3 -ErrorAction Stop |
                ForEach-Object {$_.CounterSamples} | Select Timestamp,Path,CookedValue,Status
        }
    }
} else {
    [pscustomobject]@{Name='Counters';Status='NotRequested';Rows=@()}
}
[pscustomobject]@{
    Computer=$env:COMPUTERNAME
    CapturedUtc=[datetime]::UtcNow
    WindowStartUtc=$since.ToUniversalTime()
    MaxRows=$MaxRows
    System=$os
    Processes=$procs
    Services=$services
    TCP=$tcp
    UDP=$udp
    Volumes=$disks
    Counters=$counters
    Events=@(Get-DiagnosticEvents 'System'; Get-DiagnosticEvents 'Application')
}
