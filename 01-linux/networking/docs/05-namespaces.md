# N05 · Connect two network namespaces

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

A network namespace [private network stack] owns its interfaces, addresses, routes and sockets. A veth pair acts like an Ethernet cable. Sending on one end delivers a frame to the other. Use a disposable VM with iproute2 and ping. Confirm neither namespace nor temporary host interface exists before starting.

## Lab

```bash
sudo ip netns add hb-left
sudo ip netns add hb-right
sudo ip -n hb-left link add left0 type veth peer name right0 netns hb-right
sudo ip -n hb-left link set lo up
sudo ip -n hb-right link set lo up
sudo ip -n hb-left addr add 192.0.2.10/24 dev left0
sudo ip -n hb-right addr add 192.0.2.20/24 dev right0
sudo ip -n hb-left link set left0 up
sudo ip -n hb-right link set right0 up
sudo ip netns exec hb-left ping -c 2 192.0.2.20
sudo ip -n hb-left neigh show
```

## Read the result and recover

Expect .20 and its peer MAC. Inspect the right interface counters. Change right0 to down, repeat a bounded ping, then restore it. Run a short capture on left0 in hb-left for ARP and ICMP while repeating the ping. Compare `ip -n hb-left route` with the host route table. No default route is needed here.

Close any capture sessions. Delete hb-left and hb-right with ip netns del. Deleting a namespace held open by a process can defer resource cleanup, so inspect ip netns pids first.

## Reference

[Technical documentation](https://man7.org/linux/man-pages/man7/network_namespaces.7.html)

[Linux index](../../overview/docs/00-index.md) · [N04 · Predict the next hop and return path](04-routes.md) · [N06 · Build and break a software bridge](06-bridges.md)
