# Follow device discovery and test a kernel setting

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Hardware discovery exposes devices in sysfs. Modules supply drivers. Firmware can be loaded separately. udev receives events and applies naming or permission rules. A sysctl changes a kernel setting and a systemd unit can have its own resource limits. Capture a baseline before touching either.

## Lab

```bash
uname -r
lsmod | head
lspci -nnk | head -25
udevadm info -q property -p /sys/class/net/lo
sudo journalctl -b -k | grep -i firmware | tail
ulimit -Sn
systemctl show systemd-journald -p LimitNOFILE
old=$(sysctl -n kernel.printk_ratelimit)
sudo sysctl -w kernel.printk_ratelimit=6
sysctl kernel.printk_ratelimit
sudo sysctl -w "kernel.printk_ratelimit=$old"
```

## Read the result and recover

Use only a quiet disposable VM because rate limiting can affect diagnostics. Confirm the original value returns. For a persistence test create a previously unused /etc/sysctl.d/90-handbook.conf with one reviewed setting, use `sudo sysctl -p /etc/sysctl.d/90-handbook.conf` and compare after reboot. Remove the test file and restore the recorded value. Another file may override it during boot.

Before a kernel update check available boot space, module support and console recovery. Keep the known-good kernel until devices, networking and the log collector have passed a reboot test.

## Reference

[Technical documentation](https://docs.kernel.org/admin-guide/sysctl/index.html)

[Linux index](../../overview/docs/00-index.md) · [Plan storage growth and prove a restore](../../storage/docs/04-recovery.md)
