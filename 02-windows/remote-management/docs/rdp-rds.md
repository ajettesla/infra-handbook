# 14.05 — Remote Desktop, sessions, NLA, TLS and RDS

[14.04 PowerShell remoting](powershell-remoting.md) · [Chapter guide](../../14-remote-management/README.md) · [14.06 OpenSSH →](windows-openssh.md)

**Lab:** FS01 supported Windows Server or Windows client edition supporting inbound Remote Desktop, CL01 client, separate console access. Remote admin desktop and multi-user session-host deployment are different. Live validation pending.

## 1. Desktop versus remote command

RDP (Remote Desktop Protocol) transports display, input and negotiated virtual channels. The application runs on the remote host using its remote interactive Windows session; the client displays the desktop or RemoteApp. It is not just SSH with graphics, and it does not necessarily open a new session each time. A disconnected session may still have running processes, loaded user profile and open files until logoff/time limits.

```mermaid
flowchart LR
    C["RDP client: mstsc or supported Linux client"] --> N["Network and TLS listener"]
    N --> R["Remote Desktop Services / RDP-Tcp"]
    R --> A["NLA / authentication and logon rights"]
    A --> S["Windows logon session, user token and terminal session"]
    S --> P["Remote apps and desktop"]
    P --> C
    C <--> V["Permitted virtual channels: clipboard, drives, printers"]
```

| Component | Role |
|---|---|
| mstsc.exe | Classic Windows RDP client |
| TermService | Remote Desktop Services service |
| RDP-Tcp | Default listener configuration |
| Local Session Manager | Creates/manages sessions with logon infrastructure |
| Winlogon / LSASS | Windows logon process and security authority |
| Session ID | Terminal Services numeric session identifier, not hex security Logon ID |
| Desktop Window Manager | Composes desktop surface in user's interactive environment |
| NLA | Network Level Authentication before full desktop session |
| CredSSP | Common RDP NLA auth mechanism integrates TLS and negotiated auth |

Default RDP connection uses TCP 3389, and UDP 3389 where configured/supported for transport optimization. RDP Gateway changes externally visible path and may use TCP 443 and UDP 3391. Ports can differ; check actual settings and use protected access.

## 2. Handshake and authentication

```mermaid
sequenceDiagram
    participant C as CL01 RDP client
    participant T as FS01 RDP listener
    participant L as FS01 Windows logon authority
    participant S as Terminal session
    C->>T: TCP connect and protocol negotiation
    T-->>C: TLS handshake and server certificate
    C->>C: Validate expected server identity
    C->>T: NLA authentication exchange
    T->>L: Validate identity and remote logon rights
    L-->>T: Accepted or denied
    T->>S: Create or reconnect approved session
    S-->>C: Desktop and negotiated channels
```

This is the conceptual modern NLA/TLS path; details depend on client, security layer and authentication method. NLA is not MFA by itself and does not grant authorization. An account with valid credentials still needs Allow log on through Remote Desktop Services and must not be denied by Deny log on through Remote Desktop Services. A deny right overrides allow. Local Remote Desktop Users membership may be insufficient if effective GPO restricts rights further.

RDP can expose privileged credentials on the destination depending on authentication mode. Remote Credential Guard is a supported Kerberos-based design for eligible domain scenarios and clients, redirecting supported Kerberos requests rather than sending reusable credentials. Restricted Admin has different restrictions and security tradeoffs. Read Chapter 11 and Microsoft's requirements; do not disable credential protection or switch modes as a generic troubleshooting step.

## 3. Inspect current RDP state

```powershell
Get-Service TermService | Select-Object Name,Status,StartType
Get-NetConnectionProfile
Get-CimInstance -Namespace root/cimv2/TerminalServices -ClassName Win32_TSGeneralSetting |
    Select-Object TerminalName,UserAuthenticationRequired,SecurityLayer,MinEncryptionLevel,
        SSLCertificateSHA1Hash,SSLCertificateSHA1HashType
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' -Name fDenyTSConnections
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' |
    Select-Object PortNumber,UserAuthentication,SecurityLayer
Get-NetTCPConnection -State Listen -LocalPort 3389 -ErrorAction SilentlyContinue
Get-NetFirewallRule -PolicyStore ActiveStore |
    Where-Object { $_.Name -like 'RemoteDesktop*' } |
    Select-Object Name,Enabled,Profile,PolicyStoreSource
gpresult /scope computer /r
```

The CIM lookup may need elevation and a supported OS/provider. Registry values show local state; effective GPO may override it. PortNumber may differ from 3389; inspect actual value. Do not change port as a substitute for authorization, segmentation and monitoring.

## 4. Enable a narrow approved RDP lab

