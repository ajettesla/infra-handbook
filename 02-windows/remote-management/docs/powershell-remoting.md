# 14.04 — PowerShell remote sessions, runspaces, jobs and the second hop

[14.03 WinRM](winrm-wsman.md) · [Chapter guide](../../14-remote-management/README.md) · [14.05 Remote Desktop →](rdp-rds.md)

**Prerequisites:** [03 PowerShell](../../powershell/docs/powershell-complete.md), 14.03 WinRM, and [11.04 delegation](../../authentication/docs/service-authentication-delegation.md). Lab endpoints must already be explicitly authorized. Live validation pending.

## 1. Where does a remote command run?

A runspace is a PowerShell engine execution environment with its own variables, functions, loaded modules and session state. PSRP (PowerShell Remoting Protocol) transports commands, pipeline data, errors and metadata between client and remote runspace. The endpoint determines language mode, command availability, startup configuration and execution context. For classic WS-Man remoting, wsmprovhost.exe commonly hosts the remote PowerShell plug-in; host process and edition can vary. SSH remoting starts the configured pwsh subsystem.

```mermaid
sequenceDiagram
    participant C as CL01 PowerShell
    participant W as FS01 WinRM
    participant P as Remote PowerShell endpoint
    participant O as FS01 OS
    C->>W: Authenticated WS-Man connection
    W->>P: Authorized endpoint and runspace
    C->>P: PSRP serialized command / arguments
    P->>O: Execute under effective target identity
    O-->>P: Local object / errors
    P-->>C: Serialized output and stream metadata
    C->>C: Deserialize and filter locally
```

CL01 does not run FS01's Get-Service locally. FS01's account, permissions, module versions and file paths apply. Querying a CIM provider differs from executing a generic shell. For read-only management prefer provider access or JEA rather than granting full endpoint.

## 2. Windows PowerShell versus PowerShell 7

```powershell
$PSVersionTable
Get-Command New-PSSession -Syntax
# On destination in Windows PowerShell, elevated:
Get-PSSessionConfiguration | Select-Object Name,PSVersion,Permission
```

Windows PowerShell in-box default endpoint is commonly Microsoft.PowerShell. PowerShell 7 installed side by side can register its own version-specific WS-Man endpoints using Enable-PSRemoting from that edition; inspect real names. Invoke-Command from PS7 does not automatically mean target uses PS7. Supply -ConfigurationName only after confirming supported registered endpoint and permissions. SSH-based PS7 session uses -HostName and configured subsystem rather than WinRM ConfigurationName.

## 3. One-shot vs persistent vs interactive

| Command | Use |
|---|---|
| Invoke-Command -ComputerName | One or more computers, temporary connection |
| New-PSSession | Persistent reusable session |
| Invoke-Command -Session | Execute in an existing remote context |
| Enter-PSSession | Interactive one-to-one remote prompt |
| Exit-PSSession | Leave prompt; previously created session may remain |
| Get-PSSession / Remove-PSSession | Inspect and clean sessions |
| Disconnect-/Connect-/Receive-PSSession | Supported disconnected WS-Man session scenarios |
| Copy-Item -ToSession / -FromSession | Approved explicit file transfer |

```powershell
# CL01: approved user, only against authorized test endpoint
$target = 'fs01.lab.example'
Invoke-Command -ComputerName $target -Authentication Kerberos -ScriptBlock {
    [pscustomobject]@{ Computer=$env:COMPUTERNAME; Identity=(whoami.exe); Engine=$PSVersionTable.PSVersion.ToString() }
}
$s = New-PSSession -ComputerName $target -Authentication Kerberos
try {
    Invoke-Command -Session $s -ScriptBlock { Get-Service EventLog | Select-Object Name,Status }
    Invoke-Command -Session $s -ScriptBlock { $labMarker='remote-state'; Get-Location }
    Invoke-Command -Session $s -ScriptBlock { $labMarker }
    Get-PSSession
} finally {
    Remove-PSSession $s
}
```

