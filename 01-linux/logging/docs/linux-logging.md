# Linux Logging

**Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Kernel messages start in a ring buffer [bounded memory that overwrites older entries]. journald collects service output and metadata. rsyslog can filter and forward messages or write files. auditd records policy-selected kernel audit events. The same activity may therefore arrive several times at a central system.

---

## Part 1: Collect Linux Evidence Across Boots

### Lab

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

### Read the Result and Recover

Find MESSAGE, _HOSTNAME, _BOOT_ID, _UID and the event timestamp. Compare /var/log/auth.log and /var/log/syslog on Ubuntu or /var/log/secure and /var/log/messages on RHEL when rsyslog is installed. Check /etc/rsyslog.d before expecting a file. Inspect /var/log/audit/audit.log if auditd is active. One audit operation can have several records sharing an audit serial.

For a bounded persistent journal pilot on an empty VM create /etc/systemd/journald.conf.d/90-handbook.conf containing `[Journal]`, `Storage=persistent`, `SystemMaxUse=256M` and `MaxRetentionSec=7day` on separate lines. Review free space and existing retention requirements first. Restart systemd-journald, run journalctl --flush and confirm the marker with -b -1 after reboot. Distinguish journal retention, logrotate for text files and auditd rotation settings. Remove the pilot file and restore the previous configuration without erasing evidence.

### Reference

[Technical documentation](https://www.freedesktop.org/software/systemd/man/latest/journalctl.html)

---

## Part 2: Match Source Evidence to the SIEM

### Lab

Choose a test host, one approved collection path and a unique harmless marker. A SIEM [security information and event management platform] may receive structured journal fields, rendered text or both. Check the collector's service identity, read access, checkpoint [saved reading position], filtering and destination before tuning detection rules.

```bash
tag="hb-$(date -u +%s)"
logger -p user.notice -t handbook "$tag"
journalctl -t handbook --since '3 minutes ago' -o short-iso-precise
sudo journalctl -u ssh -u sshd --since '10 minutes ago' -n 8
systemctl list-units --type=service | grep -Ei 'otel|bindplane|splunk|rsyslog'
```

### Read the Result and Recover

Find the exact marker in raw search at the destination. Compare source UTC, ingestion UTC, host and application. Record delay in seconds, parsed fields, copy count and route. A negative delay suggests a clock or parsing problem. A marker proves one route only.

| Controlled action | Evidence to compare |
|-------------------|---------------------|
| Authorized login, then sudo id | sshd account and source address, sudo invoking user, target and command |
| Run the test unit | Unit name, executable, result and boot ID |
| Install a lab package | APT or DNF history, package name, version and initiating user |
| Request a DHCP lease | Kea client ID, lease, address and interval |
| Resolve a private name | DNS query log when enabled, client, type and result |
| Reproduce the website denial | AVC serial, source domain, target type and access request |

If the source has a record and the SIEM does not, check file permissions, cursor, queue, export failures, parser and search window in order. Preserve a redacted original alongside the normalized event. Disable temporary query logging. Continue with [Bindplane, Splunk and YARA-L](../../../08-security/siem/docs/00-index.md).

### Reference

[Technical documentation](https://opentelemetry.io/docs/collector/troubleshooting/)

---

## Linux Index

[Linux index](../../overview/docs/00-index.md) · [Protect administrative access and test a second session](../../security/docs/02-host.md)