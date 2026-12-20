# Linux

Linux administration from first login to production hardening.

## Guides

| # | Guide | Status |
|---|---|---|
| 01 | Basics — shell, files, package managers | planned |
| 02 | Users, groups and permissions | planned |
| 03 | [Storage, Filesystems and LVM](03-storage-and-lvm.md) | done |
| 04 | Networking — ip, nmcli, DNS, firewalld/ufw | planned |
| 05 | [systemd](05-systemd.md) | done |
| 06 | Security hardening — SSH, sudo, SELinux/AppArmor | planned |
| 07 | Troubleshooting — boot, disk, network, logs | planned |

## Files in this category

- `01-linux/configs/systemd/` — sample units (`myapp.service`, `myapp.slice`, `myapp-slice.service`, `10-eth0.network`)
- `01-linux/scripts/extend-lv.sh` — extend an LV and grow its filesystem
- `01-linux/scripts/shrink-lv-ext4.sh` — safe ext4 shrink order
- `01-linux/scripts/remove-pv-from-vg.sh` — `pvmove` → `vgreduce` → `pvremove`

## Related

- [Command Index](../99-reference/command-index.md)
- [Bash scripting](../11-scripting/00-index.md)
- [Ansible](../05-infrastructure-automation/02-configuration-management/00-index.md) for managing many hosts
