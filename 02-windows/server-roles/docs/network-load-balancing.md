# Windows Network Load Balancing: virtual IP, convergence and port rules

**Chapter 15 · Further study 15.11 — Windows Server roles**

[Main lesson](server-roles-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](rds-deployment.md) · [Next →](role-audit-operations.md)

> Draft · two isolated IIS members with separate management access and supported physical/virtual switches. Lab only; no live Windows verification.

## 1. What NLB actually does

```mermaid
flowchart LR
    C["Clients"] --> V["Shared virtual IP: TCP 8081"]
    V --> N1["NLB node WEB01"]
    V --> N2["NLB node WEB02"]
    N1 --> A1["Local IIS worker / local content"]
    N2 --> A2["Local IIS worker / local content"]
    N1 <-.->|"Cluster heartbeat and convergence"| N2
```

Windows NLB is a distributed network driver/filter; nodes share a virtual IP (VIP), see cluster traffic and independently decide which host handles a connection using port rules. Unlike a proxy load balancer, it does not terminate TLS, proxy HTTP, make URL decisions, or supply application HTTP health checks. Unlike Failover Clustering, it does not transfer resource ownership or provide storage coordination. Clients see one service IP. Each node still needs a working app and its own management identity. An app failure can remain undetected if NLB host membership is healthy.

| Setting | Meaning |
|---|---|
| Dedicated IP | unique node address |
| Cluster IP | shared VIP, must not overlap other allocations |
| Unicast | cluster MAC shared on interfaces; can complicate direct node communication and switch behavior |
| Multicast / IGMP multicast | cluster multicast MAC; switches/router ARP and IGMP configuration require compatible design |
| Port rule | address/port range, protocol and filtering mode |
| Multiple hosts | weighted distribution and affinity (None, Single, Network) |
| Single host | selected host by priority for the rule |
| Disabled | drops applicable cluster traffic |

Affinity associates requests from a client or network with a host according to policy; not guaranteed application session persistence. NAT can collapse many users behind one source IP. No connection state synchronization like a separate Linux conntrackd cluster and no automatic application state replication. Use stateless applications or a supported shared state design.

## 2. Configure two test nodes

Example isolated subnet 192.0.2.0/24: WEB01 dedicated 192.0.2.21, WEB02 192.0.2.22, VIP 192.0.2.25. Reserve all addresses and configure static dedicated IPs, unique management interfaces and approved switch behavior. Check hypervisor/network support for shared MAC (on Hyper-V MAC spoofing may be needed on the NLB adapter; apply only after approved network design). Avoid conflicting DHCP, duplicate VIPs and blindly changing MAC settings on the management NIC.

On both nodes:
```powershell
Get-NetIPConfiguration
Get-NetAdapter
Get-WindowsFeature NLB
Install-WindowsFeature NLB -IncludeManagementTools -WhatIf
# Approved NLB nodes only:
Install-WindowsFeature NLB -IncludeManagementTools
Get-Command -Module NetworkLoadBalancingClusters
```

Configure isolated IIS test sites on each node with identical harmless endpoint path and different node marker, using [15.02 IIS](iis-implementation.md) but binding chosen test IP/port or explicit host and all necessary addresses (not loopback-only). Restrict firewall TCP 8081 to test client subnet. Verify both individual node addresses first. Production HTTPS requires identical intended server name and valid cert on each node.

Network Load Balancing Manager (nlbmgr.exe) → Cluster → New → connect WEB01, select dedicated NLB adapter, set unique host priority, set primary cluster IP and mask, full Internet name hb-web.lab.example, select approved operation mode. Replace default broad port rule with the needed TCP 8081 rule, Multiple host, suitable affinity (None for this stateless experiment), equal weights. Add Host to Cluster → WEB02 dedicated adapter, same rule. Verify convergence, configure private DNS record to VIP. Use console access and check management remains reachable.

```powershell
Get-Help New-NlbCluster -Full
Get-Help Add-NlbClusterNode -Full
Get-NlbCluster
Get-NlbClusterNode
Get-NlbClusterPortRule
Get-NetIPAddress -AddressFamily IPv4
```

New-NlbCluster and Add-NlbClusterNode automate the GUI, but verify actual adapter alias, dedicated/cluster addresses and OperationMode from help before using. No duplicate manual VIP assignment.

## 3. Test actual distribution and drain

From test client use DNS or explicit VIP, check expected HTTP marker. Disable HTTP keep-alive for test only and use distinct clients when necessary; NLB maps flows, not individual HTTP requests on one persistent TCP connection. With source affinity one client can repeatedly reach the same host.

```powershell
Resolve-DnsName hb-web.lab.example
Test-NetConnection hb-web.lab.example -Port 8081
1..10 | ForEach-Object {
  (Invoke-WebRequest 'http://hb-web.lab.example:8081/index.html' -DisableKeepAlive -UseBasicParsing).Content
}
```

Record which marker and request time appear from separate authorized clients; no guaranteed round-robin order. On WEB01 use NLB Manager → host control → Drainstop for planned maintenance, or inspect Stop-NlbClusterNode -Drain help, only on selected healthy lab topology. Wait for convergence and existing connections to drain; new connections should reach WEB02. Verify the app result from client. Resume node using manager Start, inspect convergence and repeat. Planned maintenance test is not proof of seamless failure for an active connection. If an app stops but host stays converged, NLB may keep sending it requests—external health monitoring and an appropriate application-aware load balancer may be needed.

```powershell
Get-NlbClusterNode
Get-WinEvent -ListProvider '*NLB*' -ErrorAction SilentlyContinue
Get-WinEvent -ListLog '*NLB*' -ErrorAction SilentlyContinue
```

Check System events from installed provider, NLB Manager status, switch/ARP behavior, per-node IIS logs and external HTTP client result. Discover exact event IDs in build-specific provider metadata instead of borrowing FailoverClustering IDs.

| Symptom | Inspect |
|---|---|
| VIP inaccessible | switch MAC/ARP handling, mode, adapter, firewall, route |
| Only node A gets tests | affinity, persistent connection, NAT, port rule |
| Cluster converged but HTTP fails | actual site binding/pool/app, node health |
| Node management unreachable | shared-MAC mode and selected adapter; use console |
| App session lost on drain | app state storage and client retry |

Remove only test DNS record, cluster membership, site/firewall as isolated lab rollback with console access. Verify dedicated IP and management connectivity afterward. Reference: [NLB overview](https://learn.microsoft.com/en-us/windows-server/networking/technologies/Network-Load-Balancing) · [NLB PowerShell module](https://learn.microsoft.com/en-us/powershell/module/networkloadbalancingclusters/).
