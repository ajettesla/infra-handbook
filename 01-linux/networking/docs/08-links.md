# N08 · Compare VLANs, bonds and routing domains

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

A VLAN adds a tag to distinguish networks on one physical link. A bond groups interfaces for redundancy or throughput. Active-backup can tolerate one port failure. LACP negotiates an aggregate with a cooperating switch. A VRF [virtual routing and forwarding instance] selects a different routing table while sharing the same network namespace.

## Lab

```bash
sudo ip netns add hb-links
sudo ip -n hb-links link add trunk type dummy
sudo ip -n hb-links link set trunk up
sudo ip -n hb-links link add link trunk name trunk.77 type vlan id 77
sudo ip -n hb-links link add blue type vrf table 1077
sudo ip -n hb-links link set blue up
sudo ip -n hb-links link set trunk.77 master blue
sudo ip -n hb-links link set trunk.77 up
sudo ip -n hb-links addr add 10.77.0.1/24 dev trunk.77
sudo ip -n hb-links route show table 1077
sudo ip -n hb-links -d link show trunk.77
sudo ip netns del hb-links
```

## Read the result and recover

Expect VLAN ID 77 and the connected route inside table 1077. A missing kernel module can cause Operation not supported. A dummy parent only demonstrates configuration. Use two test ports and `ip link add bond0 type bond mode active-backup` in an isolated clone, attach each using `ip link set PORT master bond0` and inspect /proc/net/bonding/bond0 during a link failure.

Macvlan gives endpoints distinct MACs and often requires a separate host path. Ipvlan shares the parent MAC and distinguishes endpoints by IP. Choose based on switch filtering and whether the host must communicate with the guest.

## Reference

[Technical documentation](https://man7.org/linux/man-pages/man8/ip-link.8.html)

[Linux index](../../overview/docs/00-index.md) · [N07 · Compare TUN, TAP and veth](07-tun-tap.md) · [N09 · Forward and translate only the lab networks](09-nat.md)
