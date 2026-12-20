# QoS — Marking and Remarking

> **Status:** imported · **Source:** Google Docs — "QOS" · **Last tested:** — · **Applies to:** Cisco IOS / IOS-XE routers (lab topology)
> **Files:** `03-networking/cisco-ios/qos/config/`

## Goal

Classify traffic by protocol on an ingress router, mark it with DSCP values using a policy-map, then re-mark it back to IP precedence on a second router — showing how QoS markings travel across the network.

## Prerequisites

- Two routers connected via `GigabitEthernet0/0/0` (`1.1.1.0/24`)
- EIGRP (AS 100) between them
- A traffic source behind R1 (LAN `192.168.1.0/24`) generating voice (RTP), HTTP, and ICMP traffic

## Steps

### 1. Router 1 — classify, mark, and prioritize (egress)

```ios
enable
configure terminal

class-map match-any voice
 match protocol rtp
exit
class-map match-any http
 match protocol http
exit
class-map match-any icmp
 match protocol icmp
exit
!
policy-map mark
 class voice
  set ip dscp ef
  priority 56
 exit
 class http
  set ip dscp af31
  priority 50
 exit
 class icmp
  priority 25
  set ip dscp af11
 exit
exit
!
interface GigabitEthernet0/0/1
 ip address 192.168.1.1 255.255.255.0
 no shutdown
exit
!
ip dhcp pool pool1
 network 192.168.1.0 255.255.255.0
 dns-server 8.8.8.8
 default-router 192.168.1.1
exit
!
interface GigabitEthernet0/0/0
 ip address 1.1.1.1 255.255.255.0
 no shutdown
 service-policy output mark
exit
!
router eigrp 100
 network 0.0.0.0 0.0.0.0
 no auto-summary
exit
```

> `priority 56`, `priority 50`, `priority 25` in the source are lab values (NBAR-based classification in IOS). `priority` in a policy-map normally enforces a percentage/bandwidth for low-latency queuing; the DSCP marking is what matters for the next hop.

### 2. Router 2 — match DSCP and remark to IP precedence (ingress)

```ios
enable
configure terminal

class-map match-any voice
 match ip dscp ef
exit
class-map match-any http
 match ip dscp af31
exit
class-map match-any icmp
 match ip dscp af11
exit
!
policy-map remark
 class voice
  set precedence 5
 exit
 class http
  set precedence 1
 exit
 class icmp
  set precedence 0
 exit
exit
!
interface GigabitEthernet0/0/0
 ip address 1.1.1.2 255.255.255.0
 no shutdown
 service-policy input remark
exit
!
interface GigabitEthernet0/0/1
 ip address 8.8.8.1 255.255.255.0
 no shutdown
exit
```

DSCP-to-precedence mapping used: `ef` → precedence 5, `af31` → 1, `af11` → 0.

## Verify

```ios
show class-map
show policy-map
show policy-map interface GigabitEthernet0/0/0
```

- Generate HTTP/ICMP/RTP traffic from the R1 LAN and check packet counters increment per class.
- Capture with Wireshark on R1's egress or R2's ingress to confirm DSCP values (`EF`, `AF31`, `AF11`) and precedence after remarking.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| No packets matched | NBAR protocol not recognized / no traffic | Generate the traffic; verify with `show policy-map interface` |
| Policy not applied | Wrong interface/direction | `service-policy output mark` on R1, `input remark` on R2 |
| Route between routers missing | EIGRP misconfigured | Check `show ip eigrp neighbors`, `show ip route` |

## References

- Cisco: [Quality of Service Configuration Guide](https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/qos/configuration/15-mt/qos-15-mt-book.html)
- Related: [NAT](../../nat/docs/05-nat.md), [VPN section](../../../vpn/docs/00-index.md)
