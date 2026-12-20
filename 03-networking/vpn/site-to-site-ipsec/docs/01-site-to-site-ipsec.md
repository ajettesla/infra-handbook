# Site-to-Site IPsec VPN (Crypto Map)

> Replace each angle-bracket credential locally. Generate unique lab values, match the two ends of each connection and keep the filled copy out of Git.

> **Status:** imported · **Source:** Google Docs — "VPN" · **Last tested:** — · **Applies to:** Cisco IOS / IOS-XE routers (lab topology)
> **Files:** `03-networking/vpn/site-to-site-ipsec/config/`

## Goal

Build an IPsec site-to-site tunnel between two LANs (`192.168.1.0/24` and `192.168.2.0/24`) using ISAKMP policy, a transform set, an ACL for interesting traffic, and a crypto map applied to the WAN interface.

## Prerequisites

- Three routers: R1 (site A edge), R2 (transit), R3 (site B edge)
- WAN links: R1–R2 `10.1.1.0/24`, R2–R3 `10.1.2.0/24`
- EIGRP AS 10 between the routers

## Steps

Topology:

```text
LAN 192.168.1.0/24 -- R1 ==10.1.1.0/24== R2 ==10.1.2.0/24== R3 -- LAN 192.168.2.0/24
```

### 1. Router 1 — site A

```ios
enable
configure terminal

interface GigabitEthernet0/0
 ip address 192.168.1.1 255.255.255.0
 no shutdown
exit
!
interface Serial0/3/0
 ip address 10.1.1.1 255.255.255.0
 no shutdown
exit
!
router eigrp 10
 network 0.0.0.0 255.255.255.255
 no auto-summary
exit
!
ip dhcp pool pool1
 network 192.168.1.0 255.255.255.0
 default-router 192.168.1.1
exit
!
access-list 100 permit ip 192.168.1.0 0.0.0.255 192.168.2.0 0.0.0.255
!
crypto isakmp policy 10
 authentication pre-share
 encryption aes 256
 hash sha
 group 5
exit
crypto isakmp key <LAB_PSK> address 10.1.2.1
!
crypto ipsec transform-set SET1 esp-aes esp-sha-hmac
!
crypto map MAP1 10 ipsec-isakmp
 set transform-set SET1
 match address 100
 set peer 10.1.2.1
exit
!
interface Serial0/3/0
 crypto map MAP1
exit
```

> **Source inconsistency fixed:** the original document set the ISAKMP key peer to `10.1.2.1` but the crypto map `set peer` to `10.1.4.2`. Router 3's WAN address is `10.1.2.1`, so both now point there. The transform set in the source used `esp-aes` (128-bit); `esp-aes 256` upgrades it to match the ISAKMP AES-256 policy.

### 2. Router 2 — transit

```ios
enable
configure terminal

interface Serial0/3/0
 ip address 10.1.1.2 255.255.255.0
 no shutdown
exit
!
interface Serial0/3/1
 ip address 10.1.2.2 255.255.255.0
 no shutdown
exit
!
router eigrp 10
 network 0.0.0.0 255.255.255.255
 no auto-summary
exit
```

### 3. Router 3 — site B

The source document stops at the interface/EIGRP/DHCP config for R3 (note: its DHCP pool wrongly used `192.168.1.0` and `default router` with a space). The mirrored config below completes the tunnel so the lab actually comes up:

```ios
enable
configure terminal

interface GigabitEthernet0/0
 ip address 192.168.2.1 255.255.255.0
 no shutdown
exit
!
interface Serial0/3/0
 ip address 10.1.2.1 255.255.255.0
 no shutdown
exit
!
router eigrp 10
 network 0.0.0.0 255.255.255.255
 no auto-summary
exit
!
ip dhcp pool pool1
 network 192.168.2.0 255.255.255.0
 default-router 192.168.2.1
exit
!
access-list 100 permit ip 192.168.2.0 0.0.0.255 192.168.1.0 0.0.0.255
!
crypto isakmp policy 10
 authentication pre-share
 encryption aes 256
 hash sha
 group 5
exit
crypto isakmp key <LAB_PSK> address 10.1.1.1
!
crypto ipsec transform-set SET2 esp-aes 256 esp-sha-hmac
!
crypto map MAP1 10 ipsec-isakmp
 set transform-set SET2
 match address 100
 set peer 10.1.1.1
exit
!
interface Serial0/3/0
 crypto map MAP1
exit
```

## Verify

```ios
show crypto isakmp sa
show crypto ipsec sa
show crypto map
ping 192.168.2.1 source 192.168.1.1
```

- `show crypto isakmp sa` should show `QM_IDLE` with `ACTIVE` state.
- `show crypto ipsec sa` should show inbound/outbound SPIs and non-zero packet counters.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| ISAKMP SA stuck in MM_NO_STATE | Mismatched policy/key/peer | Verify `crypto isakmp policy`, key, and peer address on both sides |
| ISAKMP up, IPsec counters zero | ACL doesn't match "interesting traffic" | Mirror the ACL on both sides; ping the remote LAN from the source LAN |
| Encaps but no decaps | Transform-set mismatch | Same protocol/encryption/hash on both ends |
| Source doc's R3 had no crypto config | Incomplete document | Use the completed mirrored config above |
| Peer address mismatch (`10.1.4.2` vs `10.1.2.1`) | Source typo | Set peer to the actual remote WAN IP |

## References

- Cisco: [IPsec Site-to-Site VPN Configuration](https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/sec_conn_vpnav/configuration/15-mt/sec-vpn-15-mt-book.html)
- Related: [IPsec over GRE](../../ipsec-over-gre/docs/02-ipsec-over-gre.md), [GRE Tunnel](../../../cisco-ios/gre-tunnel/docs/07-gre-tunnel.md)
