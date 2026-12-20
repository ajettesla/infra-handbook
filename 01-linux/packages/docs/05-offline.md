# Build signed local APT and RPM repositories

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Use clean staging machines matching the target OS, architecture and enabled repositories. Choose a lab signing identity in a restricted signing environment. Transfer only its verified public key to clients. Keep separate Debian and RPM trees. Install apt-utils and GnuPG on the Debian builder. Use an empty directory and the previously selected package.

## Lab

```bash
mkdir -p "$HOME/offline-deb"
cd "$HOME/offline-deb"
sudo apt-get --download-only install "${LAB_PACKAGE:?}"
cp /var/cache/apt/archives/*.deb .
apt-ftparchive packages . > Packages
gzip -k Packages
apt-ftparchive release . > Release
gpg --local-user "${SIGNER:?}" --clearsign --output InRelease Release
sha256sum ./*.deb Packages Packages.gz Release InRelease > SHA256SUMS
```

## Read the result and recover

Begin with an empty archive cache and an absent target package. Already installed dependencies may be omitted. Test on a second clean VM. Verify the authenticated checksum list and mount the bundle read-only at /srv/offline-deb. Use a single APT entry `deb [signed-by=/etc/apt/keyrings/handbook.asc] file:/srv/offline-deb ./`. The flat layout uses ./ and no component. Disable public sources only in the isolated clone. Refresh, inspect candidate and install the exact version.

On a RHEL-family builder install the download plugin and createrepo_c. In a fresh directory run the following.

```bash
dnf download --resolve --alldeps --destdir . "$LAB_PACKAGE"
rpmkeys --checksig ./*.rpm
createrepo_c .
gpg --local-user "$SIGNER" --armor --detach-sign repodata/repomd.xml
sha256sum ./*.rpm repodata/* > SHA256SUMS
```

Set baseurl to file:///srv/offline-rpm in the example .repo. Preserve vendor package signatures and trust the independently verified repository signer for metadata. Review key prompts separately. Use only that repo for the test. For HTTPS install the internal CA through the OS trust store and verify the server name. Rebuild metadata and sign each update, retain the previous complete snapshot, and restore original source files after testing.

## Reference

[Technical documentation](https://manpages.debian.org/stable/apt-utils/apt-ftparchive.1.en.html)

[Linux index](../../overview/docs/00-index.md) · [Add and remove a scoped third-party source](04-trust.md) · [Compare package ownership and isolation](06-ecosystems.md)
