---
title: "Network Security: VPN, SD-WAN, Peering, PrivateLink"
description: "Network security comparison: VPN, SD-WAN, MPLS, VPC peering, PrivateLink/PSC/Private Endpoint across AWS, GCP, Azure"
tags: [vpn, sdwan, mpls, peering, privatelink, psc, private-endpoint, network-security]
cloud: all
level: 300
version: "1.0"
date: 2026-11-21
authors: ["LND Cloud Guide Contributors"]
references:
  - "AWS VPN Documentation"
  - "Google Cloud VPN Documentation"
  - "Azure VPN Gateway Documentation"
---

# Abstract

Network security comparison covering VPN (Site-to-Site, Client), SD-WAN, MPLS/private connectivity, VPC peering, and private service access across AWS, GCP, and Azure.

# 1. VPN Services

## 1.1 AWS VPN

| Type | Specification |
|------|---------------|
| **Site-to-Site VPN** | IPsec (IKEv1/v2), AES-128/256, SHA-1/2, DH Groups 2/14/24. 1.25 Gbps per tunnel. Active/Active (BGP). $0.05/hour/tunnel + data out. |
| **Client VPN** | OpenVPN-based, SAML/OIDC/AD auth, MFA, split-tunnel, $0.10/hour/connection + $0.05/GB. |
| **VPN CloudHub** | Hub-and-spoke for multiple on-prem sites. |

## 1.2 GCP Cloud VPN

| Type | Specification |
|------|---------------|
| **HA VPN** | 99.99% SLA, 2 VPN gateways per region, 3 Gbps per tunnel, BGP/Static routing, IPsec (IKEv2). $0.06/hour/gateway + data out. |
| **Classic VPN** | Single gateway, 3 Gbps, static routes only. Deprecated for new deployments. |
| **Partner Interconnect** | VPN as a service via partners (e.g., Cisco, Fortinet). |

## 1.3 Azure VPN Gateway

| Type | Specification |
|------|---------------|
| **Site-to-Site** | IPsec/IKEv2, Active/Active (BGP), up to 10 Gbps (VpnGw1-5). $0.04-$0.86/hour + data out. |
| **Point-to-Site** | OpenVPN, IKEv2, SSTP. RADIUS/Entra ID auth. $0.03/hour/connection. |
| **ExpressRoute + VPN** | Failover, encryption over ExpressRoute. |

# 2. SD-WAN Integration

| Provider | Native SD-WAN | Partner Integration |
|----------|---------------|---------------------|
| **AWS** | AWS Cloud WAN (managed WAN) | Transit Gateway Connect (Cisco, Aviatrix, Aruba, Fortinet, Versa) |
| **GCP** | Network Connectivity Center (hub/spoke) | Partner Interconnect (Cisco, Fortinet, Palo Alto, Versa) |
| **Azure** | Virtual WAN (hub, secured hub) | Virtual WAN partners (Cisco, Fortinet, Palo Alto, Aruba, Versa, Barracuda) |

### AWS Cloud WAN
- **Core Network**: Global network backbone managed by AWS
- **Segments**: Logical isolation (prod, dev, security)
- **Attachments**: VPC, VPN, Direct Connect, Cloud WAN Connect (SD-WAN)
- **Routing**: Centralized policy, segment routing
- **Cost**: $0.075/hour per attachment + $0.02/GB

### Azure Virtual WAN
- **Hub Types**: Basic (VPN only), Standard (VPN + ExpressRoute + P2S + Firewall + NVA)
- **Secured Hub**: Azure Firewall + Firewall Manager policy
- **Routing**: BGP, custom routes, NVA integration
- **Global**: Hub-to-hub mesh across regions
- **Cost**: Standard hub $0.25/hour + $0.02/GB

### GCP Network Connectivity Center
- **Hub-and-Spoke**: VPC spokes, hybrid spokes (VPN, Interconnect, third-party)
- **Mesh**: Spoke-to-spoke via hub
- **Policy**: Route advertisement, firewall integration
- **Cost**: $0.01/hour per spoke + data processing

# 3. MPLS and Private Connectivity

