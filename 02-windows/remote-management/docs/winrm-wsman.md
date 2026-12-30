# 14.03 — WinRM, WS-Management listeners, authentication and HTTPS

[14.02 WMI and CIM](wmi-cim-wql.md) · [Chapter guide](../../14-remote-management/README.md) · [14.04 PowerShell remoting →](powershell-remoting.md)

**Lab:** FS01 Windows member server and CL01 domain client; Windows PowerShell 5.1 for configuring in-box endpoints, supported PowerShell 7 side-by-side where needed. Console access required. Live validation pending.

## 1. Protocol, service and plug-in are different things

WS-Management (WS-Man) is a standards-based management protocol built around SOAP XML messages sent over HTTP(S). WinRM (Windows Remote Management) is Microsoft's implementation, including client and server components. The WinRM service receives requests via HTTP.sys and routes resource URIs to plug-ins or providers. PowerShell remoting is one consumer; CIM management is another.

```mermaid
flowchart TD
    C["Client: winrs, CIM or PSRP"] --> H["HTTP or HTTPS"]
    H --> L["HTTP.sys and WinRM listener"]
    L --> A["WinRM authentication and authorization"]
    A --> U["Resource URI and plug-in"]
    U --> W["WMI / CIM provider"]
    U --> P["PowerShell endpoint / runspace"]
    U --> E["Other supported WS-Man resource"]
    W --> R["Result or fault XML"]
    P --> R
    E --> R
```

| WS-Man concept | Meaning |
|---|---|
| Listener | Address, transport, port, URL prefix and HTTPS certificate binding |
| Resource URI | Identifier for a management resource/plugin; not a web page to browse |
| Selector | Identifies a particular resource instance |
| Get/Enumerate/Pull | Read a resource or enumerate its results |
| Create/Put/Delete/Invoke | Change or act on a supported resource (requires permissions) |
| Shell | Server-side remote execution context (if the resource supports it) |
| SOAP fault | Structured protocol error returned by the service |
| PSRP | PowerShell Remoting Protocol; higher-level shell messages transported by WS-Man or SSH |

TCP 5985 for HTTP and 5986 for HTTPS are default listener ports on modern Windows. A custom listener may use another port. HTTP.sys handles bindings; not every HTTP.sys registration is WinRM. The typical WS-Man path is /wsman.

## 2. Inventory before changing anything

On FS01 console, elevated:

```powershell
Get-Service WinRM | Select-Object Name,Status,StartType
Get-CimInstance Win32_Service -Filter "Name='WinRM'" |
    Select-Object State,StartMode,StartName,ProcessId,PathName
winrm.exe get winrm/config
winrm.exe enumerate winrm/config/listener
winrm.exe enumerate winrm/config/plugin
Get-ChildItem WSMan:\localhost\Listener
Get-ChildItem WSMan:\localhost\Client\Auth
Get-ChildItem WSMan:\localhost\Service\Auth
Get-Item WSMan:\localhost\Service\AllowUnencrypted
Get-PSSessionConfiguration | Select-Object Name,Permission
Get-NetTCPConnection -State Listen -LocalPort 5985,5986 -ErrorAction SilentlyContinue
netsh.exe http show servicestate
```

The WSMan: drive is a PowerShell provider for WinRM configuration. On Windows Server remoting may already be configured. On Windows clients it may be disabled. PowerShell 7 and Windows PowerShell have separate session configurations; see 14.04. WinRM user and group/resource permissions are not the same as the ACL on a PowerShell endpoint.

```powershell
# Applied rules on FS01, localized display groups can differ
Get-NetFirewallRule -PolicyStore ActiveStore |
    Where-Object { $_.Name -like 'WINRM*' } |
    Select-Object Name,Enabled,Profile,Action,PolicyStoreSource
Get-NetConnectionProfile
gpresult /scope computer /r
```

Review policy and any parallel allow rules. Do not widen scope based solely on successful ping.

## 3. Authentication and encryption

