# Manage Ubuntu and Debian with APT and dpkg

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

On Ubuntu inspect /etc/apt/sources.list and /etc/apt/sources.list.d/*.sources. A deb822 stanza groups Types, URIs, Suites, Components, Architectures and Signed-By. Use the host release codename. A security suite can be separate from ordinary updates. Metadata lives under /var/lib/apt/lists, downloaded archives under /var/cache/apt/archives and installed state under /var/lib/dpkg.

## Lab

```bash
dpkg --print-architecture
sudo apt-get update
apt-cache search '^tree$'
apt-cache policy tree
apt-cache depends tree
apt-get -s install tree
dpkg-query -W tree
# Continue only if absent on the fresh practice machine
sudo apt-get install tree
dpkg -L tree
dpkg -S /usr/bin/tree
sudo apt-mark hold tree
apt-mark showhold
sudo apt-mark unhold tree
apt-get -s install --only-upgrade tree
sudo tail /var/log/apt/history.log /var/log/dpkg.log
```

## Read the result and recover

Record the candidate and source URL before installing. Preferences under /etc/apt/preferences.d set priorities for matching package versions or origins. Preview pinning with apt-cache policy and a simulation. A hold can delay security fixes. Inspect apt-daily-upgrade.timer, /etc/apt/apt.conf.d and unattended-upgrades logs.

On failure, check the clock, key expiry, correct suite, proxy and signature errors. For a lock, identify the active package manager and let it finish. Review `dpkg --audit` and `apt-get -s -f install` before repairing an interrupted transaction. Never delete a lock during an update. If this lab installed tree, simulate removal, then `sudo apt-get remove tree`. Purge also removes managed configuration. Review autoremove separately.

## Reference

[Technical documentation](https://manpages.debian.org/stable/apt/sources.list.5.en.html)

[Linux index](../../overview/docs/00-index.md) · [Trace a package from source to running service](01-lifecycle.md) · [Manage RHEL-family software with DNF and RPM](03-dnf.md)
