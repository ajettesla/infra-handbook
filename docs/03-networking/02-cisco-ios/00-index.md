# Cisco IOS

Router and switch configuration guides for Cisco IOS / IOS-XE, organized from foundational device services to routing redundancy and traffic analysis.

## Guides

| # | Guide | Focus | Status |
|---|---|---|---|
| 01 | [AAA — TACACS+ and RADIUS](01-aaa.md) | Centralized login/enable authentication with local fallback | done |
| 02 | [NTP](02-ntp.md) | Time sync with an NTP master hierarchy | done |
| 03 | [SNMPv2c Communities](03-snmp.md) | Read-only/read-write SNMP polling | done |
| 04 | [QoS — Marking and Remarking](04-qos.md) | Classify, mark DSCP, remark precedence | done |
| 05 | [NAT — Static Inside/Outside](05-nat.md) | Static translations in both directions | done |
| 06 | [DHCP Snooping](06-dhcp-snooping.md) | Trusted DHCP uplink and Option 82 handling | done |
| 07 | [GRE Tunnel](07-gre-tunnel.md) | Point-to-point GRE with EIGRP | done |
| 08 | [HSRP with Tracking](08-hsrp.md) | First-hop redundancy + IP SLA tracking | done |
| 09 | [GLBP](09-glbp.md) | Gateway load balancing across forwarders | done |
| 10 | [SPAN](10-span.md) | Port mirroring and EtherChannel lab | done |

## Planned

| Guide | Status |
|---|---|
| Switch basics — VLANs, trunking, STP, port-security | planned |
| Router basics — interfaces, static routes, DHCP | planned |
| Routing protocols — OSPF, BGP, EIGRP | planned |
| Device hardening — SSH, AAA, banners, logging, NTP | planned |
| Troubleshooting — show/debug command playbook | planned |

## Example configs

- [Switch baseline](../../../examples/cisco/switch-baseline.txt)

## Related

- [VPN section](../04-vpn/00-index.md) — site-to-site IPsec, IPsec over GRE
- [Network automation with Ansible](../../05-infrastructure-as-code/01-ansible/00-index.md)
