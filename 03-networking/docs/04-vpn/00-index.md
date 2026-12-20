# VPN

Site-to-site VPN configurations on Cisco IOS, from classic crypto-map IPsec to GRE-over-IPsec.

## Guides

| # | Guide | Focus | Status |
|---|---|---|---|
| 01 | [Site-to-Site IPsec (Crypto Map)](01-site-to-site-ipsec.md) | ISAKMP, transform set, ACL, crypto map | done |
| 02 | [IPsec VPN with GRE Tunnel](02-ipsec-over-gre.md) | IPsec profile protecting a GRE tunnel | done |

## Planned

| Guide | Status |
|---|---|
| Remote-access VPN (SSL/AnyConnect, WireGuard) | planned |
| VPN troubleshooting — IKE phases, MTU | planned |

## Files in this category

- `03-networking/configs/vpn/01-site-to-site-ipsec/` — R1, R2, R3 crypto-map configs
- `03-networking/configs/vpn/02-ipsec-over-gre/` — R1, R2, R3 IPsec-profile-over-GRE configs

## Related

- [Cisco IOS](../02-cisco-ios/00-index.md) — GRE Tunnel guide
- [Firewalls](../03-firewalls/00-index.md)
