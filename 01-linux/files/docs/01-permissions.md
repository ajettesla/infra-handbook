# Predict access from paths, modes and ACLs

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Use the two test accounts and shared directory from [the account exercise](../../accounts/docs/01-identities.md) after both users join. Directory execute permits traversal, write permits changing entries and read permits listing names. The setgid bit on a directory supplies a shared group. A sticky directory limits which users can remove each other's files. A umask subtracts requested permissions at creation.

## Lab

```bash
namei -l /srv/labedit/file
stat /srv/labedit/file
getfacl /srv/labedit/file
sudo -u labana ln /srv/labedit/file /srv/labedit/other
ls -li /srv/labedit/{file,other}
sudo -u labana setfacl -m u:labben:--- /srv/labedit/file
sudo -u labben cat /srv/labedit/other
sudo -u labana setfacl -x u:labben /srv/labedit/file
sudo -u labana unlink /srv/labedit/other
```

## Read the result and recover

Install the distribution's acl package if needed. Both hard links refer to one inode [file identity and metadata], so the named ACL [access list] applies through either path. A symbolic link instead holds a path. Check the ACL mask for effective rights. Existing group access should return after the named entry is removed.

Inspect extended attributes with `getfattr -d`, capabilities with `getcap` and SELinux labels with `ls -Z`. A copied file can lose these attributes. Preview transfers with `rsync -aHAXn --itemize-changes SOURCE/ DEST/`, verify destination support and compare hashes before removing any original.

## Reference

[Technical documentation](https://man7.org/linux/man-pages/man5/acl.5.html)

[Linux index](../../overview/docs/00-index.md) · [Create accounts and test group access](../../accounts/docs/01-identities.md) · [Follow processes, threads and open files](../../processes/docs/01-processes.md)