1. Confirm console access and supported host edition (Windows Home cannot host incoming RDP in the same way as supported Pro/Enterprise/Server). Create an ordinary domain group GG-Lab-RdpUsers and authorized lab account. Use a member server, not a DC.
2. Settings → System → Remote Desktop (client) or Server Manager → Local Server → Remote Desktop. Enable, require NLA. In GPO under Computer Configuration → Administrative Templates → Windows Components → Remote Desktop Services → Remote Desktop Session Host → Connections and Security, configure allowed connection policy and require NLA / appropriate TLS where centrally managed.
3. Inspect and scope Remote Desktop firewall rules in wf.msc to CL01 management IP and Domain profile, including TCP and required UDP. No broader parallel allows; no Internet exposure.
4. Add the dedicated group to local Remote Desktop Users; check effective user-rights assignment.
5. Test from CL01 and from a restricted test user, without changing the policy to make the denial pass.

Local terminal alternative on an **unmanaged disposable member only**: record previous values and all rule filters, use supported UI/GPO for the preferred route. The local configuration keys are shown here to understand what UI changes. If GPO applies, use its approved management path.

```powershell
$tsPath = 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server'
$rdpPath = Join-Path $tsPath 'WinStations\RDP-Tcp'
$before = [pscustomobject]@{
    Deny=(Get-ItemProperty $tsPath -Name fDenyTSConnections).fDenyTSConnections
    NLA=(Get-ItemProperty $rdpPath -Name UserAuthentication).UserAuthentication
}
$before
# Approved local-only alternative after firewall scope reviewed and console available:
Set-ItemProperty $rdpPath -Name UserAuthentication -Value 1
Set-ItemProperty $tsPath -Name fDenyTSConnections -Value 0
```

Setting fDenyTSConnections to 0 permits configured RDP connections; 1 denies. Setting UserAuthentication to 1 requires NLA. These registry settings alone are not a firewall/role configuration or guarantee of accessibility. Prefer supported UI/GPO to apply and verify. Do not change a production listener remotely.

```powershell
# Local Remote Desktop Users built-in SID on member host
$g = Get-LocalGroup -SID 'S-1-5-32-555'
Get-LocalGroupMember -Group $g.Name
Add-LocalGroupMember -Group $g.Name -Member 'LAB\GG-Lab-RdpUsers'
```

Use secpol.msc → Local Policies → User Rights Assignment or effective domain GPO: verify both Allow and Deny log on through Remote Desktop Services. Do not replace existing lists. Use a fresh login for new group membership. For firewall, use actual rule names and address filters; do not enable the whole Remote Desktop group without checking scope.

## 5. TLS certificate binding

A valid server certificate allows a client to verify that it reached the intended host. The default self-signed listener cert is not automatically trusted by other machines. Use the lab CA from Chapter 12 with correct DNS identity, EKU, key and trust. For managed RDS roles certificate deployment differs from a standalone listener; use documented deployment tools.

```powershell
Get-CimInstance -Namespace root/cimv2/TerminalServices -ClassName Win32_TSGeneralSetting |
    Where-Object TerminalName -eq 'RDP-Tcp' |
    Select-Object TerminalName,SSLCertificateSHA1Hash,SSLCertificateSHA1HashType
Get-ChildItem Cert:\LocalMachine\My |
    Select-Object Subject,DnsNameList,Thumbprint,NotAfter,HasPrivateKey
```

SSLCertificateSHA1Hash is the certificate thumbprint identifier, not a statement that the certificate uses SHA-1 signatures. In a standalone listener follow Microsoft's supported binding procedure and private-key permission requirements for the service (e.g. NETWORK SERVICE where documented). Use certificate MMC → Manage Private Keys on only the intended certificate; keep least access. Do not distribute the private key. Example using supported writable WMI property, after verifying certificate and capturing old thumbprint in planned maintenance:

```powershell
$setting = Get-CimInstance -Namespace root/cimv2/TerminalServices -ClassName Win32_TSGeneralSetting -Filter "TerminalName='RDP-Tcp'"
$oldThumb = $setting.SSLCertificateSHA1Hash
$thumb = (Read-Host 'Approved FS01 listener certificate thumbprint') -replace '\s',''
$c = Get-Item -LiteralPath ('Cert:\LocalMachine\My\' + $thumb) -ErrorAction Stop
if (-not $c.HasPrivateKey -or $c.NotAfter -le (Get-Date)) { throw 'Unusable certificate' }
# Only after name/EKU/chain and service private key access have been verified:
Set-CimInstance -InputObject $setting -Property @{SSLCertificateSHA1Hash=$c.Thumbprint}
```

Use approved version-specific path if provider rejects property write or GPO manages certs; do not override it. Verify thumbprint and actual remote certificate in client. Reconnect or perform documented maintenance if needed. Capture restore method before any binding modification, including default/GPO-generated cert state.

## 6. Work with sessions from the terminal

From CL01:

```powershell
Test-NetConnection fs01.lab.example -Port 3389
mstsc.exe /v:fs01.lab.example
```

