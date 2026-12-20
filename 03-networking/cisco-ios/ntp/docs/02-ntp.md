# NTP — Time Synchronization

> **Status:** imported · **Source:** Google Docs — "NTP" · **Last tested:** — · **Applies to:** Cisco IOS / IOS-XE routers (lab topology)
> **Files:** `03-networking/cisco-ios/ntp/config/`

## Goal

Build a simple NTP hierarchy: one router acts as the authoritative time source (loopback-based master), and two downstream routers synchronize to it over EIGRP-routed serial links.

## Prerequisites

- Three routers (R1, R2, R3) connected in a line: R1 ↔ R2 ↔ R3
- EIGRP (AS 10) providing reachability between loopbacks
- Loopback interfaces as stable NTP sources

## Steps

### 1. Router 3 — NTP master

```ios
enable
configure terminal

interface Serial2/0
 ip address 192.168.4.2 255.255.255.0
 no shutdown
exit
!
interface Loopback0
 ip address 3.3.3.3 255.255.255.255
 no shutdown
exit
!
ntp master 10
ntp source Loopback0
clock timezone CEST 1
clock summer-time sweden_summer recurring last Sun Mar 02:00 last Sun Oct 03:00
exit
```

Set the initial clock from privileged EXEC (not config mode):

```ios
clock set 11:51:00 18 Jun 2024
```

### 2. Router 2 — NTP client (and transit)

```ios
enable
configure terminal

interface Serial2/0
 ip address 192.168.3.1 255.255.255.0
 no shutdown
exit
!
interface Serial2/1
 ip address 192.168.4.1 255.255.255.0
 no shutdown
exit
!
interface Loopback0
 ip address 2.2.2.2 255.255.255.255
 no shutdown
exit
!
ntp server 3.3.3.3
!
router eigrp 10
 network 0.0.0.0 0.0.0.0
 no auto-summary
exit
```

### 3. Router 1 — NTP client

```ios
enable
configure terminal

interface Serial2/0
 ip address 192.168.3.2 255.255.255.0
 no shutdown
exit
!
interface Loopback0
 ip address 1.1.1.1 255.255.255.255
 no shutdown
exit
!
ntp server 3.3.3.3
exit
```

> **Note:** R1 needs a route to `3.3.3.3` (via EIGRP). If EIGRP is not enabled on R1, add it or configure a static route through R2 (`192.168.3.1`).

## Verify

```ios
show ntp status
show ntp associations
show clock
```

- R3 should report `stratum 10` (or lower when synced) and be the reference.
- R1 and R2 should show `*` next to `3.3.3.3` in `show ntp associations`, and `Clock is synchronized`.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Associations stuck at stratum 16 | No route to `3.3.3.3` | Check EIGRP neighbor and routing table |
| `show ntp status` says unsynchronized | Time difference too large or no reachability | Verify with `ping 3.3.3.3 source Loopback0` |
| Wrong local time / timezone | Timezone or clock not set | `clock timezone` and `clock set` (privileged EXEC) |
| NTP server uses wrong source IP | `ntp source` not set | Add `ntp source Loopback0` |

## References

- Cisco: [Basic System Management — NTP](https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/sys-mgmt-basic/configuration/15-mt/sys-mgmt-basic-15-mt-book.html)
- Related: [AAA](../../aaa/docs/01-aaa.md), [SNMP](../../snmp/docs/03-snmp.md)