```mermaid
sequenceDiagram
    participant C as CL01
    participant D as Domain KDC
    participant F as FS01 WinRM
    C->>D: Obtain service ticket for applicable SPN
    D-->>C: Ticket
    C->>F: Authenticate to WS-Man endpoint
    F-->>C: Mutual authentication when Kerberos succeeds
    C->>F: Protected WS-Man requests
    F->>F: Resource / endpoint authorization
    F-->>C: Protected result
```

| Authentication | What it does | Security consideration |
|---|---|---|
| Kerberos | Domain service ticket, mutual auth | Use correct DNS/SPN and time; prefer explicit Kerberos for domain lab |
| Negotiate | Selects available mechanism, commonly Kerberos or NTLM | Verify actual auth; fallback may differ |
| NTLM | Challenge/response | No Kerberos-style server mutual auth; prefer trusted TLS and domain Kerberos where feasible |
| Basic | Username/password encoded by HTTP auth | Not encryption; do not enable/use over clear HTTP |
| Client certificate | Configured certificate mapping to supported local account | Separate from server TLS certificate; map narrowly |
| CredSSP | Delegates credentials to target | Higher credential exposure; avoid routine use |
| HTTPS | TLS transport and server identity | Not an auth method by itself; validate name/chain/revocation |

With Kerberos/NTLM negotiated message protection, WinRM can protect payloads even over HTTP when encryption is required. HTTPS adds transport encryption and server certificate identity, especially valuable in non-Kerberos arrangements. Never enable AllowUnencrypted or bypass certificate checks to make a failed connection work.

The SPN typically uses HTTP/service DNS name for WinRM Kerberos unless explicitly configured differently. Other HTTP services can affect SPN ownership; inspect AD, do not register duplicates.

```powershell
# CL01
Resolve-DnsName fs01.lab.example
w32tm.exe /query /status
klist.exe
setspn.exe -Q HTTP/fs01.lab.example
Test-NetConnection fs01.lab.example -Port 5985
Test-WSMan -ComputerName fs01.lab.example -Authentication Kerberos
```

Test-WSMan identifies the WS-Man service and, when explicit authentication is requested, tests that exchange. It does not prove authorization to a PowerShell endpoint or a provider. An unauthenticated Identify success is weaker than an authenticated request.

## 4. Enable remoting in the isolated domain lab

Keep local console. Record service status/startup, current listeners, enabled rules and remote address scopes, endpoint names/permissions, GPO and profiles. If configuration is centrally managed, ask policy owner to create a scoped policy, not conflicting local settings.

Windows PowerShell 5.1 on FS01:

```powershell
# If deliberately absent in the new lab, choose one supported setup path.
# Enable-PSRemoting does more than start the service:
Enable-PSRemoting -Force
winrm.exe enumerate winrm/config/listener
Get-PSSessionConfiguration | Select-Object Name,Permission
Get-Service WinRM
```

Enable-PSRemoting starts/configures WinRM, creates listeners if needed, configures firewall exceptions and PowerShell endpoints for the calling edition. In Windows PowerShell it may enable existing disabled session configurations; inventory and review them before using it. winrm quickconfig sets up WinRM transport but is not a substitute for ensuring specific PowerShell configurations. Applicable defaults depend on Server/client and network profile. Avoid using SkipNetworkProfileCheck as a generic fix.

For domain firewall, inspect all inbound WinRM rules and their address, port and service filters:

```powershell
$rules = Get-NetFirewallRule -PolicyStore ActiveStore |
    Where-Object { $_.Name -like 'WINRM*' -and $_.Enabled -eq 'True' -and $_.Direction -eq 'Inbound' }
$rules | Select-Object Name,DisplayName,Profile,PolicyStoreSource
$rules | Get-NetFirewallAddressFilter | Select-Object LocalAddress,RemoteAddress
$rules | Get-NetFirewallPortFilter | Select-Object Protocol,LocalPort
```

In wf.msc edit only rules relevant to lab transport: scope remote address to actual CL01 IP/reservation, Domain profile, no parallel unrestricted allow. Use managed GPO when applicable. Validate both permitted and disallowed source hosts. If a remote host is the only current access path, do not apply a rule without console fallback.