| Feature | AWS Direct Connect | GCP Cloud Interconnect | Azure ExpressRoute |
|---------|-------------------|------------------------|-------------------|
| **Layer** | Layer 2 (VLAN) / Layer 3 (BGP) | Layer 2 (VLAN) / Layer 3 (BGP) | Layer 3 (BGP) |
| **Bandwidth** | 1/10/100 Gbps (Dedicated), 50 Mbps-10 Gbps (Hosted) | 10/100 Gbps (Dedicated), 50 Mbps-10 Gbps (Partner) | 50 Mbps - 100 Gbps (Direct: 10/100 Gbps) |
| **Redundancy** | Dual connections, diverse paths | Dual connections, diverse paths | Active/Active (ExpressRoute), Zone-redundant |
| **Global Reach** | DX Gateway + TGW | NCC + Interconnect | ExpressRoute Global Reach |
| **Encryption** | MACsec (10/100 Gbps), IPsec over DX | MACsec (Dedicated), IPsec over Partner | MACsec (Direct), IPsec over ExpressRoute |
| **SLA** | 99.99% (Dedicated) | 99.99% (Dedicated HA) | 99.95% (Standard), 99.99% (Direct) |
| **Cost Model** | Port-hour + data out | Port-hour + data out | Port-hour + data out |

# 4. VPC Peering and Private Connectivity

See [06-vpc-peering.md](06-vpc-peering.md) for detailed VPC peering and PrivateLink/PSC/Private Endpoint comparison.


# 5. Cloud Firewall Architecture and Traffic Enforcement

## 5.1 Network architecture fundamentals

| Component | AWS | Azure | Google Cloud |
|---|---|---|---|
| Virtual network | Regional VPC | Regional VNet | Global VPC |
| Subnet | Zonal | Regional | Regional |
| VM | Zonal EC2 instance | Zonal or regional deployment | Zonal Compute Engine instance |
| Network address space | VPC CIDR and subnet CIDRs | VNet address space and subnet prefixes | Subnet CIDRs; no mandatory parent VPC CIDR |
| VM interface | ENI | NIC | Virtual NIC |
| Internal routing | Local VPC routes | System VNet routes | Automatically generated subnet routes |
| Internet routing | Explicit Internet Gateway and route | System internet route or custom routing | Default internet gateway next hop |
| Private outbound internet | NAT Gateway with appropriate routes | NAT Gateway associated with subnet | Public Cloud NAT configured with Cloud Router |

Routing determines whether a destination is reachable; firewall policy determines whether traffic is permitted. Both must permit a connection. A public IP or suitable NAT mechanism is also necessary for ordinary IPv4 internet connectivity. Cloud Router is a control-plane service, not an inline packet-forwarding appliance.

## 5.2 Policy association versus enforcement

A policy's configuration scope is not necessarily its packet enforcement location. Cloud software-defined networking (SDN) separates the control plane (configuration and policy distribution) from the data plane (packet processing).

```text
AWS                         Azure                       Google Cloud
Regional VPC                Regional VNet               Global VPC
  |                           |                           | VPC firewall rules
  +-- Subnet [NACL]           +-- Subnet [NSG]             +-- Regional subnet
       |                           |                           |
       +-- ENI [SG]                +-- NIC [NSG]               +-- NIC [applicable rules]
            |                           |                           |
            VM                          VM                          VM
```

These are logical associations, not physical firewall appliances or packet hops.

- AWS Security Groups (SGs) attach to network interfaces. Network ACLs (NACLs) associate with subnets and filter traffic crossing subnet boundaries.
- Azure Network Security Groups (NSGs) can associate with a subnet, NIC, or both. Subnet NSGs also govern traffic between VMs within that subnet.
- Google Cloud VPC firewall rules belong to a VPC and are enforced in the distributed virtual network for applicable VM interfaces, including internal traffic. Rules can target all instances, network tags, or service accounts (subject to rule-type restrictions). A multi-NIC VM is subject to the rules of each interface's network.

A VPC-wide configuration does not imply that packets must travel to a central firewall. GCP can distribute policy to its virtual networking data plane and filter traffic near workloads.

## 5.3 Firewall mechanism comparison

| Feature | AWS NACL | AWS SG | Azure subnet NSG | Azure NIC NSG | GCP VPC firewall |
|---|---|---|---|---|---|
| Association | Subnet | ENI | Subnet | NIC | VPC with target selection |
| Stateful | No | Yes | Yes | Yes | Yes |
| Explicit allow | Yes | Yes | Yes | Yes | Yes |
| Explicit deny | Yes | No | Yes | Yes | Yes |
| Rule evaluation | Lowest matching rule number | Union of allows | Lowest matching priority | Lowest matching priority | Highest precedence applicable rule (lower numeric priority); deny wins ties in classic VPC rules |
| Return traffic | Separate reverse-direction rules | Automatically allowed for tracked connections | Automatically allowed for tracked connections | Automatically allowed for tracked connections | Automatically allowed for tracked connections |

