# Start from a clean Linux installation

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Choose a supported Ubuntu Server or RHEL-family installer that matches the CPU. Verify the image against the publisher's signed checksums. In a new virtual machine choose UEFI [firmware that starts the operating system], one empty system disk, a non-root administrator, time synchronization and a private management network. Inspect the disk summary before accepting automatic partitioning. A simple partition is easy to inspect. LVM [logical volume management] lets you allocate space across a storage pool. Add a second blank disk later for storage labs.

## Lab

```bash
cat /etc/os-release
uname -mrv
id
ps -p $$ -o comm=
pwd
ls -ld /etc /run /var/log /usr /home /proc /sys
d=$(mktemp -d)
printf '%s\n' "two words" 'three' > "$d/list"
wc -w < "$d/list"
sort "$d/list" | head -1
type cd
man 1 ls
```

## Read the result and recover

The distribution release and running kernel answer different questions. /etc stores persistent host settings, /run usually resets on boot, /var holds changing data, and /proc and /sys expose kernel state. /usr holds installed tools. The redirected input produces a count of three words. Quotes keep a phrase together as one argument. A pipe passes standard output only. Inspect `echo "$?"` immediately after a failure. Compare `ls /absent 2>"$d/error"` with the saved error text. Remove only those two files and the empty practice directory.

## Reference

[Technical documentation](https://man7.org/linux/man-pages/man7/hier.7.html)

[Linux index](../../overview/docs/00-index.md) · [Trace firmware, boot and recovery](../../boot/docs/01-startup.md)