A nonadmin read-only CIM identity might be properly denied the unrestricted Microsoft.PowerShell endpoint. Run this only with an approved test endpoint/operator; for nonadmin roles use 14.07. If adding -UseSSL, default HTTPS port is 5986; verify first. Get-Credential prompts interactively for an explicitly authorized alternate identity. Never hard-code passwords or turn off certificate checks.

Interactive shell example with named session:

```powershell
$s = New-PSSession -ComputerName 'fs01.lab.example' -Authentication Kerberos
Enter-PSSession -Session $s
# In the remote prompt: hostname; whoami; Get-Location
# Exit only the interactive prompt:
Exit-PSSession
# In the local prompt:
Remove-PSSession $s
```

## 4. Pass data correctly

The engine serializes data into CLIXML for many remoting objects. Most complex returned objects become deserialized snapshots rather than live .NET objects with all original methods. Simple types can be rehydrated. Invoke methods or collect properties that need live objects on target, then return limited data.

```powershell
$name = 'EventLog'
Invoke-Command -ComputerName 'fs01.lab.example' -Authentication Kerberos -ScriptBlock {
    param([string]$ServiceName)
    Get-Service -Name $ServiceName -ErrorAction Stop | Select-Object Name,Status
} -ArgumentList $name

# $using: accesses a caller variable value; not a shared mutable remote variable
Invoke-Command -ComputerName 'fs01.lab.example' -Authentication Kerberos -ScriptBlock {
    Get-Service -Name $using:name | Select-Object Name,Status
} | Select-Object PSComputerName,Name,Status
```

Do not form remote script blocks using untrusted text concatenation. Use explicit parameters, validation and known operation sets. A local path C:\Lab\a.txt is not automatically FS01's path. Result variables live locally after return; persistent remote session state can hold data between commands. Format for display only at the end, not inside a pipeline intended for automation.

Use Get-Command -Syntax and Get-Help to verify which commands accept -ComputerName; many PowerShell 7 cmdlets dropped legacy remote parameters. Invoke-Command and CIM are distinct remote solutions.

## 5. Fan-out, jobs and timeout

```mermaid
flowchart LR
    C["Authorized CL01 orchestration"] --> Q["Finite target list and throttle limit"]
    Q --> A["FS01 remote runspace"]
    Q --> B["FS02 remote runspace"]
    A --> R["Per-host output or error"]
    B --> R
    R --> F["Local job results / structured report"]
```

Parallelism multiplies resource usage. Use a fixed approved target list and start with one host; do not discover or execute across an entire domain by default. For bounded read-only inventory:

```powershell
$targets = @('fs01.lab.example') # Add only approved second host after verification.
$job = Invoke-Command -ComputerName $targets -Authentication Kerberos -ThrottleLimit 2 -AsJob -ScriptBlock {
    Get-CimInstance Win32_OperatingSystem |
        Select-Object Caption,Version,LastBootUpTime
}
try {
    Wait-Job -Job $job -Timeout 60 | Out-Null
    $job.ChildJobs | Select-Object Location,State,HasMoreData
    Receive-Job -Job $job -Keep -ErrorAction Continue |
        Select-Object PSComputerName,Caption,Version,LastBootUpTime
    if ($job.State -notin 'Completed','Failed','Stopped') { Stop-Job $job }
} finally {
    if ($job.State -notin 'Completed','Failed','Stopped') { Stop-Job $job }
    Remove-Job $job
}
```

A client-side job is not a persistent scheduled service. Disconnected WS-Man sessions can continue operations under supported settings until timeout/quota; verify edition/endpoint support. Cancellation does not guarantee every already-started external process or change is undone. For long-running periodic jobs choose Task Scheduler/Windows service with approved account and separate log retention (Chapter 05/06). Inspect Get-Job child state/errors; "no data" is not success.

```powershell
$opt = New-PSSessionOption -OpenTimeout 30000 -OperationTimeout 30000
Get-Help New-PSSessionOption -Full
```

Timeouts are protocol/session options, not reliable wall-clock cancellation for all remote commands. Plan explicit application timeouts, retry only idempotent [safe to repeat] reads or reviewed idempotent changes, and reconcile actual server state after errors.

