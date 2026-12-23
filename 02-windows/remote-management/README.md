# Windows Remote Management

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Authorize scoped management access and separate host reachability from authentication and namespace rights.

## Contents

| Part | Question | Practice |
|---|---|---|
| [1 · Remote management](#part-1-remote-management) | Authorize scoped management access | Compare a remote shell, background job and management query |
| [2 · Remote logs](#part-2-remote-logs) | Read remote event logs | Separate listener failure from authentication or permission failure |
| [3 · Remote processes](#part-3-remote-processes) | Run remote commands | Compare execution contexts and second-hop behavior |

## Part 1 Remote management

### 1.1 Authorize scoped management access

Use an approved member server with working domain name resolution, time and remote access. Kerberos [the domain's ticket-based sign-in method] lets this exercise use your current domain identity.

```powershell
# Test management connectivity
$node = Read-Host 'Enter the approved full server name'
Test-WSMan -ComputerName $node -ErrorAction Stop

# Create a remote shell
$session = New-PSSession -ComputerName $node -Authentication Kerberos -ErrorAction Stop

# Run a command in the remote session
Invoke-Command -Session $session -ScriptBlock {
    [pscustomobject]@{
        Label = 'First check'
        Computer = $env:COMPUTERNAME
        User = (whoami.exe)
        Shell = $PSVersionTable.PSVersion.ToString()
    }
} -ArgumentList 'First check'

# Clean up
Remove-PSSession -Session $session
```

### 1.2 Compare a remote shell, background job and management query

| Method | What supplies the settings? | First comparison |
|---|---|---|
| PowerShell through WinRM | Listener, authentication method and named endpoint rights | Test-WSMan and New-PSSession |
| Windows management query | Transport, namespace access, provider and requested operation | New-CimSession |
| PowerShell 7 through SSH | Approved host key, configured PowerShell subsystem, allowed account and `New-PSSession -HostName` support | SSH key exchange and subsystem check |
| Remote Registry or file share | Separate service, remote access policy and object permissions | Check service status and object permissions |
| Remote Desktop or assisted support | Interactive sign-in rights or user consent for the specific support tool | Consent or admin credentials |

### 1.3 Second hop connection

The **second hop** is the connection from the first server to another resource. The original identity may be unavailable there.

```powershell
# First hop: run a report on the server
$sessions = New-PSSession -ComputerName $node -Authentication Kerberos
Invoke-Command -Session $sessions[0] -ScriptBlock {
    Get-Service -Name W32Time | Select-Object Name, Status
}

# Second hop: from the server to another resource
# This often fails because the original Kerberos ticket cannot delegate
# Use Constrained Delegation or Resource-Based Constrained Delegation

# Clean up
Remove-PSSession -Session $sessions[0]
```

## Part 2 Remote logs

### 2.1 Separate listener failure from authentication or permission failure

```powershell
# Test WinRM listener
winrm enumerate winrm/config/listener

# Test authentication
Test-WSMan -ComputerName $node -ErrorAction Stop

# Test namespace/provider access
$cim = New-CimSession -ComputerName $node -ErrorAction Stop
Get-CimInstance -CimSession $cim -ClassName Win32_Service -ErrorAction Stop
Remove-CimSession -CimSession $cim
```

### 2.2 Read remote event logs

```powershell
# Read Security log from remote computer
$filter = @{LogName='Security'; StartTime=(Get-Date).AddHours(-1)}
$events = @(Get-WinEvent -ComputerName $node -FilterHashtable $filter -ErrorAction Stop)
$events | Select-Object TimeCreated, Id, RecordId, @{N='Actor';E={($_.ToXml() | Select-String 'Name="TargetUserName"').Matches -replace '.*Name="|"', ''}}
```

## Part 3 Remote processes

### 3.1 Compare execution contexts

```powershell
# Check the execution context on the remote host
Invoke-Command -ComputerName $node -ScriptBlock {
    [pscustomobject]@{
        Computer = $env:COMPUTERNAME
        Account = [Security.Principal.WindowsIdentity]::GetCurrent().Name
        Engine = (Get-Process -Id $PID).Path
        Version = $PSVersionTable.PSVersion.ToString()
    }
}
```

### 3.2 Second hop behavior

```powershell
# Demonstrate second hop limitation
# When a server runs a command to another resource, the original identity
# may not be available. Use constrained delegation to enable this.

# Test with constrained delegation
$delegation = Get-ADUser -Identity 'LAB\FS01' -Properties msDS-AllowedToDelegateToClient
Write-Host "Constrained delegation targets: $($delegation.msDS-AllowedToDelegateToClient -join ', ')"
```

## Sources and next steps

- [Windows course map](../../overview/docs/01-course-map.md] · [Windows logging book](../../logging/docs/README.md]
