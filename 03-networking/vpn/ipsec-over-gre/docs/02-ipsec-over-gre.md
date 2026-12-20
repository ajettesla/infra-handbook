# IPsec VPN with GRE Tunnel

> Replace each angle-bracket credential locally. Generate unique lab values, match the two ends of each connection and keep the filled copy out of Git.

> **Status:** imported · **Source:** Google Docs — "IPSEC VPN WITH GRE TUNNEL" · **Last tested:** — · **Applies to:** Cisco IOS / IOS-XE routers (lab topology)
> **Files:** `03-networking/vpn/ipsec-over-gre/config/`

## Goal

Encrypt GRE tunnel traffic with IPsec using an IPsec profile (`tunnel mode ipsec ipv4` + `tunnel protection ipsec profile`). Two LANs exchange routes through the encrypted tunnel over EIGRP.

## Prerequisites

- Three routers: R1 (site A), R2 (transit), R3 (site B)
- WAN links: R1–R2 `10.1.1.0/24`, R2–R3 `10.1.2.0/24`
- EIGRP AS 10 for the underlay; EIGRP AS 100 for the LAN/tunnel routes

## Steps

### 1. Router 1 — site A

```ios
enable
configure terminal

interface FastEthernet0/0
 ip address 192.168.1.1 255.255.255.0
 no shutdown
exit
!
interface Serial2/0
 ip address 10.1.1.1 255.255.255.0
 no shutdown
exit
!
ip dhcp pool pool1
 network 192.168.1.0 255.255.255.0
 default-router 192.168.1.1
exit
!
crypto isakmp policy 10
 encryption aes 256
 authentication pre-share
 group 5
 lifetime 3600
exit
crypto isakmp key <LAB_PSK> address 10.1.2.1
!
crypto ipsec transform-set SET1 esp-aes 256 esp-sha-hmac
crypto ipsec profile P1
 set transform-set SET1
exit
!
interface Tunnel0
 ip address 1.1.1.1 255.255.255.252
 tunnel source Serial2/0
 tunnel destination 10.1.2.1
 tunnel mode ipsec ipv4
 tunnel protection ipsec profile P1
exit
!
router eigrp 10
 network 10.1.0.0 0.0.255.255
 no auto-summary
exit
!
router eigrp 100
 network 192.168.0.0 0.0.255.255
 network 1.1.1.0 255.255.255.252
 no auto-summary
exit
```

### 2. Router 2 — transit

```ios
enable
configure terminal

interface Serial2/0
 ip address 10.1.1.2 255.255.255.0
 no shutdown
exit
!
interface Serial2/1
 ip address 10.1.2.2 255.255.255.0
 no shutdown
exit
!
router eigrp 10
 network 10.1.0.0 0.0.255.255
 no auto-summary
exit
```

### 3. Router 3 — site B

```ios
enable
configure terminal

interface FastEthernet0/0
 ip address 192.168.2.1 255.255.255.0
 no shutdown
exit
!
interface Serial2/0
 ip address 10.1.2.1 255.255.255.0
 no shutdown
exit
!
ip dhcp pool pool1
 network 192.168.2.0 255.255.255.0
 default-router 192.168.2.1
exit
!
crypto isakmp policy 10
 encryption aes 256
 authentication pre-share
 group 5
 lifetime 3600
exit
crypto isakmp key <LAB_PSK> address 10.1.1.1
!
crypto ipsec transform-set SET2 esp-aes 256 esp-sha-hmac
crypto ipsec profile P2
 set transform-set SET2
exit
!
interface Tunnel0
 ip address 1.1.1.2 255.255.255.252
 tunnel source Serial2/0
 tunnel destination 10.1.1.1
 tunnel mode ipsec ipv4
 tunnel protection ipsec profile P2
exit
!
router eigrp 10
 network 10.1.0.0 0.0.255.255
 no auto-summary
exit
!
router eigrp 100
 network 192.168.0.0 0.0.255.255
 network 1.1.1.0 255.255.255.252
 no auto-summary
exit
```

> **Source inconsistency fixed:** R3's tunnel address was `1.1.1.1/30` (same as R1). It is corrected to `1.1.1.2/30`.

## Verify

```ios
show interfaces Tunnel0
show crypto isakmp sa
show crypto ipsec sa
show ip route eigrp
ping 192.168.2.1 source 192.168.1.1
```

- Tunnel should be `up/up`, ISAKMP SA `QM_IDLE`/`ACTIVE`, and IPsec SAs showing encrypt/decrypt counters.
- EIGRP 100 should carry `192.168.1.0/24` and `192.168.2.0/24` over the tunnel.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Tunnel protocol down | Underlay route to tunnel destination missing | Check EIGRP 10 and `ping 10.1.2.1 source 10.1.1.1` |
| Tunnel up, no encrypted packets | Missing `tunnel protection ipsec profile` | Apply profile under the tunnel interface |
| ISAKMP fails | Key/peer mismatch | Same pre-shared key, correct peer underlay IP |
| Duplicate tunnel subnet | Wrong tunnel IP on one end | Use `.1/30` and `.2/30` on the two ends |
| MTU / PMTU drops | IPsec overhead over GRE | Lower tunnel `ip mtu` or enable PMTUD |

## References

- Cisco: [GRE over IPsec](https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/sec_conn_vpnav/configuration/15-mt/sec-vpn-15-mt-book.html)
- Related: [Site-to-Site IPsec](../../site-to-site-ipsec/docs/01-site-to-site-ipsec.md), [GRE Tunnel](../../../cisco-ios/gre-tunnel/docs/07-gre-tunnel.md)
