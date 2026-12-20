# Diagnose a failed unit and test an override

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Read [systemd basics](05-systemd.md). A unit may be loaded yet inactive. Requires pulls in a dependency and After controls ordering. A socket, path or timer can activate a service on demand. A drop-in [small settings file merged into a unit] can override a vendor default without editing the original.

Use this transient exercise on a test VM after confirming the name is free. Files under /run disappear after reboot.

## Lab

```bash
printf '[Service]\nType=oneshot\nExecStart=/usr/bin/false\n' |
  sudo tee /run/systemd/system/handbook-test.service
sudo systemctl daemon-reload
sudo systemctl start handbook-test
sudo journalctl -u handbook-test -b --no-pager
sudo mkdir /run/systemd/system/handbook-test.service.d
printf '[Service]\nExecStart=\nExecStart=/usr/bin/true\nMemoryMax=64M\n' |
  sudo tee /run/systemd/system/handbook-test.service.d/override.conf
sudo systemctl daemon-reload
sudo systemctl start handbook-test
systemctl show handbook-test -p Result -p ExecMainStatus -p MemoryMax
```

## Read the result and recover

Expect failure on the first start and success after resetting the command list. A completed oneshot can be inactive. Inspect `systemctl cat handbook-test` to see both sources. Check RestartSec and StartLimitBurst before retrying a failing production service. Use `systemctl --user` for the current user's unit manager.

Remove the test override and unit files with unlink, remove the empty override directory with rmdir and run daemon-reload again. No vendor units need modification.

## Reference

[Technical documentation](https://www.freedesktop.org/software/systemd/man/latest/systemd.unit.html)

[Linux index](../../overview/docs/00-index.md) · [Follow processes, threads and open files](../../processes/docs/01-processes.md) · [Run a locked report on a schedule](../../automation/docs/01-timers.md)
