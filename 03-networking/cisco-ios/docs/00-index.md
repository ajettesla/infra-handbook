# Cisco IOS

Router and switch configuration guides for Cisco IOS / IOS-XE, organized from foundational device services to routing redundancy and traffic analysis.

## Guides

| # | Guide | Focus | Status |
|---|---|---|---|
| 01 | [AAA — TACACS+ and RADIUS](../aaa/docs/01-aaa.md) | Centralized login/enable authentication with local fallback | done |
| 02 | [NTP](../ntp/docs/02-ntp.md) | Time sync with an NTP master hierarchy | done |
| 03 | [SNMPv2c Communities](../snmp/docs/03-snmp.md) | Read-only/read-write SNMP polling | done |
| 04 | [QoS — Marking and Remarking](../qos/docs/04-qos.md) | Classify, mark DSCP, remark precedence | done |
| 05 | [NAT — Static Inside/Outside](../nat/docs/05-nat.md) | Static translations in both directions | done |
| 06 | [DHCP Snooping](../dhcp-snooping/docs/06-dhcp-snooping.md) | Trusted DHCP uplink and Option 82 handling | done |
| 07 | [GRE Tunnel](../gre-tunnel/docs/07-gre-tunnel.md) | Point-to-point GRE with EIGRP | done |
| 08 | [HSRP with Tracking](../hsrp/docs/08-hsrp.md) | First-hop redundancy + IP SLA tracking | done |
| 09 | [GLBP](../glbp/docs/09-glbp.md) | Gateway load balancing across forwarders | done |
| 10 | [SPAN](../span/docs/10-span.md) | Port mirroring and EtherChannel lab | done |

## Planned

| Guide | Status |
|---|---|
| Switch basics — VLANs, trunking, STP, port-security | planned |
| Router basics — interfaces, static routes, DHCP | planned |
| Routing protocols — OSPF, BGP, EIGRP | planned |
| Device hardening — SSH, AAA, banners, logging, NTP | planned |
| Troubleshooting — show/debug command playbook | planned |

## Example configs

## Configs

All device configurations are in `03-networking/cisco-ios/config/`, one folder per guide:

```
03-networking/cisco-ios/config/
├── 01-aaa/            r1-tacacs.cfg, r2-radius.cfg
├── 02-ntp/            r3-master.cfg, r2-client.cfg, r1-client.cfg
├── 03-snmp/           r0.cfg, r1.cfg, s0-switch.cfg
├── 04-qos/            r1-mark.cfg, r2-remark.cfg
├── 05-nat/            r1-inside.cfg, r2-nat.cfg, r3-outside.cfg
├── 06-dhcp-snooping/  router-gateway.cfg, switch.cfg
├── 07-gre-tunnel/     r0.cfg … r3.cfg
├── 08-hsrp/           r1-core.cfg, r2-active.cfg, r3-standby.cfg, r4-backup.cfg
├── 09-glbp/           r4-core.cfg, r2.cfg, r3.cfg, r1.cfg
├── 10-span/           router-dhcp.cfg, router-client.cfg, iou1-switch.cfg, iou2-switch.cfg
└── switch-baseline.cfg
```

## Related

- [VPN section](../../vpn/docs/00-index.md) — site-to-site IPsec, IPsec over GRE
- [Network automation with Ansible](../../../05-infrastructure-automation/ansible/docs/00-index.md)
