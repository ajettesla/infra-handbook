# WMI, WinRM, RDP and SSH

[WMI and WinRM](../../logging/docs/logging.md#610-wmi-and-winrm-logging), [RDP](../../logging/docs/logging.md#611-remote-desktop-and-gateway-sessions) and [firewall logging](../../logging/docs/logging.md#613-firewall-decisions-and-changes).

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Authorize scoped management access and separate host reachability from authentication and namespace rights.

## Prerequisites

- Two connected lab hosts, an ordinary management user and console access to the destination.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Kerberos, NTLM and LDAP](../../authentication/docs/10-windows-authentication.md).

## Steps

A working TCP connection proves a listener answered. It does not identify the management protocol, authenticate a user, grant access to a namespace or authorize a service action. Test these layers separately. Use CL01 as an authorized administration workstation and FS01 as the managed member. Start with a local console on FS01 in case a network change affects access.

### 1. WMI inside the machine

CIM [Common Information Model] defines management objects. WMI is Windows' management infrastructure. `Winmgmt` brokers requests. A namespace such as `root\cimv2` groups classes and has its own security settings. A class defines properties and methods. An instance represents one object, such as one running service. A provider retrieves live information. The repository holds definitions and some persistent objects. It is not a permanent history of every process. `WmiPrvSE.exe` can host multiple providers for other clients.

```powershell
Get-Service Winmgmt, WinRM
Get-CimInstance -Namespace root -ClassName __Namespace | Select-Object Name
Get-CimClass -Namespace root/cimv2 -ClassName Win32_Service |
    Select-Object -ExpandProperty CimClassMethods
Get-CimInstance -Query "SELECT Name,State,StartMode FROM Win32_Service WHERE Name='EventLog'"
Get-CimInstance -ClassName Win32_OperatingSystem |
    Select-Object Caption, Version, LastBootUpTime
```

WQL [the WMI query language] resembles SQL for selecting properties and filtering instances. Filtering at the provider can avoid transferring thousands of objects. The legacy WMIC executable is being removed from newer clients. Its absence does not mean WMI is unavailable.

### 2. Two transports for a remote query

| Transport | Network and authentication | Additional control |
|---|---|---|
| WS-Management through WinRM | Typically TCP 5985 HTTP or 5986 HTTPS. Prefer Kerberos using a domain DNS name. | Listener, firewall, WinRM access and WMI provider rights. PowerShell session configurations have their own ACLs. |
| DCOM [distributed Windows component calls] | RPC endpoint mapper TCP 135, then negotiated RPC ports | DCOM remote access/activation, WMI firewall group, namespace permissions and provider-specific checks. Asynchronous callbacks may have extra requirements. |

#### Scoped lab setup

1. On FS01 verify DomainAuthenticated profile, DNS and clock. Inventory `winrm.exe enumerate winrm/config/listener`, `Get-Service WinRM` and `Get-PSSessionConfiguration` in an elevated PowerShell session. A Windows Server installation may already have remoting configured. Record listeners and existing firewall scopes.
2. If absent and approved in this isolated domain lab, use `Enable-PSRemoting -Force` in Windows PowerShell on FS01. This starts and configures WinRM, session endpoints and firewall rules, with a wider effect than one query. In `wf.msc` review all matching inbound WinRM allow rules. Limit Domain profile access to the management IP or subnet. Ensure there is no parallel broader rule. Use a fixed reservation for a single allowed client.
3. In **Computer Management → Services and Applications → WMI Control → Properties → Security** or `wmimgmt.msc`, select Root → CIMV2 → Security. Add a lab read group with **Enable Account** and **Remote Enable** on this namespace only. Avoid granting Execute Methods, Provider Write, Full Write or Edit Security without a documented need. Check inherited rights and group membership.
4. For WinRM authorize the intended group for management, for example through the member's Remote Management Users group where supported. Review WinRM resource permissions and any PowerShell endpoint separately. Some providers impose further rights. Test with a nonadministrator. Do not turn a read-group failure into a local Administrators grant.
5. If a documented legacy tool requires DCOM, use its WMI-specific inbound rules scoped to the management source and review DCOM access settings separately. Never expose the full RPC range to untrusted networks. Avoid blanket TrustedHosts entries and remote UAC bypass settings.

