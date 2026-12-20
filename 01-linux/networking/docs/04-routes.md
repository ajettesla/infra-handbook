# N04 · Predict the next hop and return path

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

The kernel consults routing rules and looks for the longest matching prefix in a selected table. Among otherwise equivalent routes a lower metric generally wins. A connected subnet reaches peers directly. A host route matches one address. The default route matches remaining destinations. Forwarding must be allowed on each router and the return path must exist too.

Use the private bridge from N03. Confirm the route does not overlap a real VPN. The intended router has 10.77.0.2 upstream and 10.78.0.1 downstream.

## Lab

```bash
ip route show table main
ip rule show
ip route get 10.78.0.25
sudo ip route add 10.78.0.0/24 via 10.77.0.2 dev br-lab metric 50
ip route get 10.78.0.25 from 10.77.0.1
ip route get 10.77.0.2
ip neigh show dev br-lab
```

## Read the result and recover

The downstream lookup should use .2. The gateway itself must be on-link. An invalid nexthop error points to a wrong prefix, missing interface address or down link. Compare the router's return route toward 10.77.0.1. If both interfaces see requests but no replies, trace from the destination back. Use `sudo ip route del 10.78.0.0/24 via 10.77.0.2 dev br-lab metric 50` after the project. Do not replace the laptop's default route.

## Reference

[Technical documentation](https://man7.org/linux/man-pages/man8/ip-route.8.html)

[Linux index](../../overview/docs/00-index.md) · [N03 · Persist a network and recover safely](03-persistence.md) · [N05 · Connect two network namespaces](05-namespaces.md)
