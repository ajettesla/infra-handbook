# Read and adjust an AppArmor profile

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

On Ubuntu AppArmor attaches a profile [rules for a particular program] that includes permitted paths and operations. Enforce can block an action. Complain is intended for observation of otherwise denied operations, although explicit deny rules can still apply. Keep enforcement enabled for normal services.

## Lab

```bash
sudo aa-status
sudo journalctl -k --since '30 minutes ago' | grep -i 'apparmor='
ls /etc/apparmor.d
grep -r 'include.*local/' /etc/apparmor.d/usr.sbin.* | head
```

## Read the result and recover

Use the actual profile named in the denial and compare operation, name, requested_mask and denied_mask. A service moved from one path to another can fail even with unchanged ownership. Compare that with SELinux, where a copied or moved file can carry an unexpected security type.

On a disposable lab service verify that its main profile explicitly includes the matching local file. Back up the local override. If the service genuinely needs to read one public test file, add only `/srv/hb-site/index.html r,` inside that local include. Check with `sudo apparmor_parser -Q -T /etc/apparmor.d/PROFILE` and reload the reviewed parent with `sudo apparmor_parser -r /etc/apparmor.d/PROFILE`. Repeat the request, inspect new denials and restore the prior override and reload. Never apply the sample to an unrelated binary.

## Reference

[Technical documentation](https://ubuntu.com/server/docs/apparmor/)

[Linux index](../../overview/docs/00-index.md) · [Investigate a denial from request to recovery](../../selinux/docs/04-denials.md) · [Protect administrative access and test a second session](../../security/docs/02-host.md)