Verify target certificate; log in with approved account via prompt. On FS01 in the remote desktop run:

```powershell
hostname.exe
whoami.exe /user
whoami.exe /groups
query.exe session
quser.exe
Get-Process -Id $PID | Select-Object Id,ProcessName,SessionId
```

| Tool | Purpose |
|---|---|
| mstsc /v:host[:port] | Connect |
| mstsc /admin | Administrative mode on supported server; not privilege escalation |
| mstsc /multimon, /f | Multiple monitors / full screen |
| query session / qwinsta | Terminal sessions and IDs |
| quser | Users, states, idle time, logon time |
| tsdiscon | Disconnect own session (application may continue) |
| logoff | Sign out session; running work can be lost |
| Task Manager Users | Session and process inspection with appropriate rights |

Close/disconnect the RDP client and from FS01 console inspect quser. Reconnect; compare session ID. Sign out using Start menu or approved logoff of the **own** lab session after saving work. Do not log off other users. Background processes in a disconnected session are not a reliable always-on service. Use Task Scheduler/service for logging/automation (Chapter 05/06).

## 7. RDS architecture compared with administrative RDP

```mermaid
flowchart TD
    U["Authorized user"] --> G["RD Gateway (HTTPS and optional UDP)"]
    U --> W["RD Web Access (resource listing)"]
    W --> C["RD Connection Broker (collection and reconnect)"]
    G --> H["RD Session Host or assigned desktop"]
    C --> H
    H --> L["RD Licensing"]
    G --> N["CAP and RAP / NPS as designed"]
```

| Role | Purpose |
|---|---|
| RD Session Host | Multi-user sessions and hosted RemoteApps/desktops |
| RD Connection Broker | Distributes connections / reconnects to existing sessions |
| RD Gateway | Secure external transport with authorization policies |
| RD Web Access | Publishes approved resources |
| RD Licensing | Tracks/issues applicable RDS CALs |
| RD Virtualization Host | Managed virtual desktop scenarios with supported Hyper-V |

Normal Windows Server administrative RDP is not a general multi-user application-hosting license. An RDS deployment needs role design, certificates, licenses/CALs and application compatibility. Gateway CAP (who may connect) and RAP (which resources) are distinct; Gateway access is not host logon authorization. For external access use approved RD Gateway/VPN, MFA where supported, narrow scopes and backend firewall. Never expose RDP directly to public Internet. This course does not install RDS farm or allocate licenses; see server roles for additional implementation.

## 8. Session policies, redirection and logs

In GPO under Remote Desktop Session Host: Session Time Limits (active/idle/disconnected), Device and Resource Redirection (drives, clipboard, printer, USB where supported), Security and Connections. Choose organization policy, test required usability. Disable unneeded redirection, use approved gateway and management subnet, avoid saved admin credentials. Monitor per user and per session; restrict viewing client-provided IP as a trust assertion.

Enable [14.08 audit settings](remote-management-audit.md). Normal successful login may include Security 4624 LogonType 10, RemoteConnectionManager/Operational 1149 (authentication stage), LocalSessionManager/Operational 21 (session logon) and 22 (shell start where recorded), disconnect 24, reconnect 25, logoff 23, Security 4778/4779 with correct policy. 1149 by itself is not proof a desktop session opened. Security 4625 and 4825 can show applicable denial, but not every transport failure produces an auth event.

| Symptom | Investigate |
|---|---|
| No TCP connection | Actual port, firewall, route, listener |
| Certificate warning | Expected DNS and trusted certificate; do not click through |
| NLA failure | Domain access, time/SPN/auth, current client/security settings |
| Valid credentials, denied logon | Local group, effective Allow/Deny rights, RDS policies |
| Repeated new session | Broker/single-session policy, target instance |
| Desktop closes but process stays | Disconnected vs signed out; session limits |
| Only external client fails | Gateway CAP/RAP, route, TLS, backend host access |

Undo only lab membership/firewall/GPO changes and restore original local NLA/RDP values if the registry alternative was used and no policy or concurrent changes intervene. Use console. Keep required audit records.

## References

- [Enable Remote Desktop](https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/clients/remote-desktop-allow-access)
- [RDP listener certificate](https://learn.microsoft.com/en-us/troubleshoot/windows-server/remote/remote-desktop-listener-certificate-configurations)
- [Win32_TSGeneralSetting](https://learn.microsoft.com/en-us/windows/win32/termserv/win32-tsgeneralsetting)
- [RDS roles and ports](https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/rds-roles)
- [Remote Credential Guard](https://learn.microsoft.com/en-us/windows/security/identity-protection/remote-credential-guard)

[14.06 Windows OpenSSH →](windows-openssh.md)

For a complete role deployment (broker, collection, licensing, Gateway and actual session), continue to [15.10 RDS deployment](../../server-roles/docs/rds-deployment.md).
