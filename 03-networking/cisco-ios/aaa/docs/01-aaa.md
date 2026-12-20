# AAA — TACACS+ and RADIUS

> Replace each angle-bracket credential locally. Generate unique lab values, match the two ends of each connection and keep the filled copy out of Git.

> **Status:** imported · **Source:** Google Docs — "AAA" · **Last tested:** — · **Applies to:** Cisco IOS / IOS-XE routers (lab topology)
> **Files:** `03-networking/cisco-ios/aaa/config/`

## Goal

Configure login and enable authentication on Cisco routers through a central AAA server — TACACS+ on one router and RADIUS on another — with the local database as fallback.

## Prerequisites

- Two routers in a lab (GNS3 / EVE-NG / CML) that can reach the AAA server
- A TACACS+ and a RADIUS server at `10.1.1.10`
- Shared key configured identically on routers and server (the lab uses `secret`)
- Routers already reachable on `10.1.1.0/24`

## Steps

### 1. Router 1 — TACACS+

Basic interface, local fallback user, and TACACS+ group:

```ios
enable
configure terminal

hostname R1
!
interface GigabitEthernet0/0/0
 ip address 10.1.1.2 255.255.255.0
 no shutdown
 exit
!
aaa new-model
username ajet secret <LAB_SECRET>
tacacs-server host 10.1.1.10 key <LAB_SECRET>
aaa authentication login default group tacacs+ local
aaa authentication enable default group tacacs+ local
exit
```

### 2. Router 2 — RADIUS

Same pattern, using the named RADIUS server syntax:

```ios
enable
configure terminal

hostname R2
!
interface GigabitEthernet0/0/0
 ip address 10.1.1.1 255.255.255.0
 no shutdown
 exit
!
aaa new-model
username ajet secret <LAB_SECRET>
radius server server1
 address ipv4 10.1.1.10
 key <LAB_SECRET>
exit
aaa authentication enable default group radius local
aaa authentication login default group radius local
exit
```

> **Note:** `tacacs-server host ... key ...` is legacy syntax; modern IOS-XE prefers the named form (`tacacs server NAME` / `address ipv4 ...` / `key ...`), like the RADIUS example above. Both are accepted on most current images.

## Verify

```ios
show aaa servers
show tacacs
show radius
```

- Log out and back in — the router should prompt for username/password and consult `10.1.1.10` first.
- Test explicitly (privileged EXEC):

```ios
test aaa group tacacs+ ajet <password> legacy
```

- Stop the AAA server and confirm the local user (`ajet`) still works thanks to the `local` fallback.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Login fails with AAA server up | Shared key mismatch | Make the router key identical to the server key |
| Server never sees requests | Routing/connectivity to `10.1.1.10` | `ping 10.1.1.10`, check interface/L2 path |
| Locked out after enabling AAA | Default login method has no fallback | Use console; `aaa authentication login default group tacacs+ local` |
| RADIUS timeouts | Wrong port/address in server object | Check `radius server server1` address/key, `show radius` |

## References

- Cisco: [AAA Configuration Guide](https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/sec_usr_aaa/configuration/15-mt/sec-usr-aaa-15-mt-book.html)
- Related: [NTP](../../ntp/docs/02-ntp.md), [SNMP](../../snmp/docs/03-snmp.md), [Device hardening index](../../docs/00-index.md)
