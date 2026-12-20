# Investigate a denial from request to recovery

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Use the first request in [the custom path lab](02-labels.md) before applying the fix. Capture one timestamp and request. A generic access error may occur before SELinux sees the operation. Read both the application's error and the kernel audit record.

## Lab

```bash
date --iso-8601=seconds
curl -sS -o /dev/null -w '%{http_code}\n' http://127.0.0.1/handbook/
sudo journalctl -u httpd --since '3 minutes ago'
sudo tail -20 /var/log/httpd/error_log
namei -l /srv/hb-site/index.html
sudo ausearch -m AVC,USER_AVC -ts recent -i
sudo restorecon -nRv /srv/hb-site
sudo semanage fcontext -l -C
```

## Read the result and recover

The dry run compares actual labels against current policy. It can report no changes while an application still needs a new mapping. Match the audit serial with its related SYSCALL and PATH records using `ausearch -a SERIAL -i`. Record source domain, target type, object class and operation.

| Evidence | Narrow next step |
|---|---|
| No matching AVC and directory traversal fails | Correct owner or ACL and repeat |
| Service opens the wrong path | Repair application configuration |
| Current type differs from expected type | Preview restorecon on that path |
| Custom document root lacks a rule | Add the supported read-only type for that subtree |
| name_bind or name_connect denied | Check port assignment and supported service booleans |

Repeat one request and prove both application success and the absence of a new matching denial. Retain before and after records. Avoid broad generated allow policies and disabling enforcement. Revert using the original lab's ownership record.

## Reference

[Technical documentation](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html-single/using_selinux/index)

[Linux index](../../overview/docs/00-index.md) · [Review ports, booleans and container labels](03-policy.md) · [Read and adjust an AppArmor profile](../../apparmor/docs/01-profiles.md)
