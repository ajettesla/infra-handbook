# GRE Tunnel Configuration

> **Status:** imported · **Source:** Google Docs — "GRE TUNNEL CONFIGURATION" · **Last tested:** — · **Applies to:** Cisco IOS / IOS-XE routers (lab topology)
> **Files:** `03-networking/cisco-ios/gre-tunnel/config/`

## Goal

Connect two LANs (`192.168.1.0/24` behind R0 and `192.168.2.0/24` behind R3) across a transit network using a point-to-point GRE tunnel, and advertise the LANs over the tunnel with EIGRP.

## Prerequisites

- Four routers: R0, R1, R2, R3 in series (the middle two form the transit network)
- Transit links: `10.1.1.0/24` (R0–R1), `10.1.2.0/24` (R1–R2), `10.1.3.0/24` (R2–R3)
- Tunnel subnet: `1.1.1.0/30`

## Steps

Topology:

```text
LAN 192.168.1.0/24 -- R0 ==10.1.1.0/24== R1 ==10.1.2.0/24== R2 ==10.1.3.0/24== R3 -- LAN 192.168.2.0/24
```

### 1. Router 0 (tunnel endpoint)

```ios
enable
configure terminal

interface GigabitEthernet0/0/0
 ip address 192.168.1.1 255.255.255.0
 no shutdown
exit
!
interface GigabitEthernet0/0/1
 ip address 10.1.1.1 255.255.255.0
 no shutdown
exit
!
ip dhcp pool pool1
 network 192.168.1.0 255.255.255.0
 default-router 192.168.1.1
exit
!
interface Tunnel0
 ip address 1.1.1.2 255.255.255.252
 tunnel mode gre ip
 tunnel source GigabitEthernet0/0/1
 tunnel destination 10.1.3.2
 no shutdown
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

### 2. Router 1 (transit)

```ios
enable
configure terminal

interface GigabitEthernet0/0/0
 ip address 10.1.1.2 255.255.255.0
 no shutdown
exit
!
interface GigabitEthernet0/0/1
 ip address 10.1.2.2 255.255.255.0
 no shutdown
exit
!
router eigrp 10
 network 10.1.0.0 0.0.255.255
 no auto-summary
exit
```

### 3. Router 2 (transit)

```ios
enable
configure terminal

interface GigabitEthernet0/0/0
 ip address 10.1.2.1 255.255.255.0
 no shutdown
exit
!
interface GigabitEthernet0/0/1
 ip address 10.1.3.1 255.255.255.0
 no shutdown
exit
!
router eigrp 10
 network 10.1.0.0 0.0.255.255
 no auto-summary
exit
```

### 4. Router 3 (tunnel endpoint)

```ios
enable
configure terminal

interface GigabitEthernet0/0/1
 ip address 192.168.2.1 255.255.255.0
 no shutdown
exit
!
interface GigabitEthernet0/0/0
 ip address 10.1.3.2 255.255.255.0
 no shutdown
exit
!
ip dhcp pool pool1
 network 192.168.2.0 255.255.255.0
 default-router 192.168.2.1
exit
!
interface Tunnel0
 ip address 1.1.1.1 255.255.255.252
 tunnel mode gre ip
 tunnel source GigabitEthernet0/0/0
 tunnel destination 10.1.1.1
 no shutdown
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

> Tunnel IPs: R0 uses `1.1.1.2/30`, R3 uses `1.1.1.1/30`. `tunnel mode gre ip` is the explicit form of the default GRE mode.

## Verify

```ios
show interfaces Tunnel0
show ip route eigrp
show ip eigrp neighbors
ping 192.168.2.1 source 192.168.1.1
```

- `show interfaces Tunnel0` should show `up/up` with line protocol up.
- EIGRP 100 should exchange the LAN routes over the tunnel.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Tunnel line protocol down | Underlay unreachable or wrong destination | `ping 10.1.3.2 source 10.1.1.1`; check `tunnel destination` |
| Tunnel up but no LAN routes | EIGRP 100 missing tunnel/LAN networks | Check `show ip route eigrp`, `network 1.1.1.0` and LAN network |
| Tunnel flaps | Recursive routing (tunnel route via tunnel) | Ensure underlay prefixes are not routed through the tunnel |
| Asymmetric MTU issues | GRE overhead | Adjust `ip mtu` / `tunnel path-mtu-discovery` if needed |

## References

- Cisco: [GRE Tunnel Configuration](https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/interface/configuration/15-mt/if-15-mt-book/if-tun-gre.html)
- Related: [IPsec over GRE](../../../vpn/ipsec-over-gre/docs/02-ipsec-over-gre.md), [HSRP](../../hsrp/docs/08-hsrp.md)
