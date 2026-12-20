# Match source evidence to the SIEM

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Choose a test host, one approved collection path and a unique harmless marker. A SIEM [security information and event management platform] may receive structured journal fields, rendered text or both. Check the collector's service identity, read access, checkpoint [saved reading position], filtering and destination before tuning detection rules.

## Lab

```bash
tag="hb-$(date -u +%s)"
logger -p user.notice -t handbook "$tag"
journalctl -t handbook --since '3 minutes ago' -o short-iso-precise
sudo journalctl -u ssh -u sshd --since '10 minutes ago' -n 8
systemctl list-units --type=service | grep -Ei 'otel|bindplane|splunk|rsyslog'
```

## Read the result and recover

Find the exact marker in raw search at the destination. Compare source UTC, ingestion UTC, host and application. Record delay in seconds, parsed fields, copy count and route. A negative delay suggests a clock or parsing problem. A marker proves one route only.

| Controlled action | Evidence to compare |
|---|---|
| Authorized login, then sudo id | sshd account and source address, sudo invoking user, target and command |
| Run the test unit | Unit name, executable, result and boot ID |
| Install a lab package | APT or DNF history, package name, version and initiating user |
| Request a DHCP lease | Kea client ID, lease, address and interval |
| Resolve a private name | DNS query log when enabled, client, type and result |
| Reproduce the website denial | AVC serial, source domain, target type and access request |

If the source has a record and the SIEM does not, check file permissions, cursor, queue, export failures, parser and search window in order. Preserve a redacted original alongside the normalized event. Disable temporary query logging. Continue with [Bindplane, Splunk and YARA-L](../../../08-security/siem/docs/00-index.md).

## Reference

[Technical documentation](https://opentelemetry.io/docs/collector/troubleshooting/)

[Linux index](../../overview/docs/00-index.md) · [Collect Linux evidence across boots](01-journal.md)
