# Run a locked report on a schedule

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Interactive shells inherit a working directory, path and login variables. A scheduler may supply different values. Use absolute paths, quote every input, log failure and limit attempts. This lab assumes a systemd user session. The sample timer and service live in `01-linux/automation/config/`. Ensure their names are unused.

## Lab

```bash
systemd-analyze calendar '*-*-* 09:00:00'
mkdir -p "$HOME/.config/systemd/user"
cp -n 01-linux/automation/config/handbook-report.{timer,service} "$HOME/.config/systemd/user/"
systemctl --user daemon-reload
systemctl --user start handbook-report.service
systemctl --user enable --now handbook-report.timer
systemctl --user list-timers handbook-report.timer
journalctl --user -u handbook-report.service -n 12
```

## Read the result and recover

The service uses flock [exclusive file lock] and sends disk usage to the journal. Start the job while another process holds the same lock and verify a nonzero status. Release it and retry once. Check the local time zone and whether the user manager runs while logged out. Persistent catches missed calendar events when the timer starts again.

A cron equivalent needs a schedule such as `0 9 * * *`, absolute command paths, an explicit lock, output handling and a known environment. Use Ansible templates and handlers once a single host works. Disable the lab timer with `systemctl --user disable --now handbook-report.timer`, remove the two user copies and reload the manager.

## Reference

[Technical documentation](https://www.freedesktop.org/software/systemd/man/latest/systemd.timer.html)

[Linux index](../../overview/docs/00-index.md) · [Diagnose a failed unit and test an override](../../systemd/docs/06-recovery.md) · [Plan storage growth and prove a restore](../../storage/docs/04-recovery.md)
