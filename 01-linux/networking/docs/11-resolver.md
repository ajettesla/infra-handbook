# N11 · Trace a DNS request from an application

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Programs often use the system resolver through NSS [name service switch]. Its hosts line can consult /etc/hosts, systemd-resolved or DNS in a configured order. dig queries DNS directly. A local stub [small forwarding resolver] can select a server by interface and routing domain. A search suffix expands a short name. A routing-only domain steers matching queries.

## Lab

```bash
grep '^hosts:' /etc/nsswitch.conf
readlink -f /etc/resolv.conf
cat /etc/resolv.conf
resolvectl status
getent ahostsv4 router.lab.test
dig @10.77.0.1 router.lab.test A +time=2 +tries=1
resolvectl query router.lab.test
```

## Read the result and recover

Run before and after N12. An answer from dig with no application answer suggests local resolver selection, NSS or cache. A name in /etc/hosts can create the opposite outcome. Compare NXDOMAIN [name absent], SERVFAIL [server could not answer] and a timeout [no response].

On a disposable resolved client with the private interface lab0, record current settings, then use `sudo resolvectl dns lab0 10.77.0.1` and `sudo resolvectl domain lab0 '~lab.test'`. Recheck the selected link and `journalctl -u systemd-resolved`. Undo transient overrides with `sudo resolvectl revert lab0`. Persist through the owning network profile. Avoid overwriting a managed resolv.conf.

## Reference

[Technical documentation](https://www.freedesktop.org/software/systemd/man/latest/resolved.conf.html)

[Linux index](../../overview/docs/00-index.md) · [N10 · Serve a lease with Kea DHCPv4](10-dhcp.md) · [N12 · Build forward and reverse BIND zones](12-bind.md)
