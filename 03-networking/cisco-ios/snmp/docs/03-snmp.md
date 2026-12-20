# SNMPv2c Communities

> Replace each angle-bracket credential locally. Generate unique lab values, match the two ends of each connection and keep the filled copy out of Git.

> **Status:** imported · **Source:** Google Docs — "SNMP" · **Last tested:** — · **Applies to:** Cisco IOS / IOS-XE routers and switches (lab topology)
> **Files:** `03-networking/cisco-ios/snmp/config/`

## Goal

Enable read-only and read-write SNMP access on two routers and a switch so a management station can poll and configure them.

## Prerequisites

- Two routers (R0, R1) and one switch (S0) on `192.168.1.0/24` with management IPs
- A network management station (SNMP walk tool / NMS) on the same subnet

## Steps

### 1. Router 0

```ios
enable
configure terminal

hostname R0
!
interface GigabitEthernet0/0/0
 ip address 192.168.1.1 255.255.255.0
 no shutdown
exit
!
snmp-server community <LAB_COMMUNITY_RO> ro
snmp-server community <LAB_COMMUNITY_RW> rw
```

### 2. Router 1

```ios
enable
configure terminal

hostname R1
!
interface GigabitEthernet0/0/0
 ip address 192.168.1.2 255.255.255.0
 no shutdown
exit
!
snmp-server community <LAB_COMMUNITY_RO> ro
snmp-server community <LAB_COMMUNITY_RW> rw
```

### 3. Switch 0 (management SVI)

```ios
enable
configure terminal

hostname S0
!
interface Vlan1
 ip address 192.168.1.3 255.255.255.0
 no shutdown
exit
!
snmp-server community <LAB_COMMUNITY_RO> ro
snmp-server community <LAB_COMMUNITY_RW> rw
```

> **Security note:** `public` / `private` are defaults that scanners try first, and SNMPv2c sends communities in clear text. In production migrate to **SNMPv3** (`snmp-server group` / `user`) or at minimum restrict with an ACL (`snmp-server community <LAB_COMMUNITY_RO> ro 10`) — see [Security](../../../../08-security/overview/docs/00-index.md).

## Verify

```ios
show snmp
show snmp community
```

From a management host:

```bash
snmpwalk -v2c -c <LAB_COMMUNITY_RO> 192.168.1.1 system
snmpwalk -v2c -c <LAB_COMMUNITY_RO> 192.168.1.3 system
```

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Walk times out | ACL, wrong community, routing | Check `show snmp`, community string, management reachability |
| Switch not answering | SVI down / VLAN mismatch | `show ip interface brief`, `show interfaces vlan 1` |
| Write operations fail | Using `ro` community | Use the `rw` community or SNMPv3 with write view |

## References

- Cisco: [SNMP Configuration Guide](https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/snmp/configuration/15-mt/snmp-15-mt-book.html)
- Related: [NTP](../../ntp/docs/02-ntp.md), [AAA](../../aaa/docs/01-aaa.md)
