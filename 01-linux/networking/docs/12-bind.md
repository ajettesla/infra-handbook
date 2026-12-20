# N12 · Build forward and reverse BIND zones

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Use a clean Ubuntu BIND9 VM with dnsutils, 10.77.0.1 on br-lab and no existing DNS role. Back up /etc/bind and record the old listener. A primary zone owns its records. Recursion obtains other answers on behalf of approved clients. The sample restricts both queries and recursion to the lab and disables transfers. Permit UDP and TCP 53 only from those clients.

Review `01-linux/networking/config/named.conf.lab`, `01-linux/networking/config/db.lab.test` and `01-linux/networking/config/db.10.77.0`. The following replaces the configuration only in this fresh lab instance after validation.

## Lab

```bash
b=01-linux/networking/config
named-checkconf "$b/named.conf.lab"
named-checkzone lab.test "$b/db.lab.test"
named-checkzone 0.77.10.in-addr.arpa "$b/db.10.77.0"
sudo install -m 0644 "$b/db.lab.test" "$b/db.10.77.0" /etc/bind/
sudo named-checkconf -z "$b/named.conf.lab"
sudo install -m 0644 "$b/named.conf.lab" /etc/bind/named.conf
sudo systemctl restart named
dig @10.77.0.1 router.lab.test A
dig @10.77.0.1 -x 10.77.0.2 +tcp
dig @10.77.0.1 missing.lab.test
sudo journalctl -u named -b -n 30
```

## Read the result and recover

Expect authoritative .2, a PTR [reverse name] of router.lab.test and NXDOMAIN for missing. Compare TTL [cache lifetime] and serial. Increase the SOA serial before each update and validate before reload. Failed checks must stop deployment. To diagnose queries briefly use `sudo rndc querylog on`, send one harmless request, inspect logs and restore the previous query logging state.

For conditional forwarding add a separate zone such as `zone "ad.lab.test" { type forward; forward only; forwarders { 10.78.0.10; }; };` only when that DNS server owns the child domain. Avoid forwarding loops. Restore the backed-up configuration, remove only added test zones and verify the original service. Never expose an unrestricted recursive resolver.

## Reference

[Technical documentation](https://ubuntu.com/server/docs/how-to/networking/install-dns/)

[Linux index](../../overview/docs/00-index.md) · [N11 · Trace a DNS request from an application](11-resolver.md) · [N13 · Carry IP across an isolated GRE tunnel](13-tunnels.md)
