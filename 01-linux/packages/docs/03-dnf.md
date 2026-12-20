# Manage RHEL-family software with DNF and RPM

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Inspect the installed DNF major version. These examples target the RHEL DNF interface. Plugins, history support and version-lock commands vary in DNF5. Inspect /etc/dnf/dnf.conf and /etc/yum.repos.d/*.repo. A repo ID names a source. baseurl, mirrorlist or metalink locates content. enabled, priority, exclude and GPG checks affect selection.

## Lab

```bash
dnf --version
dnf repolist --enabled
dnf list --showduplicates tree
dnf repoquery --requires tree
rpm -q tree
sudo dnf install --assumeno tree
# Continue only on a lab VM where tree was absent
sudo dnf install tree
rpm -qi tree
rpm -ql tree
rpm -qf /usr/bin/tree
rpm -V tree
dnf history list
dnf history info last
dnf check-update tree
```

## Read the result and recover

Check-update can return 100 when updates exist. Review `dnf upgrade --assumeno tree`. With the distribution versionlock plugin check `dnf versionlock --help`, add a temporary lock with `sudo dnf versionlock add tree`, list it and remove it with `sudo dnf versionlock delete tree`. Use only a test package without an existing lock.

Inspect /var/log/dnf.log where available. On subscription-backed systems inspect enabled sources with subscription-manager. Avoid hand editing generated redhat.repo. Verify package archives with rpmkeys --checksig and a trusted key. History undo needs the earlier packages and cannot undo application data changes. Simulate removal with --assumeno, then remove only the newly installed package after reviewing dependencies.

## Reference

[Technical documentation](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/managing_software_with_the_dnf_tool/index)

[Linux index](../../overview/docs/00-index.md) · [Manage Ubuntu and Debian with APT and dpkg](02-apt.md) · [Add and remove a scoped third-party source](04-trust.md)
