# SPAN — Switch Port Analyzer

> **Status:** imported · **Source:** Google Docs — "SPAN" · **Last tested:** — · **Applies to:** Cisco IOS switches (lab; IOU/IOL)
> **Files:** `03-networking/cisco-ios/span/config/`

## Goal

Mirror traffic from switch ports to a monitoring port with SPAN (port mirroring) for capture in Wireshark or an IDS. The lab also shows an EtherChannel between two switches and DHCP-based addressing for the capture host.

## Prerequisites

- Two routers (one acting as DHCP server for `192.168.1.0/24`, one DHCP client)
- Two switches (lab IOU1, IOU2) linked by an EtherChannel
- A PC connected to the SPAN destination port with DHCP

## Steps

### 1. Router 1 — DHCP server for the lab LAN

```ios
enable
configure terminal

interface FastEthernet0/0
 ip address 192.168.1.1 255.255.255.0
 no shutdown
exit
!
ip dhcp pool pool1
 network 192.168.1.0 255.255.255.0
 default-router 192.168.1.1
exit
```

### 2. Router 2 — DHCP client

```ios
enable
configure terminal

interface FastEthernet0/0
 ip address dhcp
 no shutdown
exit
```

### 3. IOU2 — EtherChannel toward IOU1 and SPAN session

```ios
enable
configure terminal

interface range Ethernet0/0-1
 channel-group 10 mode desirable
exit
!
monitor session 10 source interface Ethernet0/2 both
monitor session 10 source interface Ethernet0/3 both
exit
```

- `both` mirrors ingress and egress on the source port. The source notes you can use `ingress` instead to capture only traffic arriving from an edge device.
- To **add a destination** port (where your capture host is connected), use `monitor session 10 destination interface Ethernet0/X` (the source document omits the destination, which is required for a working session).

### 4. IOU1 — EtherChannel toward IOU2

```ios
enable
configure terminal

interface range Ethernet0/0-1
 channel-group 10 mode auto
exit
```

### 5. PC — get an address over DHCP

```text
ip dhcp
```

> The author notes: *"SPAN does not work on virtual switches to my knowledge."* On IOU/IOL the feature may be limited; verify on your platform before relying on it.

## Verify

```ios
show monitor session 10
show etherchannel summary
show interfaces status
```

- On the capture host, run Wireshark and confirm mirrored traffic arrives on the destination port.
- EtherChannel should show `SU` (in use) in `show etherchannel summary`.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| No traffic on destination port | Destination port not configured | Add `monitor session 10 destination interface Ethernet0/X` |
| Only one direction captured | Source port uses `ingress`/`egress` | Use `both` |
| SPAN command rejected | Platform/IOU limitation | Test on hardware or a supported switch image |
| EtherChannel not bundling | Mismatched modes | One side `desirable`, other `auto` (or both active/desirable) |

## References

- Cisco: [Catalyst Switched Port Analyzer (SPAN)](https://www.cisco.com/c/en/us/td/docs/switches/lan/catalyst9500/software/release/17-9/configuration_guide/int_hw/b_179_int_and_hw_cg/configuring_span.html)
- Related: [DHCP Snooping](../../dhcp-snooping/docs/06-dhcp-snooping.md), [SNMP](../../snmp/docs/03-snmp.md)
