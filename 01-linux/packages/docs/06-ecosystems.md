# Compare package ownership and isolation

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

A program can come from the distribution, an application store, a standalone file, a source installation or a language environment. Find the path that wins in the shell before choosing an update method. Use Python with its venv module for a network-free lab.

## Lab

```bash
type -a python3
d=$(mktemp -d)
python3 -m venv "$d/venv"
"$d/venv/bin/python" -c 'import sys; print(sys.prefix, sys.base_prefix)'
"$d/venv/bin/python" -m pip list
python3 -c 'import sys; print(sys.prefix)'
```

## Read the result and recover

The environment has its own packages while relying on a system interpreter. Removing only that test directory removes the environment. Avoid editing the system Python with privileged pip. Recreate environments from pinned, reviewed inputs.

| Source | Inspect and update | Remove and check |
|---|---|---|
| Arch pacman | pacman -Qi NAME and full pacman -Syu | Review pacman -R NAME and saved config |
| openSUSE | zypper lr -d and zypper info NAME. Use the release's supported patch or upgrade process | zypper remove NAME |
| Alpine | apk policy NAME, apk update and apk upgrade | apk del NAME and inspect dependencies |
| Snap | snap info NAME, snap connections NAME, snap refresh | snap remove NAME and review retained snapshots |
| Flatpak | flatpak info --show-permissions ID and flatpak update | flatpak uninstall ID in the correct user or system scope |
| AppImage | Verify publisher and update mechanism yourself | Remove the owned file and review desktop integration |
| Source build | Use a separate versioned prefix and keep an install manifest | Remove only tracked files or use a tested uninstall target |

A virtual environment isolates dependencies. It does not confine untrusted code. Review sandbox permissions separately.

## Reference

[Technical documentation](https://packaging.python.org/en/latest/guides/installing-using-pip-and-virtual-environments/)

[Linux index](../../overview/docs/00-index.md) · [Build signed local APT and RPM repositories](05-offline.md)
