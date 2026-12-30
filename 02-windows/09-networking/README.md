# 09 Networking

[← 08 Storage, file systems and SMB](../08-storage/README.md) · [All chapters](../README.md) · [10 Active Directory and Group Policy →](../10-active-directory/README.md)

Read in this order. The original troubleshooting story is the foundation; the numbered companion lessons expand each stage into a terminal-first implementation.

| Lesson | What you learn |
|---|---|
| [09.00 Windows networking book](../networking/docs/networking.md) | Follow one broken file request through addressing, DNS, DHCP, identity and evidence. |
| [09.01 Interfaces, routing and IPv6](../networking/docs/interfaces-routing.md) | NDIS, NICs, IP configuration, route selection, ARP/ND and counters. |
| [09.02 Transport and capture](../networking/docs/transport-capture.md) | Sockets, TCP lifecycle, UDP, endpoint ownership, packet capture and audit. |
| [09.03 DNS and DHCP implementation](../networking/docs/dns-dhcp-implementation.md) | Client/server internals, zones, leases, options, dynamic updates and evidence. |
| [09.04 Firewall, NAT, NPS and VPN](../networking/docs/firewall-vpn-routing.md) | Effective rules/WFP, forwarding, remote network authentication and VPN paths. |

**Practice and references:** [Native network tools](../tools/docs/network-diagnostics.md) · [Netsh deep dive](../tools/docs/netsh.md) · [Read-only network snapshot script](../networking/scripts/Get-NetworkHealthSnapshot.ps1) · [Audit Policy](../logging/docs/audit-policy-reference.md).

## Source folder

[networking/](../networking/) — original lesson, script and configuration paths remain in place so existing links and automation keep working.
