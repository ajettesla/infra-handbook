# Collect Linux evidence across boots

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Kernel messages start in a ring buffer [bounded memory that overwrites older entries]. journald collects service output and metadata. rsyslog can filter and forward messages or write files. auditd records policy-selected kernel audit events. The same activity may therefore arrive several times at a central system.

## Lab

```bash
date -u
timedatectl status
journalctl --list-boots
journalctl --disk-usage
sudo journalctl -k -b -p warning -n 15
marker="handbook-$(date -u +%s)"
logger -t handbook "$marker"
journalctl -t handbook --since '5 minutes ago' -o json --no-pager | tail -1
sudo auditctl -s
sudo auditctl -l
```

## Read the result and recover

Find MESSAGE, _HOSTNAME, _BOOT_ID, _UID and the event timestamp. Compare /var/log/auth.log and /var/log/syslog on Ubuntu or /var/log/secure and /var/log/messages on RHEL when rsyslog is installed. Check /etc/rsyslog.d before expecting a file. Inspect /var/log/audit/audit.log if auditd is active. One audit operation can have several records sharing an audit serial.

For a bounded persistent journal pilot on an empty VM create /etc/systemd/journald.conf.d/90-handbook.conf containing `[Journal]`, `Storage=persistent`, `SystemMaxUse=256M` and `MaxRetentionSec=7day` on separate lines. Review free space and existing retention requirements first. Restart systemd-journald, run journalctl --flush and confirm the marker with -b -1 after reboot. Distinguish journal retention, logrotate for text files and auditd rotation settings. Remove the pilot file and restore the previous configuration without erasing evidence.

## Reference

[Technical documentation](https://www.freedesktop.org/software/systemd/man/latest/journalctl.html)

[Linux index](../../overview/docs/00-index.md) · [Protect administrative access and test a second session](../../security/docs/02-host.md) · [Match source evidence to the SIEM](02-collection.md)
