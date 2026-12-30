# 14 Remote management

[← 13 Active Directory Federation Services](../13-ad-fs/README.md) · [All chapters](../README.md) · [15 Windows Server roles →](../15-server-roles/README.md)

**Start here:** [Remote management foundation](../remote-management/docs/remote-management.md)

## Read in order

| Lesson | Learning goal |
|---|---|
| [14.00 Remote management foundation](../remote-management/docs/remote-management.md) | Choose the right interface; trace one request across network, identity, provider and resource. |
| [14.01 RPC, DCOM, SMB and MMC](../remote-management/docs/rpc-dcom-smb.md) | Endpoint mapper, dynamic ports, COM access, named pipes, native administrative interfaces and firewall scope. |
| [14.02 WMI, CIM and WQL](../remote-management/docs/wmi-cim-wql.md) | Providers, namespaces, class/method discovery, WQL filters, CIM sessions, permissions and event subscriptions. |
| [14.03 WinRM and WS-Management](../remote-management/docs/winrm-wsman.md) | Listener, HTTP.sys, auth, HTTPS, WSMan provider and role/transport permission. |
| [14.04 PowerShell remoting](../remote-management/docs/powershell-remoting.md) | PSRP, runspaces, serialized objects, jobs, file transfers, session options and second hop. |
| [14.05 RDP and RDS](../remote-management/docs/rdp-rds.md) | NLA, logon rights, certificate binding, session states, gateway and server roles. |
| [14.06 Windows OpenSSH](../remote-management/docs/windows-openssh.md) | Capabilities, sshd config, host/user keys, ACLs, SFTP and PSRP subsystem. |
| [14.07 Delegated automation](../remote-management/docs/delegated-automation.md) | JEA role exercise, PowerShell orchestration, Ansible, scheduled inventory and protected evidence. |
| [14.08 Remote management auditing](../remote-management/docs/remote-management-audit.md) | Audit policy, event ID and channel map, logging, field correlation, firewall retention and SIEM. |

## Prerequisites and related chapters

- [03 PowerShell](../03-powershell/README.md), [04 Accounts](../04-accounts/README.md), [05 Services](../05-services/README.md), [06 Scheduled tasks](../06-scheduled-tasks/README.md).
- [09 Networking](../09-networking/README.md), [10 AD DS/GPO](../10-active-directory/README.md), [11 Authentication](../11-authentication/README.md), [12 AD CS](../12-certificates/README.md).
- Read [14.08 audit controls](../remote-management/docs/remote-management-audit.md) before sign-in/operation tests, then [17 Logging](../17-logging/README.md) and [18 Collection](../18-collection/README.md).
- Continue [15 Server roles](../15-server-roles/README.md) for service implementations.

## Read-only script

[Get-RemoteManagementSnapshot.ps1](../remote-management/scripts/Get-RemoteManagementSnapshot.ps1) — bounded local service, common listener, candidate firewall rule and event-header metadata with explicit status. No remote calls, raw messages, key exports or configuration changes; live Windows validation pending.

## Source folder

[remote-management/](../remote-management/) — original source path remains in place for existing links and automation.
