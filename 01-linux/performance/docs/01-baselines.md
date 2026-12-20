# Locate a bottleneck before tuning

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Record one idle interval and one repeatable workload of equal length. Use procps, sysstat and iproute2. Keep time synchronized. Capture the same counter definitions on both machines. A collector using less CPU while dropping events is an incomplete result.

## Lab

```bash
date -u
uptime
vmstat 1 5
pidstat -urd 1 5
iostat -xz 1 5
sar -n DEV 1 5
ss -s
cat /proc/pressure/{cpu,memory,io}
sudo journalctl -k --since '10 min ago' -p warning
```

## Read the result and recover

The first vmstat or iostat sample can cover time since boot. Compare the later interval samples. A rising run queue and CPU pressure suggest contention. Swap traffic and memory pressure suggest reclaim. Disk await measures average request time including queueing. High utilization alone is ambiguous on parallel storage. Check service latency and queue length. For interface drops compare ip -s link with driver counters.

For a collector comparison hold log rate, parsing, batch sizes, destination and VM resources constant. Capture timestamp, process CPU, resident MiB, reads and writes per second, input count, delivered count and delay. Report count, median, p95 [value at or below which 95 percent of observations fall] and maximum. Repeat after changing one setting, then restore the baseline. Preserve redacted logs and verify the recovery procedure before tuning further.

## Reference

[Technical documentation](https://docs.kernel.org/accounting/psi.html)

[Linux index](../../overview/docs/00-index.md) · [Assess whether direct GPU assignment is safe](../../virtualization/docs/02-passthrough.md)
