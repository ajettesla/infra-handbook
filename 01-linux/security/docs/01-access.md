# Follow an access decision through the kernel

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Traditional access checks use user, groups, ownership, mode and ACLs [access control lists]. A process may have a specific capability such as permission to bind a low port. SELinux or AppArmor can restrict the same action further. A service can also run inside a systemd sandbox with its own view of the file system.

Use the test website in the SELinux lessons or choose another harmless public file and its real service account. On Ubuntu the Apache worker is often www-data. On RHEL it is commonly apache.

## Lab

```bash
id
namei -l /etc/hosts
getfacl /etc/hosts
getcap /usr/bin/ping
grep -E 'Cap(Eff|Bnd)|NoNewPrivs' /proc/$$/status
cat /sys/kernel/security/lsm
systemctl show sshd -p ProtectSystem -p PrivateTmp -p ReadWritePaths
```

## Read the result and recover

The effective service identity must traverse every parent directory. A successful `sudo -u apache test -r FILE` checks a useful subset of the conditions. It does not reproduce the service's SELinux context, mount namespace or application rules. Verify through a real application request. Check service logs before widening permissions. If a tool or unit is absent, identify its package or local name. Record the layer where access stopped and change only that layer.

## Reference

[Technical documentation](https://man7.org/linux/man-pages/man7/capabilities.7.html)

[Linux index](../../overview/docs/00-index.md) · [Read SELinux mode, domains and file labels](../../selinux/docs/01-context.md)
