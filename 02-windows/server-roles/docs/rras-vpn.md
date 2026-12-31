# RRAS: VPN tunnels, address assignment, authentication and forwarding

**Chapter 15 · Further study 15.06 — Windows Server roles**

[Main lesson](server-roles-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](nps-radius.md) · [Next →](print-services.md)

> Draft · dedicated VPN01 member on isolated external/internal networks; Windows client, NPS and CA. Console required. On-premises only.

## 1. A tunnel is not a route or an authorization decision

```mermaid
flowchart LR
    C["Client: outer interface"] -->|"IKEv2 or SSTP"| V["VPN01 tunnel endpoint"]
    V -->|"RADIUS"| N["NPS01"]
    N --> A["AD DS and PKI"]
    V --> I["Virtual VPN interface and assigned IP"]
    I --> R["Routing / firewall"]
    R --> F["Private service"]
    F -->|"Return route"| R
```

The RemoteAccess service is the RRAS server; RasMan manages remote access connections on relevant Windows systems. The outer packet transports VPN traffic over the existing network. The inner IP packet is decrypted at the endpoint and routed to permitted networks. IKEv2 uses IKE security association negotiation, ESP traffic protection, and NAT traversal when necessary. SSTP carries tunnel traffic over HTTPS. New Server 2025 VPN setups do not accept PPTP or L2TP by default; do not re-enable obsolete protocols.

| Protocol | Typical transport | Design |
|---|---|---|
| IKEv2 | UDP 500 and 4500; IP protocol 50 (ESP) where applicable | IPsec tunnel and NAT traversal |
| SSTP | TCP 443 | TLS tunnel; server certificate and HTTP endpoint |
| RADIUS | UDP 1812/1813 between VPN01 and NPS01 | Access decisions and accounting, not payload tunnel |

Split tunnel routes only selected networks over VPN; full tunnel routes default traffic through VPN (requires internet egress and organizational policy). NAT changes addresses, routing chooses next hop. Return routes must reach VPN clients even if tunnel establishment succeeds. DNS suffix and server configuration influence application discovery.

## 2. Set up a controlled lab

Use two networks without overlapping prefixes: external 192.0.2.0/24 (documentation subnet used only in isolation), internal existing lab network, a unique VPN pool such as 10.88.20.0/24. VPN01 external NIC can be 192.0.2.10; apply the real internal subnet/gateway. Avoid two default gateways. Use private lab DNS for vpn01.lab.example, trusted server-auth certificate matching that name, approved EAP-TLS client certificates and NPS policy from 15.05. Cert validation/revocation must work before authentication.

```powershell
Get-NetIPConfiguration
Get-NetRoute -AddressFamily IPv4 | Sort-Object DestinationPrefix,RouteMetric
Get-WindowsFeature RemoteAccess,DirectAccess-VPN,Routing
Install-WindowsFeature RemoteAccess,DirectAccess-VPN -IncludeManagementTools -WhatIf
# Dedicated lab server:
Install-WindowsFeature RemoteAccess,DirectAccess-VPN -IncludeManagementTools
Get-Command -Module RemoteAccess
```

Install Routing role service only if the intended routing configuration requires it. Use Routing and Remote Access console (rrasmgmt.msc) → right-click VPN01 → Configure and Enable Routing and Remote Access → Custom configuration → VPN access → start service. The RemoteAccess module includes Install-RemoteAccess -VpnType Vpn for supported scripted installs; do not run both setup workflows on a configured server. Confirm the chosen certificate and protocol settings in server properties and Ports; enable only required IKEv2 ports for this lab, not legacy protocols. Limit external firewall to authorized source ranges and required protocol traffic. On internal routers add approved route to the VPN pool via VPN01's internal IP, and scope internal service ACL/firewall access.

Server Properties → IPv4 → Static address pool → add nonconflicting usable addresses within the VPN prefix (or select a supported DHCP design). Security → authentication provider and accounting provider → RADIUS, add NPS01 with secure peer secret; NPS sees actual VPN01 source IP, not the endpoint. Restrict group membership and authentication protocol in the NPS policy. Configure DNS assignment so remote clients use approved internal resolution. Do not configure unneeded NAT or expose the server publicly.

## 3. Client setup and evidence

Windows Settings → Network & internet → VPN → Add VPN → Windows (built-in), server vpn01.lab.example, IKEv2, approved certificate-based EAP sign-in settings. Verify expected server identity and CA; use an approved EAP configuration from the administrator. An Add-VpnConnection profile alone does not guarantee EAP-TLS is configured. Inspect installed profile, then connect through Settings; never put a password in command arguments.

```powershell
Get-VpnConnection -Name 'HB-LabVPN' | Format-List Name,ServerAddress,TunnelType,AuthenticationMethod,SplitTunneling,ConnectionStatus
Get-NetIPConfiguration
Get-NetRoute -AddressFamily IPv4
Resolve-DnsName app01.lab.example
Test-NetConnection app01.lab.example -Port 443
```

Use the actual profile name and approved protected application. For approved split routing, Add-VpnConnectionRoute can attach a selected prefix to the profile; verify its resulting route after connect and delete only the test route using Remove-VpnConnectionRoute. Full tunnel need not be selected for this lab.

Server-side:
```powershell
Get-Service RemoteAccess,RasMan
Get-RemoteAccess
Get-VpnIPAddressAssignment
Get-RemoteAccessConnectionStatistics
Get-NetUDPEndpoint | Where-Object LocalPort -in 500,4500
Get-WinEvent -ListLog '*RemoteAccess*','*RasClient*' -ErrorAction SilentlyContinue |
    Select-Object LogName,IsEnabled,RecordCount
```

Run Get-RemoteAccess commands on the configured server with its role tools installed. UDP endpoint presence may depend on IPsec implementation; prove protocol exchange with scoped traffic evidence. Client RasClient may record failed dial event 20227 in Application; locate the provider and inspect actual error text. NPS Security 6272/6273 applies if NPS is used. Correlate time, username, NAS, client address and VPN session. Actual resource logs prove application access.

| Failure | Test |
|---|---|
| No outer tunnel | Resolve, firewall, IKE negotiation, certificate, NAT traversal |
| Authentication denied | NPS reason, EAP policy, certificate mapping |
| Connected but wrong address | Pool exhaustion, overlapping network, assignment |
| Can ping internal IP but not name | Client DNS configuration and route to resolver |
| Outbound only | Internal return route/firewall, not password policy |
| HTTPS site denies | Application's own identity and permissions |

Acceptance: connect one permitted identity, deny another, confirm actual assigned address and only allowed resource; disconnect, verify session stop/accounting, restore lab-only policy, routes, rules and profile. Do not disable the RRAS service on shared servers. See [networking routing/firewall](../../networking/docs/firewall-vpn-routing.md) and [15.12](role-audit-operations.md).

References: [Install RAS VPN](https://learn.microsoft.com/en-us/windows-server/remote/remote-access/get-started-install-ras-as-vpn) · [VPN protocols](https://learn.microsoft.com/en-us/windows-server/remote/remote-access/configure-vpn-protocols) · [VpnClient module](https://learn.microsoft.com/en-us/powershell/module/vpnclient/).