```powershell
# On CL01, in the intended test user's session
$server='FS01.lab.example'
Test-NetConnection $server -Port 5985
Test-WSMan -ComputerName $server -Authentication Kerberos
$c=New-CimSession -ComputerName $server -Authentication Kerberos
try {
    Get-CimInstance -CimSession $c -ClassName Win32_OperatingSystem |
        Select-Object PSComputerName, Caption, LastBootUpTime
} finally {
    Remove-CimSession -CimSession $c
}
```

A local query can work while a remote one fails. Compare one approved user and one out-of-scope lab user. A timeout suggests transport, routing or firewall. A WSMan success followed by access denied directs attention to authorization. For an approved DCOM comparison only, create `$opt = New-CimSessionOption -Protocol Dcom` and pass `-SessionOption $opt` to a new CIM session. Keep other variables constant. Clean up the session.

Kerberos can provide WinRM message protection over HTTP. HTTPS adds TLS and requires a matching server certificate, trusted chain, correct listener and port. Prefer explicit Kerberos in this domain test. Do not use Basic over plain HTTP. For delegated PowerShell administration consider JEA [Just Enough Administration], with a restricted session endpoint, role capabilities, allowed commands and transcripts. A read-only CIM user does not need unrestricted access to a shell. For Ansible, inventory the DNS name, connection transport and authorized identity. Keep secrets in a protected store. Validate one read-only fact query before introducing a change.

### 3. WMI evidence

Enable `Microsoft-Windows-WMI-Activity/Operational` on FS01. Inspect 5857 for provider starts and 5858 for operation errors, including result code, operation, client machine and client PID when present. Compare 5859–5861 messages with registration activity on the actual build. Operational logging is **not a transcript of every successful query**. A normal successful read may have no matching record.

Microsoft’s WMI namespace guide documents the classic Local Policies → Audit Policy → Audit object access control. On a separate standalone test system governed by classic policy, select the required Success or Failure outcomes there. Where advanced subcategory policy governs the host, keep that policy in force and verify actual namespace events on the installed build. The classic setting can be overridden. Do not assume that enabling a task-related subcategory covers WMI. In WMI Control → Security → namespace → Security → Advanced → Auditing, set an entry for only the test identity and relevant access. WMI namespace auditing uses the Windows object access audit mechanism. Verify the effective audit setting and Security 4662 with object server WMI before claiming coverage. Provider-internal actions may require a different log. For short diagnostics enable WMI-Activity/Trace via Show Analytic and Debug Logs, reproduce once and restore state. Match client PID on the indicated client within its lifetime. A high-CPU provider host may be serving repeated requests from a monitoring tool.

A temporary event subscription lasts with its client. A permanent subscription has a filter defining a condition, a consumer defining a response and a binding linking them. Compare this read-only inventory with Sysmon 19, 20 and 21 for newly registered components. Existing subscriptions need not generate creation events after logging starts.

```powershell
foreach ($class in '__EventFilter','__EventConsumer','__FilterToConsumerBinding') {
    Get-CimInstance -Namespace root/subscription -ClassName $class |
        Select-Object -Property CimClass, CimSystemProperties, Name, Filter, Consumer
}
```

### 4. Remote desktop and network evidence

Enable Remote Desktop only on a supported lab host via Settings → System → Remote Desktop or Server Manager → Local Server. Require Network Level Authentication [identity check before the full desktop session]. Grant a named group through Remote Desktop Users. Verify Allow log on through Remote Desktop Services and the corresponding deny setting. Restrict firewall source. For external access design a protected VPN or RD Gateway, never direct Internet exposure.

Connect using `mstsc.exe` to FS01.lab.example. Note the user, client and time. Disconnect the window, reconnect, then sign out. Compare RemoteConnectionManager/Operational 1149 where recorded, Security 4624 type 10, LocalSessionManager/Operational 21, 24 and 25, and Security 4778/4779 with Other Logon/Logoff Events enabled. Authentication at one stage does not prove a desktop began. Disconnecting can leave the user's processes running. Map terminal session ID separately from hexadecimal logon ID.

