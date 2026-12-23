# Windows Internals

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Follow a file read from a process to the disk and identify the service host by ID. Build a startup timeline and separate a planned restart from an unexpected power loss.

## Processes and Startup

### 1. Processes

A **process** is a running copy of a program. Windows gives it a process ID, or PID. A process can end while you work.

```powershell
# Read process sample
$sample = @(Get-Process | Select-Object ProcessName, Id, WorkingSet64)
$sample.Count
$sample[0] | Get-Member
$largest = @($sample |
    Where-Object { $_.WorkingSet64 -gt 0 } |
    Sort-Object WorkingSet64 -Descending |
    Select-Object -First 5 ProcessName, Id, WorkingSet64)
$largest
```

### 2. Boot and shutdown

A **startup timeline** separates planned restarts from unexpected power loss.

```powershell
# Build a startup timeline
$since = (Get-Date).AddHours(-1)
$filter = @{LogName='System'; StartTime=$since, Id=1,11,13}
$events = @(Get-WinEvent -FilterHashtable $filter -ErrorAction Stop)
$timeline = $events | Sort-Object TimeCreated | Select-Object TimeCreated, Id, Message

# Separate planned restart from unexpected power loss
# Event 1076: The computer has been rebooted
# Event 6008: The previous shutdown was unexpected
$restart = $events | Where-Object { $_.Id -eq 1076 }
$unexpected = $events | Where-Object { $_.Id -eq 6008 }

Write-Host "Restart events: $($restart.Count)"
Write-Host "Unexpected shutdowns: $($unexpected.Count)"
```

### 2.1 Boot and resources

Follow a file read from a process to the disk and identify the service host by ID.

```powershell
# Read one System event and its record ID
$first = Get-WinEvent -LogName System -MaxEvents 1 -ErrorAction Stop
$number = $first.RecordId
$again = Get-WinEvent -LogName System -FilterXPath "*[System[EventRecordID=$number]]" -MaxEvents 1 -ErrorAction Stop
$first, $again | Select-Object MachineName, LogName, ProviderName, Id, RecordId, TimeCreated
```

Expect two matching rows. XPath selects the saved number. The newest record might already have changed.

### 2.2 Processes and startup

```powershell
# Follow a file read from process to disk
$filter = @{LogName='System'; StartTime=(Get-Date).AddHours(-1)}
$events = @(Get-WinEvent -FilterHashtable $filter -MaxEvents 25)

# Look for event 28 (disk) or other I/O events
$ioEvents = $events | Where-Object { $_.Id -eq 28 } | Select-Object -First 5
$ioEvents | Select-Object TimeCreated, RecordId, Message
```

## Boot and Performance

### 3.1 Boot and resources

Build a startup timeline and separate a planned restart from an unexpected power loss.

```powershell
# Collect boot events
$since = (Get-Date).AddHours(-1)
$filter = @{LogName='System'; StartTime=$since}
$events = @(Get-WinEvent -FilterHashtable $filter -ErrorAction Stop)

# Identify key boot events
$bootEvents = @(
    1076,    # The computer has been rebooted
    6005,    # The event log service was started
    6006,    # The event log service was stopped
    6008,    # The previous shutdown was unexpected
    1074,    # The shutdown was initiated by a user
    1092,    # The process was terminated
    1100     # Windows is booting
)

$foundEvents = $events | Where-Object { $_.Id -in $bootEvents } | Select-Object TimeCreated, Id, Message
$bootEvents | ForEach-Object { Write-Host "Looking for ID $_: $($($foundEvents | Where-Object { $_.Id -eq $_ } | Select-Object -First 1.TimeCreated))" }
```

### 3.2 Performance monitoring

Compare CPU, memory, disk delay and collection rate under the same load.

```powershell
# Capture performance counters
$counters = @(
    '\Processor(_Total)\% Processor Time',
    '\Memory\Available MBytes',
    '\Memory\Committed Bytes',
    '\Memory\Pages Input/sec',
    '\PhysicalDisk(_Total)\Avg. Disk sec/Read',
    '\PhysicalDisk(_Total)\Avg. Disk sec/Write',
    '\Network Interface(*)\Bytes Total/sec'
)

$samples = Get-Counter -Counter $counters -SampleInterval 2 -MaxSamples 30 -ErrorAction Stop
$samples.CounterSamples | Group-Object Path | ForEach-Object {
    $sorted = @($_.Group.CookedValue | Sort-Object)
    $stats = $sorted | Measure-Object -Minimum -Maximum -Average
    $rank = [int][Math]::Ceiling(0.95 * $sorted.Count)
    [pscustomobject]@{
        Counter=$_.Name;Samples=$stats.Count;Min=$stats.Minimum;Mean=$stats.Average
        P95=$sorted[$rank - 1];Max=$stats.Maximum
    }
}
```

## Sources and next steps

- [Windows course map](../../overview/docs/01-course-map.md] · [Windows logging book](../../logging/docs/README.md]
