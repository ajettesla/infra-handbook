# Follow processes, threads and open files

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

A process owns resources such as open file descriptors [numbered handles]. Threads share much of this state. A terminal manages foreground and background jobs. Access to environment data may expose secrets. Use only the current shell and a harmless background process.

## Lab

```bash
f=$(mktemp)
exec 8>"$f"
printf 'still open\n' >&8
unlink "$f"
readlink /proc/$$/fd/8
exec 8>&-
sleep 120 &
child=$!
jobs -l
ps -L -p "$child" -o pid,tid,ni,stat,rss,comm
cat "/proc/$child/cgroup"
kill -TERM "$child"
wait "$child"
```

## Read the result and recover

The descriptor still references the deleted file until close. This explains space visible to df but absent from du. Check `lsof +L1` and use the application's supported reopen or rotation procedure. The wait status after termination can be nonzero by design.

RSS estimates resident memory and can count shared pages repeatedly. Compare `free -h`, `vmstat 1 5`, `swapon --show` and `/proc/pressure/memory`. Check kernel journal and cgroup memory.events for OOM [out-of-memory] decisions. Namespaces separate views of resources. Control groups account for and limit resources. Review limits and scheduling priority before blaming host capacity.

## Reference

[Technical documentation](https://man7.org/linux/man-pages/man5/proc_pid_fd.5.html)

[Linux index](../../overview/docs/00-index.md) · [Predict access from paths, modes and ACLs](../../files/docs/01-permissions.md) · [Diagnose a failed unit and test an override](../../systemd/docs/06-recovery.md)
