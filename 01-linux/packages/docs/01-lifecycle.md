# Trace a package from source to running service

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

A repository supplies signed metadata [descriptions of available packages] and downloadable archives. The local package database records installed versions and files. APT and DNF solve dependencies. dpkg and RPM query or manipulate individual packages. A service manager separately controls what actually runs. Identify which distribution owns the machine first.

## Lab

```bash
cat /etc/os-release
if command -v apt-cache >/dev/null; then
  apt-cache policy openssh-server
  dpkg-query -W openssh-server
  dpkg-query -S /usr/sbin/sshd
  systemctl is-active ssh.service
elif command -v dnf >/dev/null; then
  dnf info openssh-server
  rpm -q openssh-server
  rpm -qf /usr/sbin/sshd
  systemctl is-active sshd.service
fi
ss -lnt
```

## Read the result and recover

Compare the installed version, available candidate, package owner, service state and listening socket. A minimal image may have none of the server components. An Ubuntu host can use socket activation. Inspect `systemctl list-sockets`. Never install a network service just to resolve an inventory gap. Refreshing package metadata changes the available list. It cannot prove that installed processes use the latest libraries. Check update and restart advisories separately.

## Reference

[Technical documentation](https://ubuntu.com/server/docs/how-to/software/package-management/)

[Linux index](../../overview/docs/00-index.md) · [Manage Ubuntu and Debian with APT and dpkg](02-apt.md)