Stateful filtering tracks connections and permits corresponding return traffic. Stateless filtering evaluates each direction independently. For AWS NACLs, remember ephemeral client ports when configuring return traffic. AWS SGs attached to the same interface combine their allow rules; Azure subnet and NIC NSGs must both permit a new connection when both apply.

## 5.4 Communication control matrix

The following table describes filtering capability, not default permission. Assume ordinary routed VM traffic through applicable interfaces.

| Communication | AWS NACL | AWS SG | Azure subnet NSG | Azure NIC NSG | GCP VPC firewall |
|---|---|---|---|---|---|
| Same subnet VM-to-VM | No | Yes | Yes | Yes | Yes |
| Different subnets | Yes | Yes | Yes | Yes | Yes |
| Different zones | Yes | Yes | Yes | Yes | Yes |
| Peered networks | Yes | Yes | Yes | Yes | Yes |
| Internet to VM | Yes | Yes | Yes | Yes | Yes |
| VM to internet | Yes | Yes | Yes | Yes | Yes |
| On-premises to/from VM | Yes | Yes | Yes | Yes | Yes |
| Local traffic within one VM | No | No | No | No | No |

AWS cross-zone communication necessarily crosses subnet boundaries. Provider-reserved traffic and managed service paths can have special filtering behavior. Guest OS firewalls remain separate.

## 5.5 Packet flow examples

Assume VM-A (10.10.1.10), VM-B (10.10.1.20) and VM-C (10.10.2.10).

### Same subnet: VM-A to VM-B

```text
AWS:   A -> SG egress -> virtual network -> SG ingress -> B
Azure: A -> NIC NSG -> subnet NSG egress -> subnet NSG ingress -> NIC NSG -> B
GCP:   A -> applicable egress rules -> virtual network -> applicable ingress rules -> B
```

AWS NACLs do not filter traffic between instances in the same subnet. Azure subnet NSGs and GCP VPC firewall rules can control this communication.

### Different subnets: VM-A to VM-C

```text
AWS:   A -> SG -> NACL-A -> VPC routing -> NACL-B -> SG -> C
Azure: A -> NIC NSG -> subnet NSG-A -> VNet routing -> subnet NSG-B -> NIC NSG -> C
GCP:   A -> egress rules -> VPC routing -> ingress rules -> C
```

No additional router VM is needed for ordinary communication between subnets in the same virtual network. The diagrams show logical policy checks, not physical processing stages or performance measurements.

### Internet ingress and egress

```text
AWS:   Internet -> IGW -> subnet NACL -> SG -> VM
Azure: Internet -> Azure public IP path -> subnet NSG -> NIC NSG -> VM
GCP:   Internet -> external IP path -> applicable ingress rules -> VM

AWS:   VM -> SG -> NACL -> IGW or NAT path -> Internet
Azure: VM -> NIC NSG -> subnet NSG -> public IP or NAT path -> Internet
GCP:   VM -> applicable egress rules -> external IP or Cloud NAT -> Internet
```

These are simplified direct VM paths; proxy load balancers and managed services have different paths. Outbound NAT does not itself allow unsolicited inbound connections.

## 5.6 Default communication behavior

| Behavior | AWS default SG and default NACL | Azure default NSG rules | GCP default network | GCP custom VPC without added rules |
|---|---|---|---|---|
| Internal routing | Available | Available | Available | Available |
| Same/different subnet new connections | Allowed between members of same default SG | Allowed by VirtualNetwork default rules | Allowed for matching default-allow-internal ranges | Denied by implied ingress rule |
| Unsolicited internet ingress | Denied | Denied | Selected default rules allow SSH, RDP and ICMP | Denied |
| Internet egress policy | Allowed | Allowed | Allowed | Allowed |

These defaults describe firewall permission, not guaranteed connectivity. Azure VirtualNetwork service tag can include connected network prefixes. GCP implied IPv4 ingress deny and egress allow rules have priority 65535. A custom VPC does not automatically inherit the default network's explicit allow rules.

## 5.7 Advantages and trade-offs

| Design concern | AWS | Azure | Google Cloud |
|---|---|---|---|
| Independent subnet guardrail | NACL, stateless | Subnet NSG, stateful | No equivalent subnet NSG association in classic VPC rules |
| Workload-level control | ENI SG | NIC NSG | VPC rule targets |
| Same-subnet filtering | SG | Subnet and/or NIC NSG | Applicable VPC rules |
| Defense in depth | Complementary SG and NACL controls | Independent subnet and NIC policies | Priority-based rules and hierarchical firewall policies |
| Operational trade-off | Reverse-direction NACL rules and multiple policy types | Multiple associations can complicate troubleshooting | Central policy simplifies reuse, but target selection, priority and policy scope require care |

