# N14 · Choose a route by source address

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Policy routing [choosing a routing table using packet attributes] can preserve the return path on a multi-homed host. Rules run in priority order, lower numbers first. Each selected table needs its own usable on-link route. Use an unused namespace and dummy links to model decisions without external traffic.

## Lab

```bash
sudo ip netns add hb-policy
n() { sudo ip -n hb-policy "$@"; }
n link add a type dummy
n link add b type dummy
n link set a up
n link set b up
n addr add 192.0.2.10/24 dev a
n addr add 198.51.100.10/24 dev b
n route add default via 192.0.2.1
n route add table 200 198.51.100.0/24 dev b scope link
n route add table 200 default via 198.51.100.1 dev b
n rule add priority 1200 from 198.51.100.10/32 table 200
n route get 203.0.113.8 from 198.51.100.10
n rule del priority 1200
n route get 203.0.113.8 from 198.51.100.10
sudo ip netns del hb-policy
```

## Read the result and recover

Expect b then a. This proves lookup, not delivery. On a routed testbed inspect reverse-path filtering [checking the route back to a packet's source] before assuming a firewall drop. Preserve anti-spoofing controls and fix routing where possible.

For failover use two real test uplinks, record gateway reachability and a downstream application probe, disconnect only the preferred lab path and compare route changes with timestamps. A backup metric alone cannot detect a failure beyond an active link. ECMP distributes flows across equal-cost paths. For dynamic routing compare FRRouting's learned table with the kernel table before and after withdrawing a private prefix.

## Reference

[Technical documentation](https://man7.org/linux/man-pages/man8/ip-rule.8.html)

[Linux index](../../overview/docs/00-index.md) · [N13 · Carry IP across an isolated GRE tunnel](13-tunnels.md) · [N15 · Find the first failing layer](15-diagnostics.md)
