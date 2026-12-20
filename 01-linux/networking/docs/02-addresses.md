# N02 · Address a private link and inspect neighbors

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

IPv4 /24 reserves 24 network bits. In 192.0.2.0/24, .0 is the network and .255 the broadcast address. A same-subnet packet resolves the destination with ARP. For another network it resolves the gateway. IPv6 uses Neighbor Discovery over ICMPv6 and typically a /64 per LAN. Link-local addresses need an interface scope.

Use root in an isolated VM. Confirm the namespace name is unused. These commands affect a private stack.

## Lab

```bash
sudo ip netns add hb-address
sudo ip -n hb-address link add demo type dummy
sudo ip -n hb-address link set demo up
sudo ip -n hb-address addr add 192.0.2.10/24 dev demo
sudo ip -n hb-address -6 addr add 2001:db8:77::10/64 dev demo
sudo ip -n hb-address route get 192.0.2.20
sudo ip -n hb-address -6 addr show dev demo
sudo ip -n hb-address neigh show
sudo ip netns del hb-address
```

## Read the result and recover

Expect a connected route with source .10. A dummy device has no remote peer. A successful lookup cannot prove connectivity. Compare with N05 after sending a real packet. IPv6 may briefly report tentative during duplicate address detection. A DHCP client obtains a timed lease, route and DNS options. Keep static gateway addresses outside the allocation pool.

## Reference

[Technical documentation](https://man7.org/linux/man-pages/man8/ip-address.8.html)

[Linux index](../../overview/docs/00-index.md) · [N01 · Identify the interface and its owner](01-links.md) · [N03 · Persist a network and recover safely](03-persistence.md)
