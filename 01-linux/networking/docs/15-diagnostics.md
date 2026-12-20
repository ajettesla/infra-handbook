# N15 · Find the first failing layer

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Start with a single known request to an authorized test service. Establish the expected destination, port, address family and source interface. A listener bound only to loopback cannot directly accept connections through a guest-facing address. TCP tracks connection states. UDP has no equivalent handshake. Repeated retransmissions can indicate loss or an unanswered request.

## Lab

```bash
ss -lntup
ss -tin
ip -s link show br-lab
ip route get 10.77.0.2
dig @10.77.0.1 router.lab.test +stats
# Supply an existing HTTPS service in the private test environment
curl -sS -o /dev/null --connect-timeout 5 --max-time 15 \
  -w 'dns=%{time_namelookup} tcp=%{time_connect} tls=%{time_appconnect} first=%{time_starttransfer}\n' \
  "${LAB_URL:?set the authorized HTTPS URL}"
```

## Read the result and recover

Curl fields are cumulative seconds. Subtract the connection time from the TLS completion time to estimate handshake time on a fresh request. Compare DNS response, server certificate name and system clock. For a local lab capture only test traffic using `sudo timeout 15 tcpdump -ni br-lab -c 15 'host 10.77.0.2 and icmp'`. An empty capture may indicate another path.

Compare counter deltas on guest and host, `ethtool -S DEVICE`, `nstat`, `ss -m` and kernel logs before changing socket buffers. Stop captures and remove private traces after recording only necessary fields.

## Reference

[Technical documentation](https://man7.org/linux/man-pages/man8/ss.8.html)

[Linux index](../../overview/docs/00-index.md) · [N14 · Choose a route by source address](14-policy.md) · [N16 · Measure gateway failover and connection state](16-ha.md)
