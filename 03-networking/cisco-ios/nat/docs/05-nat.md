# NAT — Static Inside and Outside NAT

> **Status:** imported · **Source:** Google Docs — "NAT" · **Last tested:** — · **Applies to:** Cisco IOS / IOS-XE routers (lab topology)
> **Files:** `03-networking/cisco-ios/nat/config/`

## Goal

Translate addresses in both directions with static NAT: an inside host (`192.168.1.20`) is reachable as `20.20.20.20`, and an outside host is presented to the inside network as `192.168.1.10`.

## Prerequisites

- Three routers: R1 (internal edge), R2 (NAT router), R3 (external side)
- Flat routing or static defaults between them as shown below
- Two PCs: PC1 `192.168.1.20/24` (gateway `192.168.1.1`), PC2 `192.168.1.10` (gateway `192.168.1.3`)

## Steps

### 1. Router 1 — inside LAN edge

```ios
enable
configure terminal

interface FastEthernet0/0
 ip address 192.168.1.1 255.255.255.0
 no shutdown
exit
!
interface Serial2/0
 ip address 1.1.1.2 255.255.255.0
 no shutdown
exit
!
ip route 0.0.0.0 0.0.0.0 1.1.1.1
exit
```

### 2. Router 2 — NAT translation point

```ios
enable
configure terminal

interface Serial2/0
 ip address 1.1.1.1 255.255.255.0
 ip nat inside
 no shutdown
exit
!
interface Serial2/1
 ip address 1.1.2.1 255.255.255.0
 ip nat outside
 no shutdown
exit
!
ip route 10.10.10.10 255.255.255.255 1.1.2.2
ip route 192.168.1.20 255.255.255.255 1.1.1.2
ip route 192.168.1.10 255.255.255.255 1.1.1.2
!
ip nat inside source static 192.168.1.20 20.20.20.20
ip nat outside source static 192.168.1.10 10.10.10.10
exit
```

> The source document does not include the route for `192.168.1.10`; it is added above so return traffic to the translated outside host has a path.

### 3. Router 3 — external side

```ios
enable
configure terminal

interface FastEthernet0/0
 ip address 192.168.1.3 255.255.255.0
 no shutdown
exit
!
interface Serial2/0
 ip address 1.1.2.2 255.255.255.0
 no shutdown
exit
!
ip route 0.0.0.0 0.0.0.0 1.1.2.1
exit
```

### 4. PCs (lab)

| Host | IP | Gateway |
|---|---|---|
| PC1 | `192.168.1.20/24` | `192.168.1.1` |
| PC2 | `192.168.1.10/24` | `192.168.1.3` |

## Verify

On Router 2:

```ios
show ip nat translations
show ip nat statistics
clear ip nat translation *
```

- From PC1 `ping 1.1.2.1` (or the external side) and check the translation table shows `192.168.1.20` ↔ `20.20.20.20`.
- Confirm the outside host appears as `10.10.10.10` on the inside (`show ip route` on R2/R1).

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| No translations appear | Missing `ip nat inside`/`outside` on interfaces | Check interface roles |
| One-way ping fails | Missing return route | Add static routes for translated addresses |
| Translation exists but traffic dropped | No route to destination | Check routing on R1/R3 |
| Stale entries during tests | Old translations cached | `clear ip nat translation *` |

## References

- Cisco: [NAT Configuration Guide](https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipaddr_nat/configuration/15-mt/nat-15-mt-book.html)
- Related: [DHCP Snooping](../../dhcp-snooping/docs/06-dhcp-snooping.md), [Site-to-Site IPsec VPN](../../../vpn/site-to-site-ipsec/docs/01-site-to-site-ipsec.md)
