# N13 · Carry IP across an isolated GRE tunnel

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Use two isolated Linux VMs with underlay [existing network] addresses 192.0.2.10 and 192.0.2.20 on the same private segment. Verify direct ping first. GRE wraps packets inside another IP packet. It provides no confidentiality. IP-in-IP carries IP inside IP. VXLAN carries Ethernet over UDP using a virtual network ID. WireGuard and IPsec add authenticated encryption when configured with trusted peers.

On A use the values below. On B exchange local and remote and set inside to 198.51.100.2/30. Never direct the outer peer's route through its own tunnel.

## Lab

```bash
localip=192.0.2.10
peer=192.0.2.20
inside=198.51.100.1/30
ip route get "$peer"
sudo ip tunnel add hbgre mode gre local "$localip" remote "$peer" ttl 32
sudo ip addr add "$inside" dev hbgre
sudo ip link set hbgre mtu 1400 up
ip -d link show hbgre
# On A after configuring B
ping -c 3 198.51.100.2
ip -s link show hbgre
```

## Read the result and recover

Capture the private transport with `tcpdump -ni UNDERLAY 'ip proto 47'` and the inner interface with `tcpdump -ni hbgre icmp`. Protocol 47 is an IP protocol number. A firewall rule for TCP port 47 addresses something else. Compare smaller and larger pings with the do-not-fragment option. Account for header overhead, especially across another VPN. Remove the tunnel on each VM with `sudo ip tunnel del hbgre`.

## Reference

[Technical documentation](https://man7.org/linux/man-pages/man8/ip-tunnel.8.html)

[Linux index](../../overview/docs/00-index.md) · [N12 · Build forward and reverse BIND zones](12-bind.md) · [N14 · Choose a route by source address](14-policy.md)
