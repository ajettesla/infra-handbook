# N09 · Forward and translate only the lab networks

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Use a dedicated disposable IPv4 gateway, separate management console and private uplink. The sample `01-linux/networking/config/handbook.nft` names br-lab and wlo1. Substitute the actual interfaces in a local copy at `$HOME/handbook.nft`. Examine existing routing and firewall ownership first. Avoid stacking this on an active UFW, firewalld, container or VPN ruleset without integrating the rules. Use a clean two-interface guest. Configure host input protection separately.

An incoming packet for this host reaches input. Routed traffic crosses forward. Postrouting changes the source address as traffic leaves. Masquerade [source translation using the egress interface address] lets replies return to the gateway. Connection tracking matches replies to the original private flow.

## Lab

```bash
ip route show
sudo nft list ruleset
old_forward=$(sysctl -n net.ipv4.ip_forward)
sudo nft -c -f "$HOME/handbook.nft"
# Apply only if the table does not already exist and the checks passed.
sudo nft -f "$HOME/handbook.nft"
sudo sysctl -w net.ipv4.ip_forward=1
sudo nft list table ip handbook
```

## Read the result and recover

Compare counters before and after a new connection. NAT rules normally see the first packet of a flow. Inspect `sudo conntrack -L` on the isolated test VM. Restrict local DHCP and DNS services using the input firewall on the private interface. The sample only handles IPv4 forwarding involving br-lab. Keep unrelated links and IPv6 out of this lab.

If the client reaches .1 but no permitted outside destination, check forwarding, the router's downstream route, translation and the upstream route separately. After testing restore `sudo sysctl -w "net.ipv4.ip_forward=$old_forward"` and remove only `sudo nft delete table ip handbook`. Changing forwarding can reset other IPv4 settings. Restore the VM snapshot if necessary.

## Reference

[Technical documentation](https://wiki.nftables.org/wiki-nftables/index.php/Performing_Network_Address_Translation_%28NAT%29)

[Linux index](../../overview/docs/00-index.md) · [N08 · Compare VLANs, bonds and routing domains](08-links.md) · [N10 · Serve a lease with Kea DHCPv4](10-dhcp.md)
