# Review ports, booleans and container labels

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

A domain transition changes the security context when a labeled executable starts under an allowed parent. Changing a service's Unix user alone cannot grant SELinux network permissions. Port types control which domains can bind ports. Booleans [named policy switches] enable specific optional behavior.

## Lab

```bash
sudo semanage port -l | grep '^http_port_t'
sudo semanage port -l -C
getsebool httpd_can_network_connect
sudo semanage boolean -l | grep '^httpd_can_network'
sudo semodule -l | head
ps -eZ | grep httpd
ls -Z /usr/sbin/httpd
```

## Read the result and recover

For an approved temporary local listener, find a free TCP port with no existing policy assignment. Check ranges as well as individual ports. If a bind denial shows a type mismatch, add only the unused lab port, for example `sudo semanage port -a -t http_port_t -p tcp 18081`. Add a loopback Listen directive to the test service and validate with apachectl and ss. Remove the directive, restart and delete only that new mapping with `sudo semanage port -d -p tcp 18081`.

Record a boolean's current and persistent values first. A reverse proxy may require outbound access while a static website rarely does. Test the narrow documented switch temporarily and restore it before considering persistence. For containers, :Z gives a private label and :z supports sharing where permitted. Use a dedicated data directory. Relabeling system paths or an existing shared tree can break other applications. Check mount labeling support before changing rules.

## Reference

[Technical documentation](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html-single/using_selinux/index)

[Linux index](../../overview/docs/00-index.md) · [Serve a custom path with a persistent label](02-labels.md) · [Investigate a denial from request to recovery](04-denials.md)
