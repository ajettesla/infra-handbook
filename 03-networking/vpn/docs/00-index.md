# VPN

Site-to-site VPN configurations on Cisco IOS, from classic crypto-map IPsec to GRE-over-IPsec.

## Guides

| # | Guide | Focus | Status |
|---|---|---|---|
| 01 | [Site-to-Site IPsec (Crypto Map)](../site-to-site-ipsec/docs/01-site-to-site-ipsec.md) | ISAKMP, transform set, ACL, crypto map | done |
| 02 | [IPsec VPN with GRE Tunnel](../ipsec-over-gre/docs/02-ipsec-over-gre.md) | IPsec profile protecting a GRE tunnel | done |

## Planned

| Guide | Status |
|---|---|
| Remote-access VPN (SSL/AnyConnect, WireGuard) | planned |
| VPN troubleshooting — IKE phases, MTU | planned |

## Files in this category

- `03-networking/vpn/site-to-site-ipsec/config/` — R1, R2, R3 crypto-map configs
- `03-networking/vpn/ipsec-over-gre/config/` — R1, R2, R3 IPsec-profile-over-GRE configs

## Related

- [Cisco IOS](../../cisco-ios/docs/00-index.md) — GRE Tunnel guide
- [Firewalls](../../firewalls/docs/00-index.md)