### 4.1 Grant separate management roles

Local Remote Management Users (SID S-1-5-32-580) can authorize applicable WinRM/WMI access, depending on resource ACL/endpoint. Local Administrators and built-in endpoint defaults vary. On a member server only, use the actual group resolved by SID and inspect direct membership:

```powershell
$g = Get-LocalGroup -SID 'S-1-5-32-580'
Get-LocalGroupMember -Group $g.Name
# After authorized group created in AD and change approved:
Add-LocalGroupMember -Group $g.Name -Member 'LAB\GG-Lab-WmiRead'
```

This is not full admin or automatic WMI provider permission. See namespace ACL in 14.02; for a restricted remote PowerShell service management role see JEA 14.07. Check exact endpoint security descriptor from Get-PSSessionConfiguration. Do not grant unrestricted default endpoint access if all the operator needs is a read. Undo only the membership added by the exercise.

CL01 (fresh logon for membership): Test-WSMan with explicit Kerberos, then intended CIM read. If the user cannot use Invoke-Command to an unrestricted endpoint, this may be the correct expected result.

## 5. Configure HTTPS with a CA-issued certificate

Prerequisites: actual FS01 DNS name, trusted chain to Chapter 12 CA, Server Authentication EKU, exact expected SAN, valid dates, private key on FS01 in LocalMachine\My. CA-issued certificate is preferred; don't use a certificate warning exception. Inspect existing listener first; do not create a duplicate transport/address listener.

```powershell
Get-ChildItem Cert:\LocalMachine\My |
    Select-Object Subject,DnsNameList,EnhancedKeyUsageList,Thumbprint,NotAfter,HasPrivateKey
winrm.exe enumerate winrm/config/listener
$thumb = (Read-Host 'Approved FS01 TLS certificate thumbprint') -replace '\s',''
$cert = Get-Item -LiteralPath ('Cert:\LocalMachine\My\' + $thumb) -ErrorAction Stop
if (-not $cert.HasPrivateKey -or $cert.NotAfter -le (Get-Date)) { throw 'Certificate not usable' }
# Confirm exact DNS SAN, EKU, trust and revocation using Chapter 12.
```

If a wildcard-address HTTPS listener does not exist and this is an approved new lab setting, create it with the explicit WS-Man resource cmdlet after verifying syntax (the listener is also visible through the WSMan provider):

```powershell
Get-Help New-WSManInstance -Full
New-WSManInstance -ResourceURI winrm/config/Listener -SelectorSet @{Transport='HTTPS';Address='*'} -ValueSet @{Hostname='fs01.lab.example';CertificateThumbprint=$cert.Thumbprint}
winrm.exe enumerate winrm/config/listener
netsh.exe http show sslcert
```

Alternative native tool when approved certificate is unambiguous: winrm quickconfig -transport:https. It may create a firewall rule. Use one approach; inventory and explicitly scope the effective HTTPS inbound allow to CL01. Example new dedicated rule only where no equivalent listener-specific rule exists and local unmanaged policy is used:

```powershell
$client = Read-Host 'Actual fixed CL01 management IP'
$parsed = [ipaddress]$client
if (Get-NetFirewallRule -Name 'Lab-WinRM-HTTPS' -ErrorAction SilentlyContinue) { throw 'Rule already exists' }
New-NetFirewallRule -Name 'Lab-WinRM-HTTPS' -DisplayName 'Lab WinRM HTTPS from CL01' -Direction Inbound -Action Allow -Protocol TCP -LocalPort 5986 -RemoteAddress $parsed.IPAddressToString -Profile Domain
```

If a pre-existing broader HTTPS rule is effective, the narrow new rule alone does not restrict it; review all applicable allows, including GPO. For managed networks use approved policy instead.

From CL01, validate TLS chain and identity through actual HTTPS use:

```powershell
Test-NetConnection fs01.lab.example -Port 5986
Test-WSMan -ComputerName fs01.lab.example -UseSSL -Authentication Kerberos
$ssl = New-CimSessionOption -UseSsl
$s = New-CimSession -ComputerName fs01.lab.example -Authentication Kerberos -Port 5986 -SessionOption $ssl
try { Get-CimInstance -CimSession $s -ClassName Win32_OperatingSystem }
finally { Remove-CimSession $s }
```

Do not use SkipCACheck, SkipCNCheck or SkipRevocationCheck to pass the test. TLS failure? verify listener thumbprint and cert trust before touching authentication. If policy requires HTTPS-only, migrate and test every dependent client before removing/limiting HTTP.

For lab cleanup, remove only the exact newly created HTTPS listener (identify its WSMan listener item and keys), and Lab-WinRM-HTTPS rule if created, after confirming no dependency. Restore original service/firewall states with console. Disable-PSRemoting alone does not reverse all WinRM, firewall and service changes.

## 6. Workgroup and non-Windows clients

Kerberos is not generally available between unrelated workgroup machines by default. HTTPS with trusted server cert and approved explicit credentials is preferred. TrustedHosts is a *client-side* list used by WinRM when mutual authentication cannot be established; it does not make a host trustworthy, grant server permissions, or encrypt Basic. Inspect only: Get-Item WSMan:\localhost\Client\TrustedHosts. Avoid wildcard or permanent broad entries. If operationally required, use explicitly approved single-host, documented auth and revert the client setting.

Linux/Ubuntu clients can use SSH (14.06) or a supported WS-Man implementation/library with appropriate TLS/auth. PowerShell 7 on Linux has different WS-Man support from Windows; do not assume the Windows WSMan provider is available. Automation products such as Ansible support PSRP/WinRM using their supported Python dependencies and auth transports. Use one approved host, validated cert, protected credentials and an initial fact/read command.

## 7. WinRM resource inspection and limits

```powershell
winrm.exe get winrm/config/service
winrm.exe get winrm/config/client
winrm.exe get winrm/config/winrs
Get-ChildItem WSMan:\localhost\Service
Get-ChildItem WSMan:\localhost\Shell
Get-Command Test-WSMan,New-WSManInstance,Get-WSManInstance
Get-Help Get-WSManInstance -Full
# Read OS data via native WS-Man resource where supported:
winrm.exe get wmicimv2/Win32_OperatingSystem
```

MaxEnvelopeSizekb, timeout and quota controls (shell memory/concurrency, concurrent requests, idle timeout) bound resource use. They are not tuned by guessing; identify actual limit, check effective GPO and both client/server settings, and measure. Large inventory should use targeted filters, pagination/streaming and bounded outputs, not unlimited quotas.

## 8. Troubleshoot in layers

| Check | Tool | Interpretation |
|---|---|---|
| Correct target? | Resolve-DnsName | Name/identity first |
| Port reachable? | Test-NetConnection | TCP, not auth |
| Valid listener/TLS? | winrm enumerate, Get-ChildItem WSMan:, trusted cert | Binding and cert |
| Authenticated WS-Man? | Test-WSMan -Authentication Kerberos | Does not prove provider access |
| CIM entitled? | New-CimSession, exact filtered query | Namespace/provider ACL |
| PowerShell entitled? | Named PSSession | Endpoint and command rights |
| Evidence? | WinRM/Operational and Security | Inspect actual source event |

Read [14.08](remote-management-audit.md) before issuing requests. Capture UTC time, endpoint, actual account, remote computer and local evidence. Keep error IDs and avoid leaking credentials or serialized objects.

## References

- [WinRM configuration](https://learn.microsoft.com/en-us/windows/win32/winrm/installation-and-configuration-for-windows-remote-management)
- [PowerShell remoting security](https://learn.microsoft.com/en-us/powershell/scripting/security/remoting/winrm-security)
- [WinRM HTTPS](https://learn.microsoft.com/en-us/troubleshoot/windows-client/system-management-components/configure-winrm-for-https)
- [Enable-PSRemoting](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/enable-psremoting)
- [About remote troubleshooting](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_remote_troubleshooting)

[14.04 PowerShell remoting →](powershell-remoting.md)
