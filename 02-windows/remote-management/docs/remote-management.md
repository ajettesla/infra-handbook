# Remote management — from client request to target execution

**Chapter 14 — Remote management**

[← 13 Active Directory Federation Services](../../ad-fs/docs/ad-fs-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [15 Windows Server roles →](../../server-roles/docs/server-roles-complete.md)

> **Status:** Draft implementation course · Windows Server 2022/2025 and supported Windows 11 · live Windows validation pending · on-premises isolated domain lab with console access.

## Goal

Understand how Windows provides remote management, choose the right interface, configure only the required access, perform a native terminal task and follow the evidence across machine boundaries. Priya, an approved helpdesk operator, needs to check Windows Time on FS01, not sign in as a domain administrator.

## Prerequisites

Read [03 PowerShell](../../powershell/docs/powershell-complete.md), [04 Accounts](../../accounts/docs/accounts-complete.md), [05 Services](../../services/docs/services-complete.md), [09 Networking](../../networking/docs/networking.md), [10 AD/GPO](../../active-directory/docs/active-directory-complete.md), [11 Authentication](../../authentication/docs/authentication-complete.md) and [12 AD CS](../../certificates/docs/certificates-complete.md). For each real test enable relevant auditing first using 14.08 and Chapter 17. Do not expose lab ports to the Internet.

## Read in order

| Lesson | Learning outcome |
|---|---|
| [14.01 RPC, DCOM, SMB and MMC](rpc-dcom-smb.md) | Understand actual endpoint negotiation, named pipes, COM access and service-scoped firewall rules. |
| [14.02 WMI, CIM and WQL](wmi-cim-wql.md) | Providers, namespaces, classes, instances, queries, associations, local/remote transport and event subscriptions. |
| [14.03 WinRM and WS-Management](winrm-wsman.md) | Listeners, HTTP.sys, message protection, certificate binding, client/server settings and access. |
| [14.04 PowerShell remoting](powershell-remoting.md) | PSRP, runspaces, deserialization, local/remote variables, jobs, file transfer and second hop. |
| [14.05 RDP and RDS](rdp-rds.md) | NLA, TLS, logon rights, terminal sessions, client/server/Gateway path and session policies. |
| [14.06 Windows OpenSSH](windows-openssh.md) | Install, configure sshd, public/host keys, ACLs, SFTP, normal shell and PSRP subsystem. |
| [14.07 Delegated automation](delegated-automation.md) | Apply the existing JEA implementation, least privilege, PowerShell and Ansible orchestration, scheduled inventory. |
| [14.08 Remote management auditing](remote-management-audit.md) | Policy subcategories, event IDs, channel setup, field correlation, WEF/agent and SIEM delivery. |

The numbered guide is [14-remote-management](../../14-remote-management/README.md). The detailed lessons replace the previous repeated quick walkthrough. Follow 14.08 for audit setup before making remote requests in 14.02–14.07; configure 14.03 before using WS-Man CIM sessions.

## 1. Start with the task, not the protocol

<a id="steps"></a>
<a id="remote-management-architecture-and-command-operators-guide"></a>

A Linux administrator often starts by connecting through ssh. Windows provides several native management paths. They can overlap in what they do, but each has its own interface, listener, execution context and permissions.

```mermaid
flowchart TD
    A["CL01 approved operator"] --> B["Need one OS/service fact"]
    A --> C["Need remote script execution"]
    A --> D["Need graphical desktop"]
    A --> E["Need cross-platform shell or file transfer"]
    B --> W["WMI/CIM provider"]
    C --> P["PowerShell remoting or named JEA role"]
    D --> R["RDP"]
    E --> S["OpenSSH"]
    W --> T["Target resource authorization"]
    P --> T
    R --> T
    S --> T
    T --> L["Evidence and result"]
```

| Interface | Typical transport | Host component | Main result |
|---|---|---|---|
| WMI locally | COM/local infrastructure | Winmgmt and provider host | Management objects |
| CIM remotely | WS-Man normally, DCOM option | WinRM and/or WMI provider | CIM objects |
| WinRM | HTTP 5985 / HTTPS 5986 by default | WinRM, HTTP.sys | WS-Man operations |
| PowerShell remoting | WS-Man or configured SSH subsystem | Named endpoint/runspace | Command/pipeline data |
| Remote Desktop | TCP/optional UDP 3389, or Gateway | TermService | Interactive Windows desktop |
| OpenSSH | TCP 22 default | sshd | Shell/subsystem/transfer |
| Remote MMC/RSAT | Role-specific RPC/SMB/LDAP/WS-Man | Specific service | Role management |
| RPC/DCOM | TCP 135 + negotiated endpoint where applicable | RPC infrastructure/target component | Procedures and distributed objects |
| SMB | TCP 445 | LanmanServer | Files, shares and named pipes |

A listener is not a shell. WMI querying is not automatically arbitrary command execution. WinRM is not PowerShell itself. RDP is not the only method of remote management. TCP success is not successful logon or permission.

## 2. Trace Priya's read request

<a id="1-wmi-inside-the-machine"></a>
<a id="2-two-transports-for-a-remote-query"></a>

Suppose Priya only needs read-only OS and service information. On FS01 the OS provides services and providers. Winmgmt handles CIM/WMI namespace access; WinRM can transport CIM requests. Choose a scoped read group (14.02), not default unrestricted admin shell.

```mermaid
sequenceDiagram
    participant C as CL01 CIM client
    participant N as DNS and network
    participant W as FS01 WinRM
    participant I as FS01 WMI namespace and provider
    participant O as FS01 operating system
    C->>N: Resolve FS01 name and connect
    N-->>C: Address and reachable endpoint
    C->>W: WS-Man request with Kerberos authentication
    W->>I: Authorized CIM operation
    I->>I: Namespace and provider/object rights checks
    I->>O: Retrieve actual service information
    O-->>I: Instance with name and state
    I-->>C: Read result or denial
```

First on FS01 console:

```powershell
Get-Service Winmgmt,WinRM,TermService -ErrorAction SilentlyContinue
Get-CimInstance -ClassName Win32_Service -Filter "Name='W32Time'" |
    Select-Object Name,State,StartMode,ProcessId
Get-NetConnectionProfile
Get-NetTCPConnection -State Listen |
    Select-Object LocalAddress,LocalPort,OwningProcess
```

This is a baseline local query. The target process may not be the WMI client; inspect owner and PID on the same host. Next read 14.02 and 14.03 for configuration. Do not assume service state implies listener, or that local query proves remote access.

## 3. Lab topology and access plan

<a id="scoped-lab-setup"></a>

| Machine | Role |
|---|---|
| CL01.lab.example | Authorized administration workstation, fixed management IP or DHCP reservation |
| FS01.lab.example | Domain member server, local console fallback |
| JEA01.lab.example | Optional separate member for existing Chapter 03 restricted endpoint |
| DC01/DC02 | Domain authentication, DNS and effective GPO |
| CA01 | Approved lab certificate issuance and validation |
| Ubuntu workstation | Optional managed SSH/Ansible client with explicit authorization |

Reuse actual lab addresses, not guessed IPs. Plan a narrow group for each purpose (WMI read, JEA operator, RDP users, SSH users). Keep one account for authorized requests and another valid account lacking specific permission. Do not use privileged domain identities for routine management.

Prior to change, save local service/configuration, listener, firewall rule filters, GPO, ACLs, audit flags, relevant channel enablement and cert states. On managed hosts use approved GPO; console fallback before changes. Allow the actual needed source/port/service only. See [networking](../../networking/docs/networking.md) and [firewall/VPN/routing](../../networking/docs/firewall-vpn-routing.md).

## 4. A complete first test

After [14.03](winrm-wsman.md) listener, [14.02](wmi-cim-wql.md) namespace and [14.08](remote-management-audit.md) audit settings are configured, from CL01 as authorized test user:

```powershell
$target = 'fs01.lab.example'
Resolve-DnsName $target
Test-NetConnection $target -Port 5985
Test-WSMan -ComputerName $target -Authentication Kerberos
$s = New-CimSession -ComputerName $target -Authentication Kerberos -ErrorAction Stop
try {
    Get-CimInstance -CimSession $s -ClassName Win32_Service -Filter "Name='W32Time'" |
        Select-Object PSComputerName,Name,State,StartMode
} finally {
    Remove-CimSession $s
}
```

For HTTPS use correct port/useSSL settings from 14.03. If only approved DCOM access is available, use explicit DCOM session option in 14.02. Do not run both against an unconfigured destination.

**Proves:** when actual return matches FS01 baseline, authorized CIM query succeeded across chosen transport.
**Does not prove:** ability to run full PowerShell commands, use RDP, change service state, or delivery of all log records.
**Negative test:** use an approved user lacking namespace/group rights; transport may respond but actual access should fail.
**Undo:** close session, restore only scoped lab settings once exercises finish.

## 5. Pick the interface for the next task

<a id="4-remote-desktop-and-network-evidence"></a>
<a id="5-an-ssh-option-for-the-ubuntu-administrator"></a>

For fixed clock-status command via named JEA role, complete [03.02 JEA](../../powershell/docs/jea.md) and [14.07](delegated-automation.md). If Priya actually needs a desktop, configure [14.05 RDP](rdp-rds.md) and observe creation/reconnect/disconnect/logoff separately. If Ubuntu admin needs a shell or approved SFTP transfer, [14.06 OpenSSH](windows-openssh.md) covers host key verification, account/ACL and server policy.

| Requirement | Appropriate starting point |
|---|---|
| List processes/services remotely | CIM read, provider and namespace permission |
| Run one restricted operation | Named JEA endpoint |
| Run approved script / fan-out | [PowerShell remoting](powershell-remoting.md) under authorized role |
| Remote interactive desktop | RDP with NLA and narrow logon rights |
| Linux admin shell access | OpenSSH with trusted host/user keys |
| Manage specific roles via GUI | MMC/RSAT actual role transport |
| Recurring work independent of desktop | Task Scheduler or service under designated identity |

## 6. Evidence and investigation

<a id="3-wmi-evidence"></a>
<a id="defensive-investigation-wmi-subscriptions-and-remote-access"></a>

A completed query does not prove log delivery. Read [14.08](remote-management-audit.md) for actual policy category/ID mapping, and [17 logging](../../logging/docs/logging.md#610-wmi-and-winrm-logging) for Windows Event Log mechanics. Collect relevant records from client, target and domain authority separately. 4624 type 3 can represent several network protocols. RDP type 10 does not describe every operation. WMI 5858 is an operation error, not a universal successful command record. Distinguish permanent subscription registration (Sysmon 19/20/21) from later actions and compare legitimate baselines.

```mermaid
flowchart LR
    A["Approved client request"] --> F["Target listener and auth"]
    F --> P["Provider or endpoint"]
    P --> R["Resource result"]
    F --> S["Security log"]
    P --> L["Protocol-specific records"]
    R --> O["Operation evidence"]
    S --> C["Collector"]
    L --> C
    O --> C
    C --> D["SIEM parsing and detection"]
```

Use [Get-RemoteManagementSnapshot.ps1](../scripts/Get-RemoteManagementSnapshot.ps1) locally to inspect bounded status and event headers without raw messages. It does not replace real protocol/role tests or SIEM collection. Follow [18 collection](../../collection/docs/collection-complete.md).

## 7. Verify

<a id="verify"></a>

- [ ] Confirm actual management source, destination, listener and protocol.
- [ ] Explain why DCOM and WS-Man CIM are different paths.
- [ ] Run one allowed remote query and confirm the target/identity.
- [ ] Demonstrate one negative access check without changing policy to make it pass.
- [ ] Inspect one remote command via authorized PSSession or JEA.
- [ ] If roles are enabled, compare RDP session lifecycle and SSH server key/user key.
- [ ] Identify original event sources and prove configured remote collection independently.
- [ ] Document exact before/after config and rollback, leaving approved audit scope intact.

## 8. Troubleshooting

<a id="troubleshooting"></a>

| Symptom | First check |
|---|---|
| Cannot locate server | DNS / expected identity |
| TCP fails | Route, listener, profiles and firewall |
| 135 reachable but RPC error | Selected endpoint/service and firewall |
| Test-WSMan works, CIM denied | WinRM resource ACL, namespace/provider |
| CIM works, PSSession denied | Separate endpoint permissions/role |
| Remote command can't access third host | Effective identity, second hop and resource ACL |
| RDP NLA passes but no desktop | User rights/session/gateway policy |
| SSH host key mismatch | Trusted fingerprint and server identity; stop |
| Source event absent | Correct host, channel, audit flags, SACL and event semantics |
| Collector event absent | Agent/WEF permissions, subscription, bookmark, pipeline and timestamp |

Read-only first. Do not disable authentication, add wildcard TrustedHosts, expose management ports broadly or modify unrelated access. Refer to the detailed lesson for actual troubleshooting and recovery.

## References

- [WMI namespace access](https://learn.microsoft.com/en-us/windows/win32/wmisdk/access-to-wmi-namespaces)
- [WinRM security](https://learn.microsoft.com/en-us/powershell/scripting/security/remoting/winrm-security)
- [PowerShell remote sessions](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_remote)
- [Remote Desktop access](https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/clients/remote-desktop-allow-access)
- [OpenSSH installation](https://learn.microsoft.com/en-us/windows-server/administration/openssh/openssh_install_firstuse)
- [Advanced audit policy](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/advanced-audit-policy-configuration)

**Validation boundary:** the written procedures and document navigation can be statically checked. No Windows host, RDP session, SSH server, JEA endpoint, Ansible connection or SIEM delivery has been live tested.

[14.01 RPC, DCOM and SMB →](rpc-dcom-smb.md)
