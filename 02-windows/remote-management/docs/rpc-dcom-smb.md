# 14.01 — Remote management transport, RPC, DCOM, SMB and MMC

[14.00 Foundation](remote-management.md) · [Chapter guide](../../14-remote-management/README.md) · [14.02 WMI and CIM →](wmi-cim-wql.md)

**Lab:** CL01.lab.example (approved management workstation), FS01.lab.example (member server), DC01 (AD and DNS). Windows Server 2022/2025 or supported Windows 11. Use an isolated domain and console access. Live testing pending.

## 1. The client program does not define the whole connection

On Linux, ssh usually establishes an encrypted shell over one protocol. On Windows, a GUI such as Computer Management can make several different remote calls. A protocol carries specific requests; a listening Windows service receives them; a server-side security check decides whether the operation is permitted.

```mermaid
flowchart LR
    M["MMC snap-in or PowerShell cmdlet"] --> Q["Management API"]
    Q --> R["RPC or DCOM"]
    Q --> W["WS-Management"]
    Q --> S["SMB named pipe or file"]
    R --> A["Server-side service or COM object"]
    W --> B["WinRM plug-in and provider"]
    S --> C["SMB server and named resource"]
    A --> D["Target token and object access check"]
    B --> D
    C --> D
```

An open port is necessary for some transports but not permission. A domain user may authenticate at the transport and then be denied by an object security descriptor. A management interface is not automatically an arbitrary execution endpoint.

| Technology | What it is | Typical dependency |
|---|---|---|
| RPC (Remote Procedure Call) | Client invokes a defined procedure in a different process or computer | Endpoint mapping, configured protocol sequence, authentication, service-specific authorization |
| COM (Component Object Model) | Interface contract for reusable Windows software components | Can be in-process or out-of-process |
| DCOM (Distributed COM) | Access to COM objects across process/computer boundaries using RPC infrastructure | Activation, access permissions and underlying service |
| SMB (Server Message Block) | File, print and named-pipe protocol | TCP 445 in modern direct-hosted SMB, share and resource permissions |
| WS-Man | SOAP-based management protocol | WinRM service on Windows, resource URI and authentication |
| MMC/RSAT | Microsoft Management Console and role administration tools | Each snap-in or cmdlet chooses the actual API/transport |

## 2. RPC from first principles

RPC defines an interface, its UUID and procedures. Client and server stubs marshal [convert values into a transferable representation] and unmarshal arguments. A binding includes the protocol sequence, address and endpoint. Some services have fixed endpoints; others register dynamic endpoints with the endpoint mapper.

```mermaid
sequenceDiagram
    participant C as CL01 client
    participant E as FS01 endpoint mapper
    participant R as FS01 registered RPC server
    C->>E: TCP 135 and interface lookup
    E-->>C: Applicable endpoint information
    C->>R: New connection to selected endpoint
    C->>R: RPC bind and applicable authentication
    R->>R: Check identity and interface access
    C->>R: Authorized procedure call
    R-->>C: Result or error
```

For modern Windows, TCP dynamic port range defaults to 49152–65535. This is also the usual range available to dynamic RPC endpoint allocation; the actual server endpoint policy may be constrained separately. A TCP client ephemeral source port and an RPC server dynamic listening port are different roles. Some RPC services use named pipes over SMB or other supported protocol sequences; do not claim every RPC procedure starts with TCP 135.

On the destination console, inspect:

```powershell
Get-Service RpcSs,RpcEptMapper,DcomLaunch
Get-NetTCPConnection -State Listen |
    Sort-Object LocalPort |
    Select-Object LocalAddress,LocalPort,OwningProcess
netsh.exe int ipv4 show dynamicport tcp
netsh.exe int ipv6 show dynamicport tcp
tasklist.exe /svc
```

Do not stop core RPC services as a troubleshooting experiment. Processes can share svchost instances; a port mapped to a PID is not proof of the exact RPC interface. If the PID exists, inspect it on the same host and time:

```powershell
$listener = Get-NetTCPConnection -LocalPort 135 -State Listen -ErrorAction Stop
$listener | Select-Object LocalAddress,LocalPort,OwningProcess
$listener.OwningProcess | Sort-Object -Unique |
    ForEach-Object { Get-Process -Id $_ -ErrorAction SilentlyContinue }
```

