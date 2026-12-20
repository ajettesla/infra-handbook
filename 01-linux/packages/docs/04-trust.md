# Add and remove a scoped third-party source

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Use a throwaway VM and the two templates in `01-linux/packages/config/`. Their reserved host is intentionally unreachable. Substitute your authorized mirror, supported release, component, architecture, package and key location in a private working copy. Record existing candidates first. Download the public signing key over trusted HTTPS. Compare its full fingerprint with a separately authenticated publisher record. Stop if it differs. A short key ID alone is insufficient.

## Lab

```bash
gpg --show-keys --with-fingerprint "$HOME/lab-vendor.asc"
# Debian or Ubuntu, only after manual verification and checking names are unused
sudo install -d -m 0755 /etc/apt/keyrings
sudo install -m 0644 "$HOME/lab-vendor.asc" /etc/apt/keyrings/handbook.asc
sudo install -m 0644 "$HOME/handbook.sources" /etc/apt/sources.list.d/handbook.sources
sudo apt-get update
apt-cache policy "${LAB_PACKAGE:?set the approved package name}"
apt-get -s install "$LAB_PACKAGE"
```

## Read the result and recover

Signed-By limits which keys APT accepts for this source. Ensure the selected version comes from that URL. Install a reviewed version with `sudo apt-get install "$LAB_PACKAGE=$VERSION"` and compare policy, dpkg status and transaction logs. A compromised vendor can still publish other package names. Restrict the allowed package set through preferences and mirror controls.

On RPM systems install the verified key file at /etc/pki/rpm-gpg/handbook.asc and the reviewed .repo file at /etc/yum.repos.d/handbook.repo. Run `sudo dnf --disablerepo='*' --enablerepo=handbook makecache`, inspect `dnf info "$LAB_PACKAGE"` and preview the transaction. Verify both package and metadata signatures. RPM package keys can be trusted beyond a single source. Restrict inclusions and review key imports.

Remove test software before disabling the source. Remove only these newly created files, refresh metadata and compare candidates. Check for other consumers before retiring an imported RPM key. A source removal alone leaves installed code in place.

## Reference

[Technical documentation](https://documentation.ubuntu.com/security/software-integrity/archive-verification/)

[Linux index](../../overview/docs/00-index.md) · [Manage RHEL-family software with DNF and RPM](03-dnf.md) · [Build signed local APT and RPM repositories](05-offline.md)
