# Trace firmware, boot and recovery

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Firmware selects a boot entry. Secure Boot checks trusted boot components. GRUB usually loads a kernel and initramfs [small early file system containing drivers and unlock tools]. This early environment discovers the real root volume and starts the installed init system. On these systems systemd runs as PID 1 and starts groups of units called targets.

## Lab

```bash
test -d /sys/firmware/efi && echo UEFI
cat /proc/cmdline
findmnt /
ps -p 1 -o pid,comm,args
systemctl get-default
systemd-analyze time
systemd-analyze critical-chain
systemctl --failed
journalctl --list-boots
sudo journalctl -b -1 -p warning --no-pager | tail -40
```

## Read the result and recover

Compare the critical chain [units that delayed reaching a target] with `systemd-analyze blame`. Slow parallel work may have no effect on login time. A missing previous boot often means volatile journal storage. Read current kernel messages with `journalctl -k -b`.

In a cloned VM use the console to boot a known-good installed kernel once. If the root volume is missing, compare its UUID with the boot entry and inspect storage drivers and encryption prompts. If boot reaches emergency mode after mounting root, check `findmnt --verify` and the failed mount unit. Restore the saved configuration from the console before rebooting. Keep recovery media until a second normal boot succeeds.

## Reference

[Technical documentation](https://www.freedesktop.org/software/systemd/man/latest/bootup.html)

[Linux index](../../overview/docs/00-index.md) · [Start from a clean Linux installation](../../basics/docs/01-first-login.md) · [Create accounts and test group access](../../accounts/docs/01-identities.md)