Azure's independent subnet association lets a network administrator impose a common restriction that a NIC-level allow cannot override. AWS provides a similar independent boundary through NACLs, but NACLs are stateless and cannot filter same-subnet traffic. GCP can achieve comparable workload filtering through centrally defined rules, target selection and higher-level policies; this is not identical to a subnet-attached policy. A source CIDR matches addresses, not the destination workload's subnet membership. Tags or service accounts must be managed carefully when implementing workload groups.

None of these designs is universally superior. The choice depends on administrative separation, policy reuse, audit requirements and desired security boundaries.

## 5.8 Network firewall, NGFW and WAF placement

| Function | AWS | Azure | Google Cloud |
|---|---|---|---|
| Distributed workload filtering | SG/NACL | NSG | VPC firewall |
| Managed network inspection | AWS Network Firewall | Azure Firewall | Cloud NGFW |
| Third-party appliance insertion | Gateway Load Balancer and endpoints, route tables | NVA with user-defined routes or Gateway Load Balancer | Supported appliance designs using routes and internal passthrough Network Load Balancer next hops |
| Web application firewall | AWS WAF with supported resources such as ALB | Application Gateway WAF or Front Door WAF | Cloud Armor with supported load balancer backend services |

```text
Internet -> Application Load Balancer / WAF -> Application VM
                                               |
                                      Workload firewall rules
                                               |
                                          Database VM

Separate network inspection pattern:
Source -> routing / supported inspection insertion -> NGFW -> destination
```

A WAF inspects HTTP(S) application requests; a network firewall controls network flows, and an NGFW can provide deeper inspection depending on its configuration. A Palo Alto or other third-party appliance must be deliberately inserted into the traffic path; merely deploying its VM does not inspect all VPC traffic. Stateful appliance designs must preserve return-path symmetry, enable required forwarding settings, and use supported HA and routing patterns. Same-subnet traffic is not automatically redirected through an appliance.

## 5.9 Planned hands-on verification

Use a custom GCP VPC named lab-vpc, subnet 10.10.1.0/24 in asia-south1, and a second subnet 10.10.2.0/24. Deploy test Linux VMs and verify:

1. Same-subnet and cross-subnet routes exist before firewall allows are added.
2. New internal TCP connections fail without ingress permission.
3. A targeted ingress allow permits only the intended workload and port.
4. A higher-priority deny blocks a new connection; test new sessions rather than relying on existing tracked connections.
5. Removing an external IP changes internet connectivity; configure Cloud NAT for outbound access and IAP for authorized private administration.
6. Inspect effective firewall rules, VPC routes, firewall logs and Connectivity Tests; distinguish cloud policy failures from guest firewall or application listener failures.

Use restricted test sources and ports, avoid broad public SSH exposure, and delete billable resources after testing. These are proposed labs, not completed or measured experiments.

## 5.10 Further reading

- [AWS Security Groups](https://docs.aws.amazon.com/vpc/latest/userguide/vpc-security-groups.html)
- [AWS Network ACLs](https://docs.aws.amazon.com/vpc/latest/userguide/vpc-network-acls.html)
- [Azure NSG traffic evaluation](https://learn.microsoft.com/en-us/azure/virtual-network/network-security-group-how-it-works)
- [Google Cloud VPC firewall rules](https://cloud.google.com/firewall/docs/firewalls)
- [Google Cloud VPC routes](https://cloud.google.com/vpc/docs/routes)
- [Google Cloud NAT](https://cloud.google.com/nat/docs/overview)
- [Google Cloud Armor](https://cloud.google.com/armor/docs/cloud-armor-overview)


# References

[1] AWS, "VPN Documentation," https://docs.aws.amazon.com/vpn/
[2] Google Cloud, "Cloud VPN Documentation," https://cloud.google.com/vpn/docs
[3] Microsoft, "VPN Gateway Documentation," https://learn.microsoft.com/azure/vpn-gateway/
[4] AWS, "Cloud WAN Documentation," https://docs.aws.amazon.com/cloudwan/
[5] Microsoft, "Virtual WAN Documentation," https://learn.microsoft.com/azure/virtual-wan/
[6] Google Cloud, "Network Connectivity Center," https://cloud.google.com/network-connectivity/docs/network-connectivity-center/overview
