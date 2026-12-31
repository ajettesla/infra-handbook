# Remote Desktop Services: broker, collections, applications and licensing

**Chapter 15 · Further study 15.10 — Windows Server roles**

[Main lesson](server-roles-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](wds-pxe-deployment.md) · [Next →](network-load-balancing.md)

> Draft · Windows Server 2022/2025 domain members, separate RDSH01, RDCB01, RDWEB01; authorized and properly licensed lab. Start with [14.05 RDP and RDS](../../remote-management/docs/rdp-rds.md). Ordinary administrative RDP is not a multi-user RDS deployment.

## 1. Architecture

```mermaid
flowchart LR
    U["Remote Desktop client"] --> W["RD Web Access: discover published resources"]
    U --> G["RD Gateway (optional, HTTPS)"]
    G --> B["RD Connection Broker"]
    U --> B
    B --> H["RD Session Host"]
    H --> P["User profile and application"]
    H --> L["RD Licensing"]
    G --> N["Gateway CAP / RAP and NPS"]
```

Logical relationships, not an exact packet sequence for every deployment. Broker selects a host and reconnects to existing sessions; Web Access publishes resources; Session Host actually runs processes in separate user sessions; Gateway is optional controlled external transport. RD Licensing issues applicable RDS CALs; Windows Server access licensing also applies. A session collection groups hosts and settings, supports full desktop or RemoteApp; RemoteApp is still remote execution, not application sandboxing. Gateway uses TCP 443 and optionally UDP 3391 as configured; backend RDP usually TCP/UDP 3389. Never expose hosts directly to the Internet. NLA authenticates before full desktop; access rights, collection group and application permissions are separate.

## 2. Build session-based deployment

Use DNS-resolving member servers, domain trust and proper rights, certificates, authorized license server and separate test user group GG-Lab-RDSUsers. Don't install session host on DC. Server Manager → Add Roles and Features → Remote Desktop Services installation → Standard deployment → Session-based desktop deployment, select RD Connection Broker, RD Web Access and RD Session Host from managed server pool. Or on authorized management host with RemoteDesktop module:

```powershell
Get-Command -Module RemoteDesktop
Get-Help New-RDSessionDeployment -Full
# Use real approved members; this changes all specified servers.
New-RDSessionDeployment -ConnectionBroker 'RDCB01.lab.example' -WebAccessServer 'RDWEB01.lab.example' -SessionHost 'RDSH01.lab.example'
$broker = 'RDCB01.lab.example'
Get-RDServer -ConnectionBroker $broker
Get-RDSessionCollection -ConnectionBroker $broker
New-RDSessionCollection -CollectionName 'HB-LabDesktop' -SessionHost 'RDSH01.lab.example' -ConnectionBroker $broker
Set-RDSessionCollectionConfiguration -CollectionName 'HB-LabDesktop' -UserGroup 'LAB\GG-Lab-RDSUsers' -ConnectionBroker $broker
Get-RDSessionCollectionConfiguration -CollectionName 'HB-LabDesktop' -UserGroup -ConnectionBroker $broker
```

If a server already belongs to a deployment, stop and inspect existing configuration. Use the real NetBIOS domain name. Deployment properties → Certificates, configure and verify the certificate for required broker SSO/publishing, Web Access and gateway roles (matching DNS names, private key permissions, trusted chain). Add RD Licensing role server through Deployment Overview; activate through RD Licensing Manager, install correct CALs, Deployment Properties → RD Licensing choose approved Per User or Per Device mode and license server. Cmdlets Add-RDServer -Role RDS-LICENSING and Set-RDLicenseConfiguration are available for supported automated deployments; inspect help. Do not use grace period as production licensing.

If using gateway, add via Deployment Overview, configure CA-trusted cert and external DNS name; authorize user groups with CAP (who may connect) and RAP (which computer may be reached). Configure NPS where applicable. No gateway required for isolated internal lab.

## 3. Sessions and applications

Collection Properties → User Groups, Session timeouts, Security, Load Balancing and User Profile Disks if supported and needed. Choose intentional disconnected-session timeout and active/idle limits; disconnected user processes may continue to run. Logoff ends session and its processes. Profile storage/ACLs and capacity affect sign-in. Use separately licensed application and supported multi-user configuration. RemoteApp Programs → Publish RemoteApp Programs selects an installed approved program; do not publish broad administrative shells. Inspect before changes.

```powershell
Get-RDSessionCollection -ConnectionBroker $broker
Get-RDSessionCollectionConfiguration -CollectionName HB-LabDesktop -ConnectionBroker $broker
Get-RDRemoteApp -CollectionName HB-LabDesktop -ConnectionBroker $broker
Get-RDUserSession -ConnectionBroker $broker |
    Select-Object UserName,HostServer,UnifiedSessionId,SessionState
quser.exe
qwinsta.exe
```

From test client open trusted RD Web Access (https://RDWEB01.lab.example/RDWeb), select the approved resource and connect, verify permitted user gets correct host/session and nonmember is denied. Test disconnect/reconnect and intentional sign-out of your own session. Do not log off other users to test. Compare session process owner and logon ID.

| Source | Evidence |
|---|---|
| Security 4624 type 10 / 4625 | RemoteInteractive successful/failed logon on target where applicable |
| TerminalServices-RemoteConnectionManager/Operational 1149 | Authentication stage, not proof of interactive desktop |
| TerminalServices-LocalSessionManager/Operational 21–25 | Session logon/shell/logoff/disconnect/reconnect as applicable |
| Broker, Gateway and licensing channels | Routing, gateway authorization, licensing diagnostics; discover installed providers |

```powershell
Get-WinEvent -ListLog '*TerminalServices*','*RemoteDesktopServices*' -ErrorAction SilentlyContinue |
  Select-Object LogName,IsEnabled,RecordCount
```

Troubleshoot in order: DNS/TLS → gateway CAP/RAP if used → broker/collection assignment → host NLA and logon rights → licensing → profile and application. Remove only dedicated lab collection and deployment roles via Server Manager after users sign out; preserve shared certificates/data. Restore the test group and approved policies. No live deployment or CAL activation is claimed.

References: [Deploy RDS infrastructure](https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/rds-deploy-infrastructure) · [New-RDSessionDeployment](https://learn.microsoft.com/en-us/powershell/module/remotedesktop/new-rdsessiondeployment) · [RemoteDesktop](https://learn.microsoft.com/en-us/powershell/module/remotedesktop/).
