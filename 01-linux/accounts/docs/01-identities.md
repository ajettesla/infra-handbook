# Create accounts and test group access

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

A UID identifies a user. A GID identifies a group. The shell receives group membership at login. NSS [name service switch] selects account data sources, while PAM [login policy modules] handles authentication and account restrictions. On domain members SSSD can supply directory identities and cached information. Query getent before creating users so you do not shadow existing names.

Use a disposable local VM. Check `getent passwd labana`, `getent passwd labben`, `getent group labedit` and /srv/labedit first. Stop if any exist.

## Lab

```bash
sudo groupadd labedit
sudo useradd -m -s /bin/bash labana
sudo useradd -m -s /bin/bash labben
sudo usermod -aG labedit labana
sudo install -d -o root -g labedit -m 2770 /srv/labedit
sudo -u labana sh -c 'umask 007; printf "test\n" > /srv/labedit/file'
sudo -u labben cat /srv/labedit/file
id labana
sudo chage -l labana
sudo passwd -S labana
sudo journalctl --since '10 minutes ago' _COMM=sudo
```

## Read the result and recover

Expect a denial for labben. Add labben with `sudo usermod -aG labedit labben` and repeat through a new session. The new file inherits group labedit. A password lock alone cannot revoke SSH keys, active sessions or delegated access. For domain testing check `realm list`, `getent passwd USER@DOMAIN`, time and AD DNS before modifying PAM.

After the file lab, remove only the test file, empty directory and two test accounts with userdel, then remove the group. Review test homes before deleting any remaining files. Never practice removal on your own admin account.

## Reference

[Technical documentation](https://man7.org/linux/man-pages/man5/passwd.5.html)

[Linux index](../../overview/docs/00-index.md) · [Trace firmware, boot and recovery](../../boot/docs/01-startup.md) · [Predict access from paths, modes and ACLs](../../files/docs/01-permissions.md)
