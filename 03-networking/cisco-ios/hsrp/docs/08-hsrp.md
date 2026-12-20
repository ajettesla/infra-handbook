# HSRP with Interface Tracking

> **Status:** imported · **Source:** Google Docs — "HSRP_WITH_TRACKING" · **Last tested:** — · **Applies to:** Cisco IOS / IOS-XE routers (lab topology)
> **Files:** `03-networking/cisco-ios/hsrp/config/`

## Goal

Provide first-hop redundancy for the `192.168.4.0/24` LAN with HSRP group 10 (virtual IP `192.168.4.1`). Three routers share the group; the active router steps down if its path to the core (`8.8.8.8`) fails, using IP SLA tracking.

## Prerequisites

- Four routers: R1 as the core/transit router (loopback `8.8.8.8`), R2/R3/R4 as HSRP members on the LAN
- EIGRP AS 10 across `192.168.0.0/16`
- Each HSRP member has a static route to `8.8.8.8` via its serial uplink

## Steps

### 1. Router 1 — core (loopback `8.8.8.8`)

```ios
enable
configure terminal

interface Loopback1
 ip address 8.8.8.8 255.255.255.255
 no shutdown
exit
!
interface Serial2/3
 ip address 192.168.1.1 255.255.255.0
 no shutdown
exit
!
interface Serial2/2
 ip address 192.168.2.1 255.255.255.0
 no shutdown
exit
!
interface Serial2/1
 ip address 192.168.3.1 255.255.255.0
 no shutdown
exit
!
router eigrp 10
 network 192.168.0.0 0.0.255.255
 no auto-summary
exit
```

### 2. Router 2 — HSRP active (priority 130)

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
ip sla monitor 10
 type echo protocol ipIcmpEcho 8.8.8.8 source-interface Serial2/0
 frequency 5
exit
ip sla monitor schedule 10 start-time now life forever
!
interface FastEthernet0/0
 standby 10 ip 192.168.4.1
 standby 10 preempt
 standby 10 priority 130
 standby 10 track 10 decrement 11
exit
```

### 3. Router 3 — HSRP standby (priority 120)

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
ip sla monitor 10
 type echo protocol ipIcmpEcho 8.8.8.8 source-interface Serial2/0
 frequency 5
exit
ip sla monitor schedule 10 start-time now life forever
!
interface FastEthernet0/0
 standby 10 ip 192.168.4.1
 standby 10 preempt
 standby 10 priority 120
 standby 10 track 10 decrement 11
exit
```

> The source document uses `source-interface s2/1` on R3, but the interface configured on R3 is `Serial2/0`; it is corrected above. Also note `ip sla monitor` is legacy syntax — current IOS-XE uses `ip sla 10` / `track 10 ip sla 10` and `standby 10 track 10 decrement 11`.

### 4. Router 4 — HSRP backup (priority 110)

```ios
enable
configure terminal

interface Serial2/0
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
ip route 8.8.8.8 255.255.255.255 Serial2/0
!
ip sla monitor 10
 type echo protocol ipIcmpEcho 8.8.8.8 source-interface Serial2/0
 frequency 5
exit
ip sla monitor schedule 10 start-time now life forever
!
interface FastEthernet0/0
 standby 10 ip 192.168.4.1
 standby 10 preempt
 standby 10 priority 110
 standby 10 track 10 decrement 11
exit
```

## Verify

```ios
show standby
show standby brief
show standby FastEthernet0/0
show ip sla monitor statistics
```

- R2 should be Active (priority 130), R3 Standby (120), R4 Listen (110).
- Shut down R2's uplink (`shutdown` on `Serial2/0`): the SLA fails, priority drops to 119, R3 becomes Active.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| All routers Listen/Init | Different group/VLAN or L2 problem | Check `show standby brief`, virtual IP, subnet |
| Preempt not happening | Missing `standby preempt` | Add preempt, verify priority |
| SLA never up | ICMP echo to `8.8.8.8` fails | Check route to 8.8.8.8 and `source-interface` |
| Two Active routers | L2 filtering of HSRP multicast (`224.0.0.2`) | Check switch ports/ACLs |

## References

- Cisco: [HSRP Configuration Guide](https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipapp_fhrp/configuration/15-mt/fhp-15-mt-book.html)
- Related: [GLBP](../../glbp/docs/09-glbp.md), [GRE Tunnel](../../gre-tunnel/docs/07-gre-tunnel.md)
