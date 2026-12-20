# systemd

> **Status:** imported · **Source:** Google Docs — "systemd" · **Last tested:** — · **Applies to:** Linux distributions using systemd
> **Files:** `01-linux/systemd/config/` (service and slice units), `01-linux/networking/config/10-eth0.network` (networkd)

## Goal

Understand and operate systemd as the init system and service manager: manage units with `systemctl`, read logs with `journalctl`, write service/slice unit files, analyse boot time, and use the surrounding tooling (`loginctl`, `systemd-nspawn`, `systemd-networkd`, targets, D-Bus, cgroups, namespaces).

systemd replaced the traditional SysV init and provides parallel service startup at boot, on-demand starting of daemons, monitoring and logging of system state and processes, and management of system and service states. It is the standard init system for most Linux distributions.

Known trade-offs, worth knowing before you defend or curse it:

| Criticism | Detail |
|---|---|
| Centralization | Manages many system functions in one piece of software, against the Unix philosophy of "do one thing and do it well" |
| Complexity | Large feature set and design raise the learning curve and maintenance overhead |
| Binary logging | Binary journal instead of text logs is debated by sysadmins and developers for ease of use and accessibility |

## Prerequisites

- A Linux host booted with systemd (any current mainstream distribution).
- `sudo` / root for unit, target, network and container operations.
- `systemd-container` package if you want `systemd-nspawn`.
- Basic shell familiarity; commands below assume Debian/Ubuntu-style `apt` where a package is needed.

## Steps

### 1. Know the boot flow and the component map

After GRUB hands control to the kernel during boot, the kernel loads device drivers, kernel modules and essential background processes before initialising systemd. systemd then takes over as PID 1 and brings up units until the requested target is reached.

The pieces you will meet:

| Area | Components |
|---|---|
| Command-line tools | `systemctl`, `journalctl`, notify support, `systemd-analyze`, `systemd-cgls`, `systemd-cgtop`, `loginctl`, `systemd-nspawn` |
| Daemons | `systemd-journald`, `systemd-networkd`, `systemd-logind` (logind user/session handling) |
| Targets | boot mode, `basic`, shutdown, reboot, `multi-user` (pulls in D-Bus, telephony, dlog, logind), user session, display service, Tizen service |
| Kernel features used | cgroups, autofs, kdbus |
| Core objects | manager, `systemd` itself, namespaces, log, cgroup, D-Bus, units |
| Unit types | service, timer, mount, target, snapshot, path, socket, swap |
| logind concepts | login, multiseat, inhibit, session, PAM |
| Libraries | `dbus-1`, `libpam`, `libcap`, `libcryptsetup`, `tcpwrapper`, `libaudit`, `libnotify` |

### 2. Manage services with systemctl

`systemctl` is the control interface for services. The verbs you use daily:

| Command | Effect |
|---|---|
| `start` | Start the unit now |
| `stop` | Stop the unit now |
| `restart` | Stop, then start, picking up configuration changes |
| `reload` | Re-read configuration **without** stopping the service |
| `enable` | Make the unit start automatically on next boot |
| `disable` | Remove the automatic start on boot |
| `status` | Show state, recent log lines and the unit's cgroup hierarchy |

```bash
systemctl start apache2
systemctl stop apache2
systemctl restart apache2
systemctl enable apache2
systemctl disable apache2
systemctl status apache2
```

The `reload` vs `restart` difference matters: reload updates the service configuration in place, restart stops and starts the service so changed configuration is applied from a clean process.

`systemctl` manages units such as `.target`, `.socket`, `.service` and `.timer`. When you run `systemctl start apache2`, behind the scenes `apache2.service` contains the code that starts the Apache web server. Inspect that code with:

```bash
systemctl cat apache2.service
```

Also read the built-in help and man pages — they are the authority for the version you run:

```bash
systemctl --help
man systemctl
```

### 3. Read logs with journalctl

`journalctl` queries the systemd journal. `systemd-journald` is a centralized logging system that collects and stores log data from the kernel, services and other sources in a structured, indexed format.

```bash
journalctl                       # everything in the journal
journalctl -u apache2.service    # filter to one unit
journalctl -f                    # follow new entries continuously
journalctl --help                # discover the rest
```

### 4. Handle service readiness and watchdogs (notify)

