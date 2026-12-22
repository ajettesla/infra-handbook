# 08 · Remote work, sessions and the second hop

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Prepare a scoped WinRM endpoint on an authorized domain lab member. Create persistent PowerShell sessions, CIM sessions and background jobs. Understand the second hop problem and avoid wildcard TrustedHosts.

## Prerequisites

- One Windows member server or workstation with an authorized domain lab member.
- [Windows lab overview](../../overview/docs/00-index.md) and [07 · Inventory local access and resources](07-local.md).
- [WinRM lab](../../remote-management/docs/11-remote-management.md) for endpoint preparation.

## Steps

On an authorized domain lab member prepare a scoped endpoint using the [WinRM lab](../../remote-management/docs/11-remote-management.md). Use a DNS name and the current domain identity. A persistent PowerShell session retains remote state. CIM [Common Information Model] sessions query managed objects. SSH remoting needs PowerShell 7 and its configured SSH subsystem.

### 1. Test WSMan transport

```powershell
$node = Read-Host 'Approved lab server FQDN'
Test-WSMan $node
```

`Test-WSMan` establishes transport only. A successful response does not prove endpoint permissions or remote identity. Compare the output with the expected WSMan version.

### 2. Create a persistent PowerShell session

```powershell
$s = New-PSSession -ComputerName $node -Authentication Kerberos -ErrorAction Stop
try {
    Invoke-Command -Session $s -ScriptBlock { hostname.exe; whoami.exe }
} finally { Remove-PSSession $s }
```

`New-PSSession` creates a persistent session that retains remote state. `-Authentication Kerberos` uses Kerberos for authentication. `Invoke-Command` runs commands in the remote session. The `finally` block ensures the session is removed.

### 3. Run a background job

```powershell
$job = Invoke-Command -Session $s -AsJob -ScriptBlock { Get-Service W32Time }
$job | Wait-Job -Timeout 30 | Receive-Job
$job | Select-Object State
```

`-AsJob` runs the command as a background job. `Wait-Job -Timeout 30` waits up to 30 seconds. `Receive-Job` retrieves the results. A job still `Running` after the timeout needs inspection before cleanup.

### 4. Create a CIM session

```powershell
$c = New-CimSession -ComputerName $node
try {
    Get-CimInstance Win32_OperatingSystem -CimSession $c | Select-Object Caption, LastBootUpTime
} finally { Remove-CimSession $c }
```

`New-CimSession` creates a CIM session for querying managed objects. `Get-CimInstance` with `-CimSession` queries the remote system. The `finally` block ensures the session is removed.

### 5. Understand the second hop problem

A remote process may be unable to access a third server because the original credentials were not delegated. Prefer collecting locally and transferring through the authorized caller. Avoid wildcard TrustedHosts, embedded credentials and unrestricted delegation.

### 6. Compare SSH remoting

```powershell
# SSH remoting requires PowerShell 7 and a configured SSH subsystem
New-PSSession -HostName $node -UserName $account
```

SSH remoting needs PowerShell 7 and its configured SSH subsystem. Verify the host key before connecting. Compare `New-PSSession -HostName` with `New-PSSession -ComputerName` for different transport mechanisms.

## Verify

- `Test-WSMan` establishes transport to the remote node.
- `New-PSSession` creates a persistent session with Kerberos authentication.
- `Invoke-Command` runs commands in the remote session.
- Background jobs run and complete within the timeout.
- `New-CimSession` queries managed objects on the remote system.
- Sessions are removed in the `finally` block.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| `Test-WSMan` fails | WinRM not configured or firewall blocking | Check `winrm qc`, firewall rules, and network connectivity |
| `New-PSSession` fails | Endpoint permissions or authentication mismatch | Compare `Test-WSMan`, endpoint configuration, and Kerberos tickets |
| Job still `Running` after timeout | Long-running command or resource contention | Inspect job state with `Get-Job`, check remote system load |
| Second hop fails | Credentials not delegated | Check delegation settings, prefer local collection and transfer |
| SSH remoting fails | PowerShell 7 or SSH subsystem not configured | Check `pwsh` version, SSH subsystem configuration, and host key |
| CIM session fails | WMI not accessible or permissions wrong | Check `Get-CimInstance` with `-ErrorAction Stop`, compare namespace permissions |

## References

- [PS Remoting Second Hop](https://learn.microsoft.com/en-us/powershell/scripting/learn/remoting/ps-remoting-second-hop) · Microsoft
- [New-PSSession](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/new-pssession) · Microsoft
- [Invoke-Command](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/invoke-command) · Microsoft
- [New-CimSession](https://learn.microsoft.com/en-us/powershell/module/cimcmdlets/new-cimsession) · Microsoft
- Continue with [09 · Parse Windows events by field name](09-events.md).
- [Course index](00-index.md)