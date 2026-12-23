# Windows Detection Engineering: Complete Guide

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

This chapter provides a complete guide to Windows detection engineering, from understanding the detection catalogue to testing event sequences offline. Learn how to follow one event to the collector, then test three related event sequences offline. A SIEM [system that collects and searches security events] can only check the fields it receives.

## 1. Detection Catalogue

### 53. Accounts and Authentication

| Detection case | Event IDs to check | What it proves |
|---|---|---|
| Multiple failed logons for one user | 4625, 4672, 4624 (failure) | Possible password brute-force or misuse |
| Failures across distinct users from one address | 4624, 4625, 4688 | Possible credential stuffing or compromised machine |
| Legitimate sign-in pattern | 4624 (success), 4688 (process creation) | Normal sign-in with expected process |

### 54. Directory and Trust Changes

| Detection case | Event IDs to check | What it proves |
|---|---|---|
| AD object created | 5136, 4662, 4663 | New user, group or computer object |
| AD object deleted | 5136 with deletion, 4660, 4661 | Removed directory object |
| Trust relationship changed | 4668, 4672, 4717 | Domain trust modification |

### 55. Endpoint Changes

| Detection case | Event IDs to check | What it proves |
|---|---|---|
| Legitimate software installation | 4688 (signed image), 4663 (file write), 1116 (defender) | Approved application installation |
| Process parent-child relationship | 4688, Sysmon 1, 2 | Legitimate update chain or suspicious chain |
| Defender detection event | 5007 (config change), 1116 (detection), 1117 (action) | Antivirus detection and action |

### 56. Network and Remote Access

| Detection case | Event IDs to check | What it proves |
|---|---|---|
| Remote session records | 4624 with LogonType 3, 5156/5157 (firewall) | Remote interactive or network logon |
| Sequence of remote events | 4624 (multiple types), 5156, 5158 | Same session across multiple hosts |

### 57. Data Access and Movement

| Detection case | Event IDs to check | What it proves |
|---|---|---|
| Share check without read | 5156, 5158, 4663 | Client queried share metadata |
| File read event | 4663, 4656, 4658 | Actual file data read |
| Evidence of data transfer | 5156, 5158, network connection events | Data likely moved off system |

### 58. Multi-Event Detections

| Detection case | Event sequence | What it proves |
|---|---|---|
| Chain of three events | 4624 → 4688 → 4656 | User signed in, created process, accessed file |
| One rejected match for each chain | Same as above but with denied access | Legitimate action vs. suspicious chain |

## 2. Follow One Event to the Collector

### Prove Delivery from Source to Detection

1. Source machine: Enable the required audit category and verify event 4624 appears in Security log.
2. Forwarding: Configure Windows Event Forwarding (WEF) or a custom collector subscription.
3. Collector: Verify the event appears in the SIEM/collector with expected fields (Actor, Target, Session, Product).
4. Parse: Use `ConvertFrom-AuditXml` to extract named fields from the event XML.
5. Negative test: Verify that a deliberately missing event (e.g., 4688 without 4624) is not flagged.

```powershell
# Source: Enable audit and verify
auditpol.exe /set /subcategory:"Logon/Logoff" /success:enable
Get-WinEvent -LogName Security -FilterHashtable @{Id=4624; StartTime=(Get-Date).AddHours(-1)} | Select-Object TimeCreated, Id, RecordId

# Forward: Check subscription health
wevtutil es | Select-Object Name, State, SubscriptionType, EventSource

# Collector: Parse the event
$filter = @{LogName='Security'; ProviderName='Microsoft-Windows-Security-Auditing'; Id=4624}
$event = @(Get-WinEvent -FilterHashtable $filter -MaxEvents 1) | ForEach-Object { ConvertFrom-AuditXml -Document $_.ToXml() }
$event.Actor, $event.Target, $event.Session
```

### Test Three Related Event Sequences Offline

```powershell
# Load three events from a single machine's Security log
$since = (Get-Date).AddHours(-24)
$filter = @{LogName='Security'; StartTime=$since}
$events = @(Get-WinEvent -FilterHashtable $filter -MaxEvents 100)

# Look for the sequence: sign-in → process creation → file access
$signIn = $events | Where-Object { $_.Id -eq 4624 }
$process = $events | Where-Object { $_.Id -eq 4688 }
$fileAccess = $events | Where-Object { $_.Id -eq 4663 }

Write-Host "Sign-in events: $($signIn.Count)"
Write-Host "Process creation events: $($process.Count)"
Write-Host "File access events: $($fileAccess.Count)"

# Verify temporal ordering
if ($signIn.Count -gt 0 -and $process.Count -gt 0) {
    $firstSignIn = $signIn | Sort-Object TimeCreated | Select-Object -First 1
    $firstProcess = $process | Where-Object { $_.TimeCreated -ge $firstSignIn.TimeCreated } | Sort-Object TimeCreated | Select-Object -First 1
    Write-Host "First sign-in at: $($firstSignIn.TimeCreated)"
    Write-Host "First process after sign-in at: $($firstProcess.TimeCreated)"
}
```

## 3. Sequence Tests

### 58. Multi-Event Detections

Run three offline examples and explain one rejected match for each chain.

```powershell
# Example chain: 4624 → 4688 → 4656 (sign-in → process → registry change)
$since = (Get-Date).AddHours(-1)
$filter = @{LogName='Security'; StartTime=$since}
$events = @(Get-WinEvent -FilterHashtable $filter)

# Step 1: Find a 4624 event
$signIn = $events | Where-Object { $_.Id -eq 4624 } | Select-Object -First 1
if (-not $signIn) { throw 'No 4624 event found' }

# Step 2: Find a 4688 event within 5 minutes after the sign-in
$process = $events | Where-Object { 
    $_.TimeCreated -ge $signIn.TimeCreated -and $_.TimeCreated -le $signIn.TimeCreated.AddMinutes(5) -and $_.Id -eq 4688
} | Select-Object -First 1
if (-not $process) { throw 'No 4688 event found within 5 minutes' }

# Step 3: Find a 4656 event within 5 minutes after the process creation
$registryChange = $events | Where-Object {
    $_.TimeCreated -ge $process.TimeCreated -and $_.TimeCreated -le $process.TimeCreated.AddMinutes(5) -and $_.Id -eq 4656
} | Select-Object -First 1
if (-not $registryChange) { throw 'No 4656 event found within 5 minutes' }

Write-Host "Complete chain found:"
Write-Host "  Sign-in: $($signIn.TimeCreated) by $($signIn.Actor)"
Write-Host "  Process: $($process.TimeCreated) by $($process.SubjectUserName)"
Write-Host "  Registry change: $($registryChange.TimeCreated) with $($registryChange.Details)"
```

### Rejected Match Example

Explain why one chain was rejected: perhaps the events were from different users, the time gap was too large, or the process was signed by a different account.

## Sources and Next Steps

- [Detection cases catalogue](../../detections/docs/01-catalogue.md) · [Windows course map](../../overview/docs/01-course-map.md] · [Windows logging book](../../logging/docs/00-index.md]
