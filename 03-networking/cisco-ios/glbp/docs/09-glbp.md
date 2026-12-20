# GLBP — Gateway Load Balancing Protocol

> **Status:** imported · **Source:** Google Docs — "GLBP_CONFIGURATION" · **Last tested:** — · **Applies to:** Cisco IOS / IOS-XE routers (lab topology)
> **Files:** `03-networking/cisco-ios/glbp/config/`

## Goal

Share one virtual gateway IP (`192.168.4.1`) across three routers with GLBP group 10, load-balancing client traffic across all active forwarders in round-robin fashion.

## Prerequisites

- Four routers: R4 is the transit/core router (loopback `8.8.8.8`), R1/R2/R3 are LAN routers
- EIGRP AS 10 across `192.168.0.0/16`
- LAN subnet `192.168.4.0/24`, virtual gateway `192.168.4.1`
- A DHCP server for the LAN (lab IOU2 at `192.168.4.2`)

## Steps

### 1. Router 4 — core router

```ios
enable
configure terminal

interface Loopback1
 ip address 8.8.8.8 255.255.255.255
 no shutdown
exit
!
interface Serial2/2
 ip address 192.168.1.1 255.255.255.0
 no shutdown
exit
!
interface Serial2/1
 ip address 192.168.2.1 255.255.255.0
 no shutdown
exit
!
interface Serial2/0
 ip address 192.168.3.1 255.255.255.0
 no shutdown
exit
!
router eigrp 10
 network 192.168.0.0 0.0.255.255
 no auto-summary
exit
```

### 2. Router 2 — GLBP member (and DHCP server for the LAN)

```ios
enable
configure terminal

interface Serial2/0
 ip address 192.168.3.2 255.255.255.0
 no shutdown
exit
!
interface FastEthernet0/0
 ip address 192.168.4.2 255.255.255.0
 no shutdown
exit
!
router eigrp 10
 network 192.168.0.0 0.0.255.255
 network 8.8.8.8 0.0.0.0
 no auto-summary
exit
!
ip dhcp pool pool1
 network 192.168.4.0 255.255.255.0
 default-router 192.168.4.1
exit
!
ip route 8.8.8.8 255.255.255.255 Serial2/0
!
interface FastEthernet0/0
 glbp 10 ip 192.168.4.1
 glbp 10 forwarder preempt
 glbp 10 priority 110
 glbp 10 load-balancing round-robin
exit
```

### 3. Router 3 — GLBP member

```ios
enable
configure terminal

interface Serial2/0
 ip address 192.168.2.2 255.255.255.0
 no shutdown
exit
!
interface FastEthernet0/0
 ip address 192.168.4.3 255.255.255.0
 no shutdown
exit
!
router eigrp 10
 network 192.168.0.0 0.0.255.255
 no auto-summary
exit
!
ip route 8.8.8.8 255.255.255.255 Serial2/0
!
interface FastEthernet0/0
 glbp 10 ip 192.168.4.1
 glbp 10 forwarder preempt
 glbp 10 priority 110
 glbp 10 load-balancing round-robin
exit
```

### 4. Router 1 — GLBP member

```ios
enable
configure terminal

interface Serial2/1
 ip address 192.168.1.2 255.255.255.0
 no shutdown
exit
!
interface FastEthernet0/0
 ip address 192.168.4.4 255.255.255.0
 no shutdown
exit
!
router eigrp 10
 network 192.168.0.0 0.0.255.255
 network 8.8.8.8 0.0.0.0
 no auto-summary
exit
!
ip route 8.8.8.8 255.255.255.255 Serial2/1
!
interface FastEthernet0/0
 glbp 10 ip 192.168.4.1
 glbp 10 forwarder preempt
 glbp 10 priority 110
 glbp 10 load-balancing round-robin
exit
```

### 5. DHCP server (lab IOU2)

```ios
enable
configure terminal
ip dhcp-server 192.168.4.2
exit
```

## Verify

```ios
show glbp
show glbp brief
show glbp FastEthernet0/0
```

- One router is **Active** (AVG), the other two are **Standby**; `show glbp` lists all forwarders and their virtual MAC addresses.
- Clients' ARP entries for `192.168.4.1` rotate between the forwarder virtual MACs as they send traffic.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Only one forwarder used | Load balancing not set | `glbp 10 load-balancing round-robin` on all members |
| GLBP stuck in Init | Different group/subnet or L2 filtering | Check virtual IP, subnet, `show glbp brief` |
| Clients don't get DHCP | DHCP pool/server misconfigured | Check `ip dhcp pool`, server IP, `default-router 192.168.4.1` |
| Router not participating | Missing `glbp 10 ip` on interface | Add group config on the LAN interface |

## References

- Cisco: [GLBP Configuration Guide](https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipapp_fhrp/configuration/15-mt/fhp-15-mt-book.html)
- Related: [HSRP](../../hsrp/docs/08-hsrp.md), [GRE Tunnel](../../gre-tunnel/docs/07-gre-tunnel.md)
