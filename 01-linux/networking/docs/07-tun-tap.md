# N07 · Compare TUN, TAP and veth

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

A userspace program reads and writes packets through /dev/net/tun. A TUN device carries IP packets. A TAP device exchanges Ethernet frames and can participate in an Ethernet bridge. Veth instead joins two kernel interfaces. A GNS3 Cloud can connect an available host TAP to an emulator. It must run where that device exists.

## Lab

```bash
test -c /dev/net/tun
sudo ip netns add hb-tun
sudo ip netns exec hb-tun ip tuntap add dev tun0 mode tun
sudo ip netns exec hb-tun ip tuntap add dev tap0 mode tap
sudo ip -n hb-tun link set tun0 up
sudo ip -n hb-tun link set tap0 up
sudo ip -n hb-tun -d link show
sudo ip netns exec hb-tun ip tuntap show
sudo ip netns del hb-tun
```

## Read the result and recover

Use unused names. Expect a point-to-point, NOARP style interface for TUN and an Ethernet address for TAP. No carrier may be present until an application opens the device. An interface alone creates no remote endpoint. In a live lab check `sudo lsof /dev/net/tun`, correlate the process and inspect frames on the actual TAP. ARP belongs on Ethernet, including TAP. Persistent devices need removal after closing their owner. For a real guest connection follow N17.

## Reference

[Technical documentation](https://docs.kernel.org/networking/tuntap.html)

[Linux index](../../overview/docs/00-index.md) · [N06 · Build and break a software bridge](06-bridges.md) · [N08 · Compare VLANs, bonds and routing domains](08-links.md)
