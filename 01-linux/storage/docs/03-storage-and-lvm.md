# Storage, Filesystems and LVM

> **Status:** imported · **Source:** Google Docs — "storage" · **Last tested:** — · **Applies to:** Linux (Ubuntu/Debian examples)
> **Files:** `01-linux/storage/scripts/extend-lv.sh`, `01-linux/storage/scripts/shrink-lv-ext4.sh`, `01-linux/storage/scripts/remove-pv-from-vg.sh`

## Goal

Understand the difference between a filesystem, a partition table and a partition type, and be able to mount filesystems, check/resize them, and manage LVM volumes from the command line.

## Prerequisites

- Linux host with root/sudo
- Disks or loop devices to practice on (avoid testing on real data)
- `parted`, `e2fsprogs`, `xfsprogs`, `lvm2` packages

## Steps

### 1. Core concepts

**Filesystem** — the method the OS uses to organize and store data on a block device (ext4, XFS, NTFS, APFS, FAT32, exFAT). It provides file/directory structure, metadata, permissions, and space allocation.

**Partition table** — the data structure (in the first sector of the disk) describing partitions: start/end, size, type. Common formats: **MBR** (older; limits on disk size and partition count) and **GPT** (modern; larger disks, more partitions, GUID types).

**Partition type** — the classification of a partition inside the partition table: Linux filesystem, Windows NTFS, swap, recovery, LVM, etc. On MBR each type is a byte (e.g., `0x83` Linux, `0x07` NTFS); on GPT it is a type GUID.

### 2. Mounting with options

```bash
sudo mount -o nosuid,noexec,ro /dev/sda1 /mnt
```

Default mount options include `rw`, `suid`, `dev`, `exec`, `auto`, `nouser`, `async`. Tightening them (`nosuid`, `noexec`, `ro`) reduces risk on untrusted or removable volumes.

### 3. exFAT

Install support and mount with ownership/permission mapping:

```bash
sudo apt install exfat-fuse exfatprogs
sudo mount -o uid=$(id -u),gid=$(id -g),umask=0027 /dev/sda2 /mnt/partition2
```

### 4. Mount an FTP server (curlftpfs, Ubuntu only)

```bash
sudo mkdir -p /mnt/ftp
sudo curlftpfs 'ftp://user:password@server/path' /mnt/ftp
# with TLS and access for other users:
sudo curlftpfs -o ssl,allow_others 'ftp://user:password@server/path' /mnt/ftp
```

Avoid credentials on the command line by storing them in `/root/.netrc` (mode `700`):

```text
machine server.example.com
login user
password secret
```

```bash
sudo chmod 700 /root/.netrc
sudo curlftpfs -o ssl,allow_others 'ftp://server.example.com:21/' /mnt/ftp
```

Unmount:

```bash
sudo fusermount -u /mnt/ftp
```

Optional automount entry in `/etc/fstab` (on-demand):

```text
curlftpfs#user:password@server/ /mnt/ftp fuse noauto,allow_others,ssl,x-systemd.automount 0 0
```

> The source notes automount for FTP did not work reliably in their environment.

### 5. Check filesystems and disks

```bash
sudo apt install smartmontools
sudo smartctl -a /dev/sda        # SMART health
sudo fsck /dev/sda               # or: sudo fsck.ext4 /dev/sda1
```

- Run `fsck` on an **unmounted** filesystem.
- To force a check of the root filesystem at boot, add kernel parameter `fsck.mode=force`.
- Schedule periodic checks on ext filesystems:

```bash
sudo tune2fs -c 30 /dev/sdb
```

### 6. Resize filesystems

ext2/ext3/ext4 — grow after resizing the partition:

```bash
sudo resize2fs /dev/sda1
# or to a target size:
sudo resize2fs /dev/sda1 50G
```

XFS — grows to the underlying device size (cannot shrink):

```bash
sudo xfs_growfs /mnt/data
# or: sudo xfs_growfs /dev/sdb1
```

Partition changes (GPT + LVM type):

```bash
sudo parted /dev/sda
# inside parted:
# mklabel gpt
# mkpart primary 0% 100%
# set 1 lvm on
```

### 7. LVM workflow

Physical volumes → volume group → logical volumes:

```bash
sudo pvcreate /dev/sda1 /dev/sda2
sudo vgcreate v_group /dev/sda1 /dev/sda2
```

Extend the VG with another disk, move data off a disk before removing it, then remove it:

```bash
sudo pvcreate /dev/sdc1
sudo vgextend v_group /dev/sdc1
sudo pvmove -v /dev/sdc1          # move extents off sdc1 (verbose)
sudo vgreduce v_group /dev/sdc1
sudo pvremove /dev/sdc1
```

Extend a logical volume (and its filesystem):

```bash
sudo lvextend -L 20G --resizefs /dev/v_group/first
sudo lvextend -L +1G --resizefs /dev/v_group/second
```

Shrink an ext4 LV (data safety: back up first; unmount, check, shrink FS, then LV):

```bash
sudo umount /dev/v_group/first
sudo e2fsck -f /dev/v_group/first
sudo resize2fs /dev/v_group/first 15G
sudo lvreduce -L 15G /dev/v_group/first
```

Remove LVs / VGs / PVs:

```bash
sudo lvremove /dev/v_group/first
sudo vgremove v_group
sudo pvremove /dev/sdc1
```

> The source lists `resize2fs` before `e2fsck` when shrinking; running `e2fsck -f` **before** resizing is the safe order, as shown above.

## Verify

```bash
lsblk -f
df -h
sudo pvs && sudo vgs && sudo lvs
sudo mount | grep /mnt
```

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `mount: wrong fs type` | Missing filesystem driver (exFAT) | Install `exfatprogs`/`exfat-fuse` |
| `fsck` refuses to run | Filesystem mounted | Unmount first, or boot from rescue media for root |
| `resize2fs` size too small | Partition/LV not enlarged first | Grow partition/LV, then resize filesystem |
| XFS shrink fails | XFS cannot shrink | Back up, recreate filesystem at smaller size |
| `pvmove` fails | Not enough free extents in VG | Add a PV or free space first |

## References

- Arch Wiki: [LVM](https://wiki.archlinux.org/title/LVM), [fstab](https://wiki.archlinux.org/title/Fstab)
- man pages: `resize2fs(8)`, `xfs_growfs(8)`, `lvextend(8)`
- Related: [Linux section index](../../overview/docs/00-index.md)