From CL01:

```powershell
$server = 'fs01.lab.example'
Resolve-DnsName $server
Test-NetConnection $server -Port 135
Test-NetConnection $server -Port 445
Test-NetConnection $server -Port 5985
```

Port checks cannot validate an RPC interface. Test a real approved operation, such as a CIM DCOM read from 14.02, and inspect the connection/table/event on FS01 during that operation. TCP 135 success and a later "RPC server unavailable" may mean the selected endpoint, service or path is blocked.

## 3. DCOM activation and access

COM classes have a CLSID; applications may have an AppID controlling shared activation/security. DCOM activation creates or connects to a remote object instance; the remote procedure then runs subject to its own permissions. Component Services (dcomcnfg.exe) exposes computer-wide launch/access limits, defaults, and application-specific security. A namespace provider may impose more checks. Do not grant machine-wide Everybody or Anonymous permissions to fix one component.

```mermaid
flowchart TD
    A["Remote COM request"] --> B["RPC connection and authentication level"]
    B --> C["Machine launch/activation limits"]
    C --> D["Application activation permission"]
    D --> E["Machine and application access checks"]
    E --> F["Provider-specific authorization"]
    F --> G["Result or access denied"]
```

Microsoft DCOM hardening (KB5004442) raised the required minimum authentication level for applicable activation requests to packet integrity. Update incompatible clients and servers; do not try to disable security hardening. System/DistributedCOM 10036 on the server and 10037/10038 on clients can identify applicable authentication-level problems. Not every DCOM 10016 warning is a broken service or a security incident; investigate only when tied to the failing operation.

Use Component Services for the documented application's AppID and security settings, not registry changes based on a generic event. Record current effective permissions, required principal and precise right. Machine limits can still block an application-specific allow. For WMI, see 14.02 namespace and firewall setup.

## 4. SMB is a transport for files and named pipes

Named pipes are IPC [inter-process communication] endpoints, not files that happen to end in .pipe. A local pipe may appear under the Win32 pipe namespace (for example the path prefix shown below); a remote pipe can be accessed through the SMB IPC$ share, if permitted.

```text
\\.\pipe\example
\\FS01\pipe\example
\\FS01\IPC$
```

RPC can use a named pipe. Service management, some remote registry calls and other Windows administrative APIs may depend on RPC and SMB according to the specific API. SMB authentication is independent from permission to open a named pipe, file or service. Administrative shares such as ADMIN$ and C$ have narrower intended administrative access; do not enable them or open access merely for a simple WMI query.

```mermaid
sequenceDiagram
    participant C as CL01 SMB client
    participant S as FS01 SMB server
    C->>S: Protocol negotiation
    C->>S: Session setup and authentication
    C->>S: Tree connect to approved share
    C->>S: Open file or named pipe
    S->>S: Share and object rights checks
    S-->>C: Handle or denial
    C->>S: Permitted read or RPC operation on handle
```

On CL01, only access the explicitly created lab share from [08 Storage](../../storage/docs/storage-complete.md). On FS01 inspect server-side view:

```powershell
# Client
Get-SmbConnection | Select-Object ServerName,ShareName,UserName,Dialect,Signed,Encrypted
Get-SmbMapping
Get-ChildItem '\\FS01.lab.example\LabShare' -ErrorAction Stop
# Server console: administrative permission required
Get-SmbShare | Select-Object Name,Path,EncryptData
Get-SmbSession | Select-Object ClientComputerName,ClientUserName,Dialect,NumOpens
Get-SmbOpenFile | Select-Object ClientComputerName,ClientUserName,ShareRelativePath
Get-SmbServerConfiguration | Select-Object EnableSMB1Protocol,EnableSMB2Protocol,
    RequireSecuritySignature,EncryptData
```

Replace LabShare with the authorized lab share actually provisioned in Chapter 08. The signing setting is integrity protection; encryption protects contents as well. Current Windows defaults differ by edition/build, so inspect effective settings; require signing/encryption as policy and compatibility dictate. Do not enable SMB1. The SMB server service is LanmanServer, client service LanmanWorkstation.

## 5. Understand remote administration tools

On a supported Windows client use installed RSAT capability matching the role. Windows Server uses role management tools; do not install every feature. Some PowerShell cmdlets query locally unless a computer/session parameter is explicitly supplied.

