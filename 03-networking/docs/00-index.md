# Networking

Fundamentals first, then vendor specifics.

## Guides

| # | Guide | Status |
|---|---|---|
| 01 | Fundamentals — OSI/TCP-IP, subnetting, VLANs, routing basics | planned |
| 02 | [Cisco IOS](02-cisco-ios/00-index.md) — AAA, NTP, SNMP, QoS, NAT, DHCP snooping, GRE, HSRP, GLBP, SPAN | done |
| 03 | [Firewalls](03-firewalls/00-index.md) — ASA, Fortinet, Palo Alto | planned |
| 04 | [VPN](04-vpn/00-index.md) — site-to-site IPsec, IPsec over GRE | done |

## Files in this category

- `03-networking/configs/cisco-ios/` — per-guide device configs (AAA → SPAN) and `switch-baseline.cfg`
- `03-networking/configs/vpn/` — site-to-site IPsec and IPsec-over-GRE router configs

## Related

- [Linux networking](../01-linux/00-index.md)
- [Network automation with Ansible](../05-infrastructure-automation/02-configuration-management/00-index.md)
