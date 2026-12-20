# N06 · Build and break a software bridge

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

A bridge forwards Ethernet frames by learning source MAC addresses on member ports. Unknown destinations are flooded to eligible ports. The FDB [forwarding database] remembers where each learned MAC was seen. STP [spanning tree protocol] helps avoid switching loops. A bridge can switch traffic without an IP address. A host that also routes normally owns its IP on the bridge.

## Lab

```bash
cat 01-linux/networking/scripts/bridge-lab.sh
ip netns list
sudo bash 01-linux/networking/scripts/bridge-lab.sh
ip netns list
```

## Read the result and recover

The script creates a third namespace for the switch, adds br0, attaches two veth ports, shows the learned entries, disconnects p2 and restores it. The middle failed ping is expected. Verify success before and after that failure and that no new namespaces remain. A permission error can mean missing network capabilities or restricted mounts in a container. Use a full VM.

For VLAN filtering [limiting ports to selected virtual LANs], first inspect `bridge vlan show` in the switch namespace. An access port assigns an untagged frame to its PVID. A trunk carries tagged frames for multiple VLANs. Compare identical and different PVIDs on two isolated ports. Never attach the exercise bridge to the production LAN.

## Reference

[Technical documentation](https://docs.kernel.org/networking/bridge.html)

[Linux index](../../overview/docs/00-index.md) · [N05 · Connect two network namespaces](05-namespaces.md) · [N07 · Compare TUN, TAP and veth](07-tun-tap.md)