| Tool | Purpose | What to check |
|---|---|---|
| compmgmt.msc | Computer Management | Which snap-in fails (services, event logs, shares etc.) |
| services.msc / sc.exe | Service Control Manager | Service-specific access and documented transport |
| eventvwr.msc | Windows Event Log | Remote Event Log Management rules, channel access |
| regedit.exe / reg.exe | Registry | Remote Registry service and API if applicable; protected keys |
| taskschd.msc | Task Scheduler | Scheduler RPC and task-specific permissions |
| dcomcnfg.exe | Component Services | AppID and exact access/activation rights |
| wmimgmt.msc | WMI Control | Namespace security, provider state |
| RSAT AD tools | AD role administration | LDAP/ADWS/DNS etc. per tool |
| Server Manager / Windows Admin Center | Multi-role management | Component-specific requirements; WAC gateway must be separately authorized |

```powershell
# Read-only, verify actual supported command syntax
Get-Command sc.exe,net.exe,reg.exe
sc.exe query EventLog
Get-WindowsCapability -Online -Name 'Rsat*' |
    Select-Object Name,State
# Windows Server only:
Get-WindowsFeature | Where-Object { $_.Name -like '*RSAT*' -and $_.Installed }
```

Do not assume Get-Service -ComputerName is available in PowerShell 7; use documented CIM or an authorized PSSession. In Windows PowerShell, sc may resolve to Set-Content, so explicitly use sc.exe. MMC remote connection generally uses the snap-in's documented Windows authentication and remote access settings, not a generic shell.

## 6. Firewall: permit the actual service, not a huge port range

Inspect profiles and policy on FS01:

```powershell
Get-NetConnectionProfile
Get-NetFirewallProfile |
    Select-Object Name,Enabled,DefaultInboundAction,DefaultOutboundAction
Get-NetFirewallRule -PolicyStore ActiveStore -Enabled True -Direction Inbound |
    Where-Object { $_.DisplayGroup -match 'WMI|Remote Service|Remote Event Log|File and Printer' } |
    Select-Object Name,DisplayName,DisplayGroup,Profile,Action,PolicyStoreSource
```

Display groups are localized; use installed rule names after inspection. In wf.msc inspect associated program/service, local port, remote addresses and profiles. A predefined RPC-aware firewall rule can be bound to the service rather than opening the entire dynamic range. A network appliance between subnets may require a documented solution to dynamic RPC. Do not globally shrink the system port range or expose all high ports without service-specific capacity analysis.

For a dedicated lab, scope the relevant existing rule group to the single management address via approved effective GPO or local policy (only when unmanaged). Use a console; preserve original rule state, including parallel rules. Verify both authorized and disallowed sources as in Chapter 09. Restore only the local lab edits.

## 7. Diagnose in sequence

| Symptom | Investigate |
|---|---|
| DNS lookup wrong | DNS suffix, A/AAAA, domain and SPN |
| TCP 135 denied | Path, endpoint mapper, firewall |
| 135 works but RPC operation fails | Registered dynamic endpoint, service-scoped firewall, server logs |
| 445 works but share denied | SMB session, share authorization, NTFS rights |
| RPC error 1722 / 0x800706BA | RPC availability, not automatically credential failure |
| 0x80070005 | Authorization (which component/identity/resource?) |
| DCOM hardening event | Actual client auth level, update and compatibility |
| Remote tools show different information | Different protocol/provider/runtime and permissions |

Check [14.08 evidence](remote-management-audit.md) before lab requests. Security 4624 type 3 is generic network logon; 5140/5145 are share access/access checks where enabled; 4688 and role logs provide additional action evidence. None alone proves unauthorized remote administration.

## References

- [RPC overview](https://learn.microsoft.com/en-us/windows/win32/rpc/rpc-start-page)
- [Service overview and network port requirements](https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/service-overview-and-network-port-requirements)
- [DCOM hardening KB5004442](https://support.microsoft.com/help/5004442)
- [SMB security hardening](https://learn.microsoft.com/en-us/windows-server/storage/file-server/smb-security-hardening)
- [Windows Firewall rules](https://learn.microsoft.com/en-us/windows/security/operating-system-security/network-security/windows-firewall/rules)

[14.02 WMI and CIM →](wmi-cim-wql.md)