## 6. File transfer and remote script files

For selected approved endpoints/paths, Copy-Item transfers files within an existing session. A remote script invoked with -FilePath is read by the client and sent for execution; dependent files/modules on the client are not automatically copied. Verify origin/signature/hash first and avoid disabling execution policy.

```powershell
# First prepare an authorized local report script and target; this is a template.
Get-FileHash -Algorithm SHA256 'C:\Lab\Get-ApprovedReport.ps1'
Get-AuthenticodeSignature 'C:\Lab\Get-ApprovedReport.ps1'
# If script reviewed, supported and permitted by endpoint:
# Invoke-Command -Session $s -FilePath 'C:\Lab\Get-ApprovedReport.ps1'
# Copy-Item -Path 'C:\Lab\approved.txt' -Destination 'C:\Lab\approved.txt' -ToSession $s
```

Use a real existing session and pre-authorized destination; commented examples do not execute. File transfer may not be permitted by JEA. Prefer explicit transfer instead of delegating user credentials across hosts.

## 7. Why the second hop fails

```mermaid
sequenceDiagram
    participant A as CL01 administrator
    participant B as FS01 remote runspace
    participant C as FILE02 protected share
    A->>B: Kerberos authenticated remote session
    B->>B: Effective remote token
    B->>C: Read another network resource
    C-->>B: Denied if no applicable delegated/service identity
    B-->>A: Access error
```

The user authenticates to FS01 but usual remote session does not automatically provide reusable user credentials to access FILE02. Authorization on FILE02 must use an identity permitted there. Not every remote operation is performed as the caller; service and JEA run-as contexts can differ.

| Design | When to use |
|---|---|
| Client connects to both targets | Default: read A and B separately, join results locally |
| Explicit client-to-target file copy | Avoid target-to-third-host credential delegation |
| Resource ACL for dedicated service identity | A reviewed service legitimately accesses a backend |
| JEA virtual account | Local operations; network uses machine identity on member server where applicable |
| JEA gMSA | Approved backend identity scoped to resource, with separate caller audit |
| Kerberos constrained delegation/RBCD | For supported AD services requiring a particular backend identity; not generic WinRM second hop |
| CredSSP | Special high-trust requirement, forwards credentials to target; avoid routine use |
| Unconstrained delegation | Broad exposure; do not enable for convenience |

Microsoft documents that legacy KCD and RBCD do **not support the second hop for WinRM** itself. Delegation's applicability depends on target service/protocol and design. Do not grant broad AD delegation or cache privileged credentials to make a simple command work. See [11.04](../../authentication/docs/service-authentication-delegation.md).

Lab observation: use an approved share access check from CL01, then the identical read-only Test-Path in the FS01 session for the test account; compare whoami, target Security/SMB logs and actual ACL. A false result could also mean missing share/path or network; do not conclude delegation solely from Test-Path. No credential forwarding changes needed.

## 8. Errors and data handling

- Preserve ErrorRecord.FullyQualifiedErrorId and target name, not just rendered text.
- Distinguish local argument/parse failure, WS-Man protocol fault, remote terminating/nonterminating error and target permission.
- Remote operation can succeed before a connection drops. Confirm actual state before retrying changes.
- Use Get-PSSession to inspect state; remove your own sessions in finally. Do not close all users' sessions.
- Protect transcript, script block and module logs; secrets in script arguments may be recorded.
- See [14.08 audit chain](remote-management-audit.md) for process/logon/PowerShell evidence.

## References

- [About remote](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_remote)
- [About remote output](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_remote_output)
- [New-PSSession](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/new-pssession)
- [Second hop](https://learn.microsoft.com/en-us/powershell/scripting/security/remoting/ps-remoting-second-hop)
- [SSH remoting](https://learn.microsoft.com/en-us/powershell/scripting/security/remoting/ssh-remoting-in-powershell)

[14.05 RDP and Remote Desktop Services →](rdp-rds.md)
