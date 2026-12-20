# N10 · Serve a lease with Kea DHCPv4

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Use a fresh Ubuntu VM isolated from every real broadcast domain. Ensure one intended DHCP server. Install kea-dhcp4-server with its lab adapter disconnected, then stop the service before editing. Give br-lab 10.77.0.1/24. Keep a backup of /etc/kea/kea-dhcp4.conf. The sample reserves .2 for the lab router and leases .100 through .150. Replace the example hardware address with the router's observed address or use static .2.

The client broadcasts Discover, receives an Offer, sends Request and receives ACK [confirmation]. At renewal it typically contacts the server directly before trying to rebind more broadly. The DNS option becomes useful after N12.

## Lab

```bash
f=01-linux/networking/config/kea-dhcp4.conf
sudo kea-dhcp4 -t "$f"
sudo cp -an /etc/kea/kea-dhcp4.conf /etc/kea/kea-dhcp4.conf.hb-backup
sudo cp "$f" /etc/kea/kea-dhcp4.conf
sudo systemctl restart kea-dhcp4-server
sudo journalctl -u kea-dhcp4-server -b -n 30
sudo ss -lunp | grep ':67 '
sudo timeout 40 tcpdump -ni br-lab -c 8 'udp port 67 or udp port 68'
```

## Read the result and recover

Verify the package account using `stat /etc/kea/kea-dhcp4.conf` before copying. Preserve the distribution's owner and group if different. During capture connect one private client set to automatic IPv4. Compare its IP, lease interval, gateway and DNS with /var/lib/kea/kea-leases4.csv. A failed config test must stop installation. If Discover arrives without an Offer, check interface binding, pool availability, service logs and input firewall.

Routers separate broadcasts. A relay forwards requests for a second subnet and requires a matching server subnet definition. DHCPv6 uses different identifiers and ports. IPv6 learns the default router through router advertisements. Stop the temporary server before reconnecting interfaces and restore the saved file and previous service state.

## Reference

[Technical documentation](https://ubuntu.com/server/docs/how-to/networking/install-isc-kea/)

[Linux index](../../overview/docs/00-index.md) · [N09 · Forward and translate only the lab networks](09-nat.md) · [N11 · Trace a DNS request from an application](11-resolver.md)