In `wf.msc` → Windows Defender Firewall Properties → selected profile → Logging → Customize, configure a writable log path and bounded size. Enable dropped packets and temporarily allowed connections. Inspect the header and action in `%SystemRoot%\System32\LogFiles\Firewall\pfirewall.log` or the configured path. Compare Filtering Platform Connection 5156 success and 5157 failure, Packet Drop 5152 failure. The text log and Windows Security events have separate switches. Use `Get-NetTCPConnection -State Listen` and look up OwningProcess on the **same machine**. Network rules do not replace identity and endpoint permissions.
### 5. An SSH option for the Ubuntu administrator

Windows OpenSSH offers a different remote administration path from WinRM. On the chosen member check `Get-WindowsCapability -Online -Name 'OpenSSH.Server*'`. Install the supported capability only if needed and available through the configured features source. The client component alone cannot accept incoming sessions.

From the VM console plan a domain-profile firewall rule limited to the Ubuntu management address. Inspect any automatic `OpenSSH-Server-In-TCP` rule before starting the server. On the lab member use `Start-Service sshd` after configuring scope and account restrictions. Set startup to Automatic only if the lab requires it after reboot. Validate the configuration with `sshd.exe -t` before restarting the service after edits to `%ProgramData%\ssh\sshd_config`. Use an approved nonadministrator account with a correctly permissioned public key file. Verify the server host key fingerprint through the console before trusting the first SSH connection. Keep the private key on the administration machine.

From Ubuntu, connect to the exact host using the authorized account, run `whoami.exe` and `hostname.exe`, then disconnect. Check OpenSSH/Operational, the service process and Windows sign-in records on the target. Windows SSH can launch a different default shell than an interactive Windows Terminal session. Verify the actual shell before sending PowerShell syntax through an automation tool. Keep a working console until key access and logging have both passed.

## Verify

Compare one approved CIM read with an unauthorized account and inspect the associated channel records.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Test-WSMan passes but CIM fails | Namespace permissions missing | Verify Enable Account and Remote Enable in the target namespace. |
| RDP window closed but tasks run | Session was disconnected | Check the session manager and compare disconnect with sign-out. |

## References

- Continue with [Certificates and AD CS](../../certificates/docs/12-certificate-services.md).
- [Access to WMI Namespaces - Win32 apps](https://learn.microsoft.com/en-us/windows/win32/wmisdk/access-to-wmi-namespaces?source=recommendations) · Microsoft
- [WMI-Activity Event 5858 ResultCode 0x80041032 - Windows Client](https://learn.microsoft.com/en-us/troubleshoot/windows-client/system-management-components/wmi-activity-event-5858-logged-with-resultcode-0x80041032) · Microsoft
- [Security considerations for PowerShell Remoting using WinRM - PowerShell](https://learn.microsoft.com/en-us/powershell/scripting/security/remoting/winrm-security?view=powershell-7.6) · Microsoft
- [Enable Remote Desktop on your PC](https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/clients/remote-desktop-allow-access) · Microsoft
- [Configure Windows Firewall logging](https://learn.microsoft.com/en-us/windows/security/operating-system-security/network-security/windows-firewall/configure-logging) · Microsoft
- [SMB features in Windows and Windows Server](https://learn.microsoft.com/en-us/windows-server/storage/file-server/smb-feature-descriptions) · Microsoft
- [Setting up a Remote WMI Connection - Win32 apps](https://learn.microsoft.com/en-us/windows/win32/wmisdk/connecting-to-wmi-remotely-starting-with-vista) · Microsoft
- [Troubleshoot WMI high CPU usage issues - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/system-management-components/troubleshoot-wmi-high-cpu-issues) · Microsoft
- [4778(S) A session was reconnected to a Window Station. - Windows 10](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/event-4778) · Microsoft archive
- [Overview of Server Message Block signing in Windows](https://learn.microsoft.com/en-us/windows-server/storage/file-server/smb-signing-overview) · Microsoft
- [Get started with OpenSSH Server for Windows](https://learn.microsoft.com/en-us/windows-server/administration/openssh/openssh_install_firstuse) · Microsoft