Once systemd receives the readiness notification from a service, it updates its internal state to reflect that the service is ready. If other services or targets depend on the notified service, systemd may start them sequentially or in parallel depending on their dependencies and configuration (`Requires=`, `Wants=`, `After=` in unit files).

The notify mechanism is what lets a service signal it is ready after initialisation — essential for services that need extra time once the main process starts.

- `Type=notify` in a unit file means the unit expects notification messages from the service it starts.
- Applications send them with the `sd_notify()` call in C, for example `sd_notify(0, "ready=1")`, or arm a watchdog with `watchdog=1s`.
- The watchdog feature lets a service periodically report its operational status. If systemd receives no watchdog notification within the timeout, it can take corrective action such as restarting the service to recover from a hang.
- If an application enables the watchdog, the unit file must be configured to support it — that is what integrates the monitoring of the application's health.

`NotifyAccess=` controls which processes may send `sd_notify()` messages on behalf of the service:

| Value | Meaning |
|---|---|
| `all` | Any process under any UID may send notifications for the service |
| `main` | Only the main process of the service may send notifications |
| `exec` | Only processes started with the same executable path as the main process |
| `none` | No external process may send notifications |

### 5. Write a unit file

A service unit that uses readiness notification and a watchdog:

```ini
[Unit]
Description=My Application Service

[Service]
ExecStart=/path/to/my/application
# Watchdog timeout set to 30 seconds
WatchdogSec=30s
Restart=on-failure
# Allow the service to send notifications
NotifyAccess=all

[Install]
WantedBy=multi-user.target
```

`WantedBy=multi-user.target` is what makes `systemctl enable` place the unit into the boot transaction.

