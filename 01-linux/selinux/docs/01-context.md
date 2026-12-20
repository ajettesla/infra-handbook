# Read SELinux mode, domains and file labels

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

On RHEL-family systems check policy before assuming a denial comes from SELinux. Mandatory access control [policy enforced in addition to normal file permissions] compares the process domain [security type assigned to a process] with the target type and requested operation. A label usually contains user, role, type and level. Type is the main clue in this exercise.

## Lab

```bash
getenforce
sestatus
id -Z
ls -Zd /var/www /var/www/html /srv
ps -eZ | grep -E 'httpd|sshd'
matchpathcon /var/www/html/index.html
sudo semanage fcontext -l -C
sudo ausearch -m AVC,USER_AVC -ts recent -i
```

## Read the result and recover

Use an enforcing VM for the next lab. Enforcing applies policy and logs applicable denials. Permissive records would-be denials but allows policy violations. Disabled has no active SELinux enforcement. Returning from disabled may require a planned relabel and reboot. Do not change system mode for this exercise.

An AVC [access vector cache decision] includes scontext, tcontext, tclass and the requested permission, such as read or search. Compare the timestamp, PID, executable, path and permissive flag. If semanage is absent install policycoreutils-python-utils on a matching RHEL release. An empty search only describes the filter and retention window.

## Reference

[Technical documentation](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html-single/using_selinux/index)

[Linux index](../../overview/docs/00-index.md) · [Follow an access decision through the kernel](../../security/docs/01-access.md) · [Serve a custom path with a persistent label](02-labels.md)
