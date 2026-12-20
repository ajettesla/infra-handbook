# DHCP Snooping

> **Status:** imported · **Source:** Google Docs — "Configuring DHCP snooping" · **Last tested:** — · **Applies to:** Cisco IOS / IOS-XE switches and routers (lab topology)
> **Files:** `03-networking/cisco-ios/dhcp-snooping/config/`

## Goal

Enable DHCP snooping on a switch so only trusted DHCP offers from the router (uplink) are accepted, protecting clients from rogue DHCP servers.

## Prerequisites

- A router acting as default gateway/DHCP server on `192.168.1.0/24`
- A switch with the uplink to the router on `FastEthernet0/2`
- DHCP clients connected to untrusted access ports

## Steps

### 1. Gateway router

```ios
enable
configure terminal

interface GigabitEthernet0/0/0
 ip address 192.168.1.1 255.255.255.0
 no shutdown
exit
```

### 2. Switch — enable snooping on VLAN 1 and trust the uplink

```ios
enable
configure terminal

interface Vlan1
 ip address 192.168.1.2 255.255.255.0
 no shutdown
exit
!
ip dhcp snooping
ip dhcp snooping vlan 1
no ip dhcp snooping information option
!
interface FastEthernet0/2
 ip dhcp snooping trust
exit
```

Why `no ip dhcp snooping information option`: without it the switch inserts Option 82, and a router that does not understand Option 82 may drop the DHCP requests. On the lab router this option is disabled.

## Verify

```ios
show ip dhcp snooping
show ip dhcp snooping binding
show ip dhcp snooping statistics
```

- Connected clients should obtain addresses via the trusted uplink.
- The binding table should list client MAC/IP/port entries.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Clients get no IP | Uplink not trusted | `ip dhcp snooping trust` on the port toward the router |
| Router drops DHCP packets | Option 82 present | `no ip dhcp snooping information option` |
| No snooping at all | Enabled on wrong VLAN or globally missing | Check `show ip dhcp snooping`, VLAN list |
| Binding table empty | Clients haven't renewed | `ipconfig /release && ipconfig /renew` (or `dhclient -r -v`) |

## References

- Cisco: [DHCP Snooping Configuration Guide](https://www.cisco.com/c/en/us/td/docs/switches/lan/catalyst4500/12-2/54sg/configuration/guide/swdhcp82.html)
- Related: [SNMP](../../snmp/docs/03-snmp.md), [SPAN](../../span/docs/10-span.md)