For a fuller treatment of unit files and the different unit types, read the DigitalOcean tutorial linked in [References](#references).

### 6. Analyse boot time with systemd-analyze

`systemd-analyze` gives insight into the boot process.

| Command | Output |
|---|---|
| `systemd-analyze critical-chain` | The chain of dependencies that took the longest to start, highlighting the services delaying boot |
| `systemd-analyze blame` | How much time each service took during boot — the bottleneck list |
| `systemd-analyze plot` | A graphical (SVG) representation of the boot process and service dependencies |

```bash
systemd-analyze critical-chain
systemd-analyze blame
systemd-analyze plot > ajet.svg
```

The SVG shows the sequence of service startups, their dependencies and interactions.

### 7. Inspect cgroups with systemd-cgls and systemd-cgtop

`systemd-cgls` displays the hierarchy of control groups managed by systemd. Cgroups are a Linux kernel feature for managing and isolating resource usage (CPU, memory, disk I/O) of processes.

What cgroups give you:

- **Resource management** — allocate and limit CPU, memory, disk I/O and network bandwidth among groups of processes.
- **Prioritization** — set priorities for resource access among competing processes or groups.
- **Isolation** — prevent resource contention and keep performance consistent across workloads.
- **Accounting** — monitor and account resource usage at system and per-group level.

Controllers you will see:

| Controller | Scope |
|---|---|
| `cpu` | CPU shares, quotas and priorities |
| `memory` | Memory usage and limits |
| `blkio` | Block (disk) I/O access |
| `net_cls` | Tags network packets with a class identifier for traffic control |
| `net_prio` | Sets the priority of network traffic |
| `pids` | Limits the number of processes that can be created inside the cgroup |

```bash
systemd-cgls
```

`systemd-cgtop` monitors resource usage statistics of processes organised by cgroup, so you see how resources are used across systemd services and processes:

```bash
systemd-cgtop
```

The output resembles `top`/`htop`, but aggregated at cgroup level.

### 8. Group resources with slices

Slices let administrators group and prioritise units based on resource consumption and performance requirements. A slice unit corresponds to a cgroup hierarchy managed by the kernel.

```bash
systemctl list-units --type=slice
```

A slice unit:

```ini
[Unit]
Description=My Application Slice

[Slice]
CPUWeight=1000
MemoryLimit=1G
```

A service assigned to that slice:

```ini
[Unit]
Description=My Service
Slice=myapp.slice
```

`systemctl status` shows the hierarchical cgroup layout, so you can confirm where a unit landed. To launch an arbitrary program inside a slice:

```bash
systemd-run --slice=myapp.slice /usr/bin/firefox
```

Why slices are useful:

- **Resource isolation** — fine-grained control and isolation of resources between groups of units.
- **Performance tuning** — set limits and priorities so allocation is fair and performance predictable.
- **Organization** — a structured way to organise units by functional or operational role.

Cgroups vs slices:

| Aspect | Cgroups | Slices |
|---|---|---|
| Granularity | Fine-grained limits for individual processes or groups of processes | Broader organisational structure for systemd units |
| Scope | Kernel-level constructs that directly manage and enforce limits | Managed by systemd; influence how systemd organises and prioritises units |
| Integration | Deep in the kernel, used across many subsystems | Specific to systemd and systemd-managed environments |

Cgroups are managed at the lower level by the kernel, providing the actual resource isolation and accounting for processes based on the settings defined in `.slice` files.

### 9. Inspect sessions and seats with loginctl

`loginctl` introspects and manages user sessions and seats, and reports information about logged-in users — useful for monitoring virtual or physical seats, sessions and the users accessing the system.

```bash
loginctl list-sessions
loginctl show-seats
loginctl --help
```

Terminology:

- **Seat** — a logical or physical location where a user interacts with the system, typically including input and output devices: keyboard, mouse, monitor, possibly audio.
- **Session** — a specific instance of a user's interaction with the system, from login until logout or termination. Common kinds:
  - **Console sessions** — direct interaction at a physical terminal.
  - **Graphical sessions** — desktop environments or remote desktop sessions.
  - **SSH sessions** — remote shell sessions over SSH.
- **User** — an individual or entity granted access to system resources, with a unique identity and associated permissions.

Seats are not a device inventory: a USB mouse may not appear in `loginctl show-seats`. Use the hardware tools instead:

```bash
lsusb
lspci
lsblk
udevadm --help     # detailed device information
```

`systemd-logind` is the daemon behind this: it manages user logins, user sessions and seats. Because it is a daemon, you can read the unit file that runs it, and the same applies to the other systemd daemons:

```bash
systemctl cat systemd-logind.service
```

### 10. Run containers with systemd-nspawn

`systemd-nspawn` is a lightweight containerisation tool. It uses Linux namespaces, chroot and capabilities to create and manage system containers, conceptually similar to Docker or LXC.

Install it first — it ships in a separate package:

```bash
sudo apt install systemd-container
```

It creates and manages system containers (similar to lightweight virtual machines): an isolated environment with its own filesystem, network stack and process space, using kernel namespaces for isolation.

```bash
systemd-nspawn --help
```

### 11. Configure networking with systemd-networkd

`systemd-networkd` is the system service that manages network configuration and setup for network interfaces. It:

- supports static and dynamic IP addressing;
- handles wired and wireless configurations;
- manages VLANs, bridges and other network topologies;
- integrates with `systemd-resolved` for DNS resolution.

Configuration lives in files under `/etc/systemd/network/` with extensions `.network`, `.netdev` and `.link`.

```bash
networkctl                 # query network status from the command line
systemctl cat systemd-networkd.service
```

You can stop the core daemons individually when debugging — note that stopping journald or logind has wide blast radius:

```bash
sudo systemctl stop systemd-journald
sudo systemctl stop systemd-logind
sudo systemctl stop systemd-networkd
```

### 12. Change boot state with targets

Targets are named collections of units that define a specific system state or boot mode. They group units (services, sockets, devices, mounts, …) that should be started or stopped together to reach that state. This modularity allows more complex and flexible configurations than traditional runlevels.

```bash
sudo systemctl list-units --type=target
```

Common targets:

| Target | Purpose |
|---|---|
| `basic.target` | Most minimal system state after early boot; basic system initialisation |
| `multi-user.target` | Traditional multi-user runlevel (runlevel 3), non-graphical |
| `graphical.target` | Traditional graphical runlevel (runlevel 5), GUI mode |
| `rescue.target` | Single-user mode (runlevel 1); minimal environment for recovery and maintenance |
| `emergency.target` | The most minimal environment; troubleshooting when the system fails to boot normally |
| `poweroff.target` | Shuts the system down |
| `reboot.target` | Reboots the system |
| `halt.target` | Halts without powering off |

Switch the running system to another target:

```bash
sudo systemctl isolate poweroff.target
```

### 13. Inspect D-Bus (desktop bus)

D-Bus is an inter-process communication (IPC) system that lets programs running concurrently on the same machine talk to each other. It is widely used in modern Linux systems to connect system services and applications.

Two buses:

- **System bus** — communication between system services and for system-wide events.
- **Session bus** — communication between applications inside a single user session.

Being able to monitor both buses is valuable when debugging IPC.

| Tool | Use |
|---|---|
| `dbus-send` | Send a message on a bus |
| `dbus-monitor` | Watch traffic on a bus |
| `busctl` | Introspect and call D-Bus services from systemd's toolset |
| `d-feet` | GUI browser for bus objects |

```bash
busctl --help
man dbus-monitor
```

### 14. Handle modems and connections (telephony)

Cellular and network devices attached to a Linux system are typically managed by NetworkManager and ModemManager.

**NetworkManager** manages network connections and devices, supporting:

- Ethernet (wired)
- Wi-Fi (wireless)
- Mobile broadband / WWAN (3G, 4G, LTE, 5G) through modems
- VPN
- Bluetooth networking
- Bonding, bridging, VLANs and other advanced configurations

```bash
nmcli
```

**ModemManager** manages mobile broadband (WWAN) modems for 3G/4G/LTE/5G hardware and provides:

- SIM card management — reading and writing SMS, checking balance, PIN management
- Network registration — registering and connecting to mobile networks
- Signal quality — monitoring strength and quality
- Data connection management — establishing and terminating data connections

```bash
mmcli
```

### 15. Forward logs from dlog (embedded systems)

`dlog` (debug log) is primarily used in embedded Linux systems, particularly Samsung-developed ones such as Tizen. It is designed for efficient logging in resource-constrained environments and captures log messages from various system components with levels DEBUG, INFO, WARN and ERROR.

`dlog` and `systemd-journald` are distinct systems but can be integrated. Configure `dlog` to forward its messages to the journal, so systemd keeps a centralized repository that is easier to query alongside other sources:

```bash
dlogutil | systemd-cat -t dlog
journalctl -t dlog
```

### 16. Know what kdbus was

`kdbus` aimed to improve D-Bus performance, the IPC mechanism used between applications and services, by moving parts of D-Bus into the kernel.

- **Scalability** — reducing context switches and improving IPC throughput.
- **Kernel integration** — lower latency and overhead by avoiding user-space IPC round trips.
- **Reliability** — tighter integration with kernel-level access controls and message passing.

Its intended tooling:

| Command | Purpose |
|---|---|
| `kdbus-send` | Send messages over the kdbus IPC system, specifying destination service, object path and message content |
| `kdbus-monitor` | Monitor messages on the kdbus bus, like `dbus-monitor` but on kernel infrastructure |
| `kdbus-ctl` | Manage kdbus buses, query bus status, list registered services, manage access controls |

If these commands are absent on your system, that is expected — the design was never merged into the mainline kernel. Use `busctl` and `dbus-monitor` instead.

### 17. Mount on demand with autofs

Autofs (automounter filesystem) mounts directories on an as-needed basis. It is commonly used for network filesystems (NFS), local filesystems and removable media such as CDs, DVDs and USB drives. It improves efficiency by mounting only when accessed instead of keeping filesystems mounted and consuming resources.

- Filesystems are mounted when accessed by users or applications, and unmounted after a period of inactivity.
- Configuration is plain text: `/etc/auto.master` plus `/etc/auto.*`.
- Each mount point can carry its own options: mount type (NFS, local, …), mount options and timeout.
- `/etc/auto.master` is the main configuration file: it sets the base directory for autofs mount points and references the additional `/etc/auto.*` files.

Submaps (`/etc/auto.*`) are the files referenced by `/etc/auto.master` that define individual mount points and their filesystems or devices. Each submap specifies the mount point, filesystem type, options and — for remote filesystems like NFS — potentially authentication credentials.

### 18. Isolate resources with namespaces

Namespaces virtualise system resources so processes get isolated views of them. This isolation underpins lightweight virtualisation, security boundaries and better resource utilisation.

What they solve:

- **Process isolation** — processes operate in their own namespace with a view isolated from other processes, so they cannot affect each other unintentionally.
- **Resource virtualisation** — virtualised instances of process IDs, network interfaces, mount points, user IDs and more.
- **Security** — limits what processes can see and access; nothing outside the namespace is visible or reachable unless explicitly shared.

Namespace types:

| Namespace | Isolates |
|---|---|
| PID (`pid`) | Process IDs. Processes in the same PID namespace share a view of the process tree, giving process-hierarchy isolation — critical for process management in containers |
| Network (`net`) | Network interfaces, routing tables, firewall rules, sockets and network stacks. Each has its own devices, IP addresses and routes |
| Mount (`mnt`) | Mount points and the filesystem mount hierarchy, so processes can have different views of the filesystem — the basis of container filesystem isolation |
| IPC (`ipc`) | System V IPC (semaphores, shared memory) and POSIX message queues. Processes in different IPC namespaces cannot communicate through them unless explicitly shared |
| UTS (`uts`) | Hostname and NIS domain name, so each namespace can present different system identification |
| User (`user`) | User and group IDs. Processes in different user namespaces can have their own ID mappings, letting unprivileged users hold different privileges inside than outside |

## Verify

Prove the host is healthy and the tooling works:

```bash
systemctl --version                    # systemd is PID 1 and which release
systemctl is-system-running            # overall state: running / degraded
systemctl list-units --type=service --state=running
systemctl get-default                  # target reached at boot
systemd-analyze                        # total boot time breakdown
journalctl -b -p err --no-pager        # errors since this boot
systemctl list-units --type=slice      # slices exist
loginctl list-sessions                 # sessions tracked by logind
```

Expected results:

- `systemctl is-system-running` prints `running`; `degraded` means at least one unit failed — find it with `systemctl --failed`.
- `systemd-analyze` reports kernel, initrd and userspace times without errors.
- `journalctl -u <your-unit>` shows your service's own output once it is started.
- A service with `Type=notify` reaches `active (running)` only after it calls `sd_notify()`.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Service exits immediately after `start` | Wrong `ExecStart` path or missing binary | `systemctl status <unit>` and `journalctl -u <unit> -b` show the error; correct the path |
| Unit stuck in `activating (start)` | `Type=notify` set but the service never sends `sd_notify()` | Fix notification in the application, or use `Type=simple` if it does not support notify |
| Service restarts on a fixed interval | Watchdog timeout missed (`WatchdogSec=`) | Confirm the app pings the watchdog; raise `WatchdogSec` if startup is slow |
| `reload` does not pick up new config | Service has no reload support for the changed setting | Use `restart` instead |
| Boot is slow but no single obvious culprit | A unit deep in the dependency chain | `systemd-analyze blame`, then `systemd-analyze critical-chain`; `systemd-analyze plot > boot.svg` to see the sequence |
| `journalctl -u <unit>` is empty | Service logs elsewhere (own file, or `dlog` on embedded systems) | Check the app's logging config; for `dlog` use `journalctl -t dlog` |
| `loginctl show-seats` does not list a USB mouse | Seats are interaction locations, not a device inventory | Inspect hardware with `lsusb`, `lspci`, `lsblk`, `udevadm` |
| `systemd-nspawn: command not found` | Container tooling is a separate package | `sudo apt install systemd-container` |
| `systemctl isolate` is refused | Target does not exist or you lack privilege | Verify the name with `systemctl list-units --type=target` and run with `sudo` |
| `kdbus-send` / `kdbus-ctl` not found | kdbus never landed in the mainline kernel | Use `busctl` and `dbus-monitor` for IPC work |
| Resource limits in a `.slice` have no effect | Service not assigned to the slice | Add `Slice=myapp.slice` to the service unit and restart it; confirm with `systemctl status` |

## References

- Source: Google Docs — "systemd" (imported notes)
- Unit files and unit types: <https://www.digitalocean.com/community/tutorials/understanding-systemd-units-and-unit-files>
- Official project documentation: <https://www.freedesktop.org/wiki/Software/systemd/>
- Man pages: `systemctl(1)`, `systemd.unit(5)`, `systemd.service(5)`, `systemd.exec(5)`, `systemd.slice(5)`, `journalctl(1)`, `systemd-analyze(1)`, `systemd-cgls(1)`, `systemd-cgtop(1)`, `loginctl(1)`, `systemd-nspawn(1)`, `systemd-networkd(8)`, `networkctl(1)`, `systemd-notify(1)`, `sd_notify(3)`, `busctl(1)`, `autofs(5)`, `namespaces(7)`
- Related guide: [Linux section index](../../overview/docs/00-index.md) for the rest of the Linux track
