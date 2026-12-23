# Windows Authentication

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Name the credential verifier and the computer granting the session. Trace one user from desktop sign-in to a remote service and identify where credentials were checked.

## Sign-in Paths

### 1. Name the credential verifier

| Verifier | Protocol | Typical use |
|---|---|---|
| Credential Manager | Windows Vault, Credential Manager API | Stored passwords, certificates |
| Kerberos | Ticket-based sign-in, port 88 | Domain sign-in, service principal names |
| NTLM | Challenge-response, port 137/445 | Fallback when Kerberos fails, legacy systems |
| CredSSP | Delegated sign-in, port 443 | Remote desktop, remote assistance |
| Certificate-based | TLS, port 443 | Smart card, certificate authentication |

### 2. Trace one user from desktop sign-in to a remote service

```powershell
# Check the sign-in event
$filter = @{LogName='Security'; Id=4624; StartTime=(Get-Date).AddHours(-1)}
$events = @(Get-WinEvent -FilterHashtable $filter -MaxEvents 1)

# Extract sign-in details
$event = $events[0] | ForEach-Object { ConvertFrom-AuditXml -Document $_.ToXml() }
Write-Host "User: $($event.Actor)"
Write-Host "Logon Type: $($event.LogonType)"
Write-Host "Session ID: $($event.Session)"

# Check the service the user accessed
# For a file share:
net use Z: \\FS01.lab.example\Reports /persistent:no

# For a web service:
Invoke-WebRequest -Uri 'https://web.example.com' -UseBasicParsing
```

### 3. Identify where credentials were checked

| Check point | What is verified | Event ID |
|---|---|---|
| Local sign-in | Credential validity, account status | 4624 |
| Domain controller | Kerberos ticket validity, clock sync | 4768, 4769 |
| File server | Share and NTFS permissions | 4663, 5156 |
| Remote service | Token validity, delegation | 4624 (remote), 4625 (failed remote) |

## Logon Types

### 4. Logon types

| Type | Description | Typical use |
|---|---|---|
| 2 | Interactive logon | User sits at console |
| 3 | Network logon | Access to shared folder, printer |
| 4 | Batch logon | Scheduled tasks, services |
| 5 | Service logon | Service account sign-in |
| 7 | Unlock | Workstation unlock |
| 10 | RemoteInteractive | Remote desktop |

### 5. Read XML and follow a session

```powershell
# Load the helper function
. .\02-windows\powershell\scripts\ConvertFrom-AuditXml.ps1

# Parse a 4624 event
$filter = @{LogName='Security'; Id=4624; StartTime=(Get-Date).AddHours(-1)}
$event = @(Get-WinEvent -FilterHashtable $filter -MaxEvents 1) | ForEach-Object { ConvertFrom-AuditXml -Document $_.ToXml() }

# Extract actor (who signed in), target (who was accessed), and session
$actor = $event.Actor
$target = $event.Target
$session = $event.Session

Write-Host "Actor (sign-in): $actor"
Write-Host "Target (accessed): $target"
Write-Host "Session ID: $session"

# Follow the session to a subsequent event (e.g., 4688 for process creation)
$filter2 = @{LogName='Security'; StartTime=$event.TimeCreated; Id=4688}
$process = @(Get-WinEvent -FilterHashtable $filter2 -MaxEvents 1) | ForEach-Object { ConvertFrom-AuditXml -Document $_.ToXml() }

Write-Host "Subsequent process: $($process.SubjectUserName)"
```

## Sources and next steps

- [Windows course map](../../overview/docs/01-course-map.md] · [Windows logging book](../../logging/docs/README.md]
