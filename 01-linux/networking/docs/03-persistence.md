# N03 · Persist a network and recover safely

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Changes made with ip are runtime settings. Netplan translates YAML into configuration for a renderer [service managing interfaces]. On Ubuntu inspect `sudo netplan get` and `networkctl` or nmcli. Cloud-init can regenerate settings on reboot. Back up the current files privately. Use a VM console and a spare Ethernet interface. Keep the management NIC out of the experiment.

Review `01-linux/networking/config/90-handbook.yaml`. Change ens8 to the dedicated guest-facing port in a private copy. It places 10.77.0.1 on the bridge and leaves the default route alone. Confirm the destination file and bridge name are unused.

## Lab

```bash
sudo install -m 600 "$HOME/90-handbook.yaml" /etc/netplan/90-handbook.yaml
sudo netplan generate
sudo netplan try --timeout 90
ip -br addr show br-lab
ip route show default
bridge link
```

## Read the result and recover

Confirm only after verifying management and bridge paths. Automatic rollback can be incomplete with virtual devices. Keep the console and original files. Restore the originals and run netplan generate and apply if needed. Check ownership again after reboot.

On a separate NetworkManager VM use a dedicated spare device. A profile persists after the active link goes down.

```bash
nmcli device status
sudo nmcli con add type bridge ifname br-lab con-name hb-br ipv4.method manual ipv4.addresses 10.77.0.1/24 ipv4.never-default yes ipv6.method disabled
sudo nmcli con add type ethernet ifname ens8 con-name hb-port master br-lab
sudo nmcli con up hb-br
sudo nmcli con up hb-port
nmcli -f NAME,DEVICE con show --active
```

Delete only hb-port and hb-br with nmcli con delete when finished. Restore the original spare-port profile. Choose one manager per link.

## Reference

[Technical documentation](https://netplan.readthedocs.io/en/stable/examples/)

[Linux index](../../overview/docs/00-index.md) · [N02 · Address a private link and inspect neighbors](02-addresses.md) · [N04 · Predict the next hop and return path](04-routes.md)
