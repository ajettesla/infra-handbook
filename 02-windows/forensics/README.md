# Windows Forensics

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Build a timeline retaining original time, host, source and confidence. Document collection scope, tool version, file integrity, analysis copy and unanswered questions.

## Investigation Guide

### 1. Evidence collection scope

| Evidence type | Source | Collection method | Notes |
|---|---|---|---|
| Event logs | Security, System, Application | `Get-WinEvent`, `wevtutil` | Preserve original channels; do not clear real logs |
| Registry hives | SYSTEM, SOFTWARE, SAM | `reg.exe export`, copy of `%SystemRoot%\System32\Config` | Use supported tools only; note bitness mismatch |
| File system | NTFS volumes | `Get-FileHash`, `copy` directory tree | Capture hashes before and after analysis |
| Process memory | Running processes | `procdump`, Process Explorer | Requires elevated privileges; volatile data |
| Network connections | TCP/UDP endpoints | `Get-NetTCPConnection`, `netstat` | Record both established and listening sockets |
| Time stamps | System clock, file metadata | `w32tm`, `Get-ItemProperty -Path * -Select-Object LastWriteTime` | Sync time before collection; note time zone |

### 2. Investigation workbook

Document the following for each investigation:

| Field | Description |
|---|---|
| Collection scope | What was collected and why |
| Tool version | Exact version of each tool used |
| File integrity | Hashes of original evidence before analysis |
| Analysis copy | Where the working copy was stored |
| Unanswered questions | Gaps that remain after the investigation |
| Confidence level | High / Medium / Low based on evidence quality |

### 3. Build a timeline

```powershell
# Collect events from the last 24 hours
$since = (Get-Date).AddHours(-24)
$filter = @{LogName='Security'; StartTime=$since}
$events = @(Get-WinEvent -FilterHashtable $filter -ErrorAction Stop)

# Sort by time and extract key fields
$timeline = $events | Sort-Object TimeCreated | Select-Object TimeCreated, Id, RecordId, @{N='Actor';E={($_.ToXml() | Select-String 'Name="TargetUserName"').Matches -replace '.*Name="|"', ''}}, @{N='Target';E={($_.ToXml() | Select-String 'Name="SubjectUserName"').Matches -replace '.*Name="|"', ''}}

# Export to CSV
$timeline | Export-Csv -Path 'C:\Forensics\Timeline.csv' -NoTypeInformation -Encoding UTF8
```

### 3.1 Read XML and follow a session

```powershell
# Load the helper function
. .\02-windows\powershell\scripts\ConvertFrom-AuditXml.ps1

# Parse one 4624 event
$filter = @{LogName='Security'; Id=4624; StartTime=(Get-Date).AddHours(-1)}
$event = @(Get-WinEvent -FilterHashtable $filter -MaxEvents 1) | ForEach-Object { ConvertFrom-AuditXml -Document $_.ToXml() }

# Extract actor (who signed in) and target (who was accessed)
$actor = $row.Actor
$target = $row.Target
$session = $row.Session

Write-Host "Actor: $actor"
Write-Host "Target: $target"
Write-Host "Session: $session"
```

### 3.2 Build a timeline retaining original time, host, source and confidence

```powershell
# Collect events from multiple logs
$logs = @('System', 'Security', 'Application')
$since = (Get-Date).AddHours(-24)

$timeline = foreach ($log in $logs) {
    $filter = @{LogName=$log; StartTime=$since}
    $events = @(Get-WinEvent -FilterHashtable $filter -ErrorAction Stop)
    foreach ($event in $events) {
        [pscustomobject]@{
            LogName = $log
            TimeUtc = $event.TimeCreated.ToUniversalTime()
            Source = $event.ProviderName
            Id = $event.Id
            RecordId = $event.RecordId
            # Extract actor/target from Security events only
            Actor = if ($log -eq 'Security') {
                ($event.ToXml() | Select-String 'Name="TargetUserName"').Matches -replace '.*Name="|"', ''
            } else {
                ''
            }
            Target = if ($log -eq 'Security') {
                ($event.ToXml() | Select-String 'Name="SubjectUserName"').Matches -replace '.*Name="|"', ''
            } else {
                ''
            }
        }
    }
}

# Sort by time and export
$timeline | Sort-Object TimeUtc | Export-Csv -Path 'C:\Forensics\Multi-Log-Timeline.csv' -NoTypeInformation -Encoding UTF8
```

## Sources and next steps

- [Investigation guide](../../forensics/docs/01-evidence.md) · [Investigation workbook](../../labs/docs/19-investigation-workbook.md] · [Windows course map](../../overview/docs/01-course-map.md] · [Windows logging book](../../logging/docs/README.md]
