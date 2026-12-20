# Plan storage growth and prove a restore

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Follow [storage and LVM](03-storage-and-lvm.md) first. Trace the disk, GPT partition, optional RAID [multiple disks providing redundancy or speed], optional encryption, physical volume, volume group, logical volume, file system and mount. Actual order varies. Compare thin-pool data and metadata space with the free space shown inside the file system.

## Lab

```bash
lsblk -o NAME,SIZE,TYPE,FSTYPE,UUID,MOUNTPOINTS
findmnt --verify
cat /proc/mdstat
sudo lvs -a -o lv_name,vg_name,lv_size,data_percent,metadata_percent
swapon --show
d=$(mktemp -d)
mkdir "$d/src" "$d/restored"
printf 'restore me\n' > "$d/src/test"
tar -C "$d/src" -cf "$d/copy.tar" test
tar -C "$d/restored" -xf "$d/copy.tar"
cmp "$d/src/test" "$d/restored/test"
```

## Read the result and recover

A silent cmp with status 0 proves byte equality. Repeat on independent storage and verify ownership, ACLs, extended attributes and application recovery. Snapshots share failure risks with their origin and can fill. Monitor both. For a disposable LV with free extents, extend the LV and grow its file system using the earlier lab. XFS grows while mounted and has no supported in-place shrink. Shrink ext4 only offline after integrity and backup checks.

Use UUIDs in /etc/fstab, test a single mount first and verify at reboot. Network mounts such as NFS and SMB depend on DNS, remote permissions and network readiness. Protect SMB credential files. Check quotas when a user cannot write despite free space. Restore the old fstab and remove only the practice archive and files.

## Reference

[Technical documentation](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html-single/managing_file_systems/index)

[Linux index](../../overview/docs/00-index.md) · [Run a locked report on a schedule](../../automation/docs/01-timers.md) · [Follow device discovery and test a kernel setting](../../kernel/docs/01-devices.md)
