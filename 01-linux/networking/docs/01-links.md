# N01 · Identify the interface and its owner

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Start with iproute2 and ethtool on a console-connected lab machine. NIC [network interface controller] names vary between virtual machines and laptops. The administrative UP flag means enabled. LOWER_UP generally signals working carrier. An unplugged Ethernet port can be enabled and still have no link. A virtual link depends on its peer.

## Lab

```bash
ip -br link
ip -br address
ip -s link
ip route show default
ip route get 192.0.2.8
read -r -p 'Interface to inspect: ' NIC
ip -d link show dev "$NIC"
sudo ethtool -i "$NIC"
systemctl is-active NetworkManager systemd-networkd
```

## Read the result and recover

Record interface name, MAC [link-layer address], driver, MTU [maximum packet size], selected source address and next hop. A route lookup sends no traffic. Missing driver data on a virtual device need not indicate a fault. Check nmcli device status or networkctl status for the actual owner.

If Wi-Fi is wlo1 and enp4s0 reports NO-CARRIER, keep the working Wi-Fi route. Use a virtual segment for GNS3. Repeating the counters during a guest request distinguishes the path carrying bytes from an idle adapter.

## Reference

[Technical documentation](https://man7.org/linux/man-pages/man8/ip-link.8.html)

[Linux index](../../overview/docs/00-index.md) · [N02 · Address a private link and inspect neighbors](02-addresses.md)
