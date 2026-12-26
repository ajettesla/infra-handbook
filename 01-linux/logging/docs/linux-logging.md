# Linux Logging

**Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Linux logging works differently from Windows. Windows has a single Event Log service with numbered event IDs and named channels. Linux splits logging across several independent services: the kernel ring buffer, systemd-journald, rsyslog, and auditd. Each writes to its own files or channels. The same action can appear in several places.

By the end of this book you can explain where a Linux log comes from, read it with native tools, enable auditing for selected actions, forward logs to a central collector, and investigate a missing event.

---

## Part 1: Complete Linux Logging Architecture

Before you can read a Linux log, you need to know where it originates. A Linux action can leave records in several places at once:

| Source | What it records | Where it lands |
|--------|----------------|----------------|
| Kernel | Boot messages, hardware events, driver errors | Kernel ring buffer → `dmesg`, `journalctl -k` |
| System services | Service start/stop, errors | journald → `/var/log/journal/` |
| Applications | Errors, access, transactions | Text files in `/var/log/` or journald |
| Security/audit | File access, privilege use, rule matches | auditd → `/var/log/audit/audit.log` |
| System login/logout | User sessions, authentication | `/var/log/wtmp`, `/var/log/btmp`, journald |

### Why the same action can appear in several places

When a user logs in over SSH:

1. The SSH daemon (`sshd`) writes to its own log via syslog.
2. journald captures `sshd`'s standard output and stores it in the journal.
3. If auditd rules are active, auditd records the credential check and session opening.
4. The login is recorded in `/var/log/wtmp` so commands like `last` and `who` can show it.

You must check **each** source independently. Finding the event in one channel does not mean it exists in another.

### Sockets, IPC, netlink and process streams

Linux logging relies on several inter-process communication mechanisms:

- **Unix domain sockets** (`/dev/log`, `/run/systemd/journal/socket`): Datagram or stream sockets used by syslog and journald. Applications send messages to these sockets; daemons read from them.
- **Netlink sockets**: Used by the kernel audit subsystem to send audit records from kernel space to userspace (`auditd`).
- **Process streams** (`stdout`, `stderr`): systemd captures service stdout/stderr and routes them to journald based on `StandardOutput=` and `StandardError=` unit settings.
- **Files**: Applications write directly to files in `/var/log/` or other directories.

Understanding which transport a log record uses determines where you look for it and which tools can read it.

---

## Part 2: Complete journald

journald is systemd's logging daemon. It collects messages from the kernel, system services, and applications, and stores them in a structured binary format.

### journald vs syslog

| | journald | rsyslog |
|---|----------|---------|
| Format | Binary journal | Plain text |
| Storage | `/var/log/journal/` (persistent) or `/run/log/journal/` (volatile) | `/var/log/syslog`, `/var/log/auth.log`, etc. |
| Structured data | Yes (named fields) | No (free text) |
| Boot tracking | Yes (`_BOOT_ID`) | No |
| Forwarding | Can forward to syslog | Can forward to remote hosts |

### Checking if journald is running

```bash
systemctl status systemd-journald
journalctl --version
```

### Enabling Persistent Journal Storage

By default, journald may store logs only in memory (`/run/log/journal/`), which are lost on reboot. To keep logs across reboots:

1. Create the persistent journal directory:

```bash
sudo mkdir -p /var/log/journal
sudo systemd-tmpfiles --create --prefix /var/log/journal
```

2. Or configure via drop-in file:

```ini
# /etc/systemd/journald.conf.d/90-handbook.conf
[Journal]
Storage=persistent
SystemMaxUse=256M
MaxRetentionSec=7day
```

3. Restart journald:

```bash
sudo systemctl restart systemd-journald
```

4. Verify:

```bash
journalctl --disk-usage
```

### journald inputs

| Interface | Typical data |
|-----------|-------------|
| `/dev/log` (often symlink to `/run/systemd/journal/dev-log`) | traditional local syslog |
| `/run/systemd/journal/stdout` | stream output of services and `systemd-cat` |
| `/run/systemd/journal/socket` | native structured records |
| `/dev/kmsg` | kernel ring buffer |
| audit netlink socket where enabled | audit copies |

Unix sockets are local IPC endpoints represented by filesystem names. Datagram sockets carry message units; stream sockets carry ordered byte streams. systemd socket units can establish endpoints before the service processes them.

### journald fields and provenance

| Field | Meaning |
|-------|---------|
| `MESSAGE` | producer's message |
| `PRIORITY` | severity 0–7 |
| `SYSLOG_FACILITY` | numeric facility, if populated |
| `SYSLOG_IDENTIFIER` | producer or stream tag; can be chosen by producer |
| `SYSLOG_PID` | traditional producer-supplied PID, if present |
| `_PID`, `_UID`, `_GID` | process credentials obtained by journald |
| `_COMM`, `_EXE`, `_CMDLINE` | process context when available |
| `_SYSTEMD_UNIT` | attributed service unit |
| `_SYSTEMD_CGROUP` | process control-group context |
| `_BOOT_ID`, `_MACHINE_ID`, `_HOSTNAME` | host/boot context |
| `_TRANSPORT` | syslog, stdout, journal, kernel, audit or other supported source |
| `MESSAGE_ID` | optional defined message identifier, not mandatory |
| `__CURSOR` | opaque journal position in exported output |
| `__REALTIME_TIMESTAMP` | journal entry realtime in microseconds |
| `__MONOTONIC_TIMESTAMP` | boot-relative timestamp in microseconds |

Underscore-prefixed fields are journal-added trusted metadata. A user-selected `SYSLOG_IDENTIFIER` of `sshd` does not prove `sshd` actually generated a record.

### journald processing pipeline

```text
1. Accept input through a configured interface.
2. Determine payload and source transport.
3. Attach trusted metadata where obtainable (process credentials, executable, boot, unit).
4. Apply storage, severity and rate-limit policy.
5. Store an indexed binary record when enabled.
6. Optionally forward a copy to configured secondary destinations.
```

### journald configuration options

| Setting | Meaning |
|---------|---------|
| `Storage` | `auto`, `persistent`, `volatile`, `none` |
| `SystemMaxUse` | Maximum disk space for system journal |
| `SystemKeepFree` | Free space to leave on disk |
| `MaxRetentionSec` | Maximum time to keep journal entries |
| `RuntimeMaxUse` | Maximum disk space for volatile journal |
| `MaxFileSize` | Maximum size per journal file |
| `MaxFileSec` | Maximum time before rotating journal file |
| `MaxLevelStore` | Maximum severity to store |
| `MaxLevelSyslog` | Maximum severity to forward to syslog |
| `RateLimitIntervalSec` | Rate limit interval |
| `RateLimitBurst` | Rate limit burst count |
| `ForwardToSyslog` | Forward to syslog socket |
| `ForwardToKMsg` | Forward to kernel ring buffer |
| `ForwardToConsole` | Forward to system console |
| `ForwardToWall` | Forward to logged-in users |
| `SplitMode` | Split journal by `uid`, `machine-id`, or `none` |
| `LogNamespace` | Isolate journal into separate namespaces |

### journald forward settings

journald can forward records to other destinations without rsyslog:

```ini
# /etc/systemd/journald.conf.d/90-handbook.conf
[Journal]
ForwardToSyslog=yes
ForwardToKMsg=no
ForwardToConsole=no
ForwardToWall=no
MaxLevelStore=debug
MaxLevelSyslog=notice
```

### systemd-journal-remote

systemd-journal-remote is a separate collection mechanism from rsyslog:

- **systemd-journal-upload** reads journal entries and sends them over HTTP/HTTPS
- **systemd-journal-remote** receives and stores journal records

This is a separate collection mechanism from rsyslog and deserves its own configuration.

### Essential journalctl Commands

| Command | What it shows |
|---------|---------------|
| `journalctl -n 50` | Last 50 journal entries |
| `journalctl -f` | Follow new entries in real time |
| `journalctl -b 0` | All entries from current boot |
| `journalctl --list-boots` | All recorded boots |
| `journalctl -k` | Kernel messages only |
| `journalctl -u sshd` | Messages from the sshd service |
| `journalctl -t handbook` | Messages tagged "handbook" |
| `journalctl --since "1 hour ago"` | Entries from the last hour |
| `journalctl -o json` | Structured JSON output |
| `journalctl --disk-usage` | Disk space used by the journal |
| `journalctl --vacuum-size=500M` | Reduce journal size to 500 MB |

### Lab: Find a Service Failure in the Journal

```bash
# Check if sshd had any recent errors
journalctl -u sshd --since "1 hour ago" --no-pager | tail -20

# See kernel warnings
journalctl -k -b 0 -p warning -n 10

# Generate a test marker and find it
marker="lab-test-$(date +%s)"
logger -t handbook-test "$marker"
journalctl -t handbook-test --since "1 minute ago"
```

**Proves:** journald captured the message and you can retrieve it by tag.

**Does not prove:** rsyslog forwarded it elsewhere, or auditd recorded it.

**Undo:** No changes to system configuration needed. Log rotation will clean up old entries.

---

## Part 8: rsyslog Configuration Language and Processing Model

rsyslog functions like a log router. It receives messages from inputs, filters them through rulesets, formats them with templates, and sends them to outputs via actions.

### rsyslog Configuration Files

| File | Purpose |
|------|---------|
| `/etc/rsyslog.conf` | Main configuration |
| `/etc/rsyslog.d/` | Directory for drop-in configuration files |
| `/etc/rsyslog.d/*.conf` | Individual rule files (loaded in alphabetical order) |

### rsyslog Selector Syntax

A selector line has two parts: `facility.priority action`

| Facility | Meaning |
|----------|---------|
| `auth` / `authpriv` | Authentication and authorization |
| `kern` | Kernel messages |
| `mail` | Mail system |
| `daemon` | System daemons |
| `user` | User-level messages |
| `local0`–`local7` | Reserved for local use |

| Priority | Meaning |
|----------|---------|
| `debug` | Debugging information |
| `info` | Informational messages |
| `notice` | Normal but significant conditions |
| `warning` | Warning conditions |
| `err` | Error conditions |
| `crit` | Critical conditions |
| `alert` | Action must be taken immediately |
| `emerg` | System is unusable |

A selector like `authpriv.err` matches all messages from the `authpriv` facility at `err` level or higher.

### Common rsyslog Rules

```ini
# Send all authpriv messages to /var/log/secure
authpriv.*                                              /var/log/secure

# Send all mail messages to /var/log/maillog
mail.*                                                  -/var/log/maillog

# Send all cron messages to /var/log/cron
cron.*                                                  /var/log/cron

# Send all kernel messages to /var/log/kern.log
kern.*                                                  /var/log/kern.log

# Send everything to /var/log/messages
*.info;mail.none;authpriv.none;cron.none                /var/log/messages
```

The leading `-` before a file path (e.g., `-/var/log/maillog`) means "asynchronous writing" — rsyslog does not wait for the write to complete, which improves performance but can lose the last few messages on a crash.

### Enabling UDP and TCP Listening

By default, rsyslog only reads local messages. To receive messages from other hosts, you must enable a listener.

#### UDP (port 514)

```ini
# /etc/rsyslog.d/01-udp.conf
module(load="imudp")
input(type="imudp" port="514")
```

#### TCP (port 514)

```ini
# /etc/rsyslog.d/02-tcp.conf
module(load="imtcp")
input(type="imtcp" port="514")
```

#### TCP with TLS (port 6514)

```ini
# /etc/rsyslog.d/03-tls.conf
module(load="imtcp")
input(type="imtcp" port="6514" tls="on")

global(net.stream.driver="gtls")
global(net.driver.mode="1")
global(net.driver.authmode="anon")
global(net.driver.permitted_peer="*")

# Certificate paths (adjust to your installation)
global(net.driver.ca_file="/etc/pki/tls/certs/ca-bundle.crt")
global(net.driver.cert_file="/etc/pki/tls/certs/rsyslog.crt")
global(net.driver.key_file="/etc/pki/tls/private/rsyslog.key")
```

### Forwarding Logs to Another Host

To forward all logs to a remote syslog server:

```ini
# /etc/rsyslog.d/04-forward.conf
*.* @192.168.1.100:514      # UDP forwarding
*.* @@192.168.1.100:514     # TCP forwarding
*.* @@192.168.1.100:6514    # TLS forwarding
```

The `@` means UDP, `@@` means TCP, and `@@` with TLS settings means encrypted TCP.

### Importing Additional Configuration Files

The main `/etc/rsyslog.conf` loads drop-in files with this line:

```ini
$IncludeConfig /etc/rsyslog.d/*.conf
```

This loads all `.conf` files in `/etc/rsyslog.d/` in alphabetical order. Name your files with numeric prefixes (e.g., `01-udp.conf`, `02-tcp.conf`) to control load order.

### Testing rsyslog Configuration

```bash
# Check configuration syntax
sudo rsyslogd -N1

# Restart rsyslog
sudo systemctl restart rsyslog

# Check status
sudo systemctl status rsyslog

# Test by sending a message
logger -t rsyslog-test "Testing rsyslog configuration"

# Check if it appeared
tail -5 /var/log/syslog      # Ubuntu/Debian
tail -5 /var/log/messages    # RHEL/CentOS/Fedora
```

**Proves:** rsyslog is running and writing messages to the expected log file.

**Does not prove:** Remote forwarding is working. Test that separately by checking the receiving host.

**Undo:** Remove or comment out the configuration file, then restart rsyslog.

### RainerScript

RainerScript is rsyslog's configuration language. `module()`, `input()`, `ruleset()`, `template()`, `action()` and `global()` describe components. An `if` statement makes decisions.

| Property | Example or meaning |
|----------|-------------------|
| `$msg` | message body |
| `$rawmsg` | received raw syslog message |
| `$programname` | program-name derived from tag |
| `$syslogtag` | full tag |
| `$hostname` | hostname in message |
| `$fromhost-ip` | immediate transport sender's IP |
| `$inputname` | input name |
| `$syslogfacility-text` | `authpriv`, `local0` etc. |
| `$syslogseverity` | numeric 0–7 |
| `$timereported` | parsed message timestamp |
| `$timegenerated` | local receive/processing timestamp |

`$hostname` is potentially supplied by a remote sender. `$fromhost-ip` identifies the immediate peer, which may be a relay; it is not necessarily the original event host.

### Filters and rule order

```rsyslog
# facility/priority filter
if prifilt("local0.notice") then {
    action(type="omfile" file="/var/log/handbook-local0-notice.log")
}

# property and content filter
if $programname == "handbook-test" and $msg contains "result=fail" then {
    action(type="omfile" file="/var/log/handbook-fail.log")
}
```

Tests can use `==`, `!=`, `contains`, `startswith` and documented expression operators. All following rules may still run. A `stop` statement ends processing of the current message in its ruleset. Placement matters: placing `stop` before the distro catch-all can prevent the normal file action.

### Templates

A template controls the bytes that go to an output or constructs a destination path. A filter decides which records, a template decides their representation, an action decides where.

```rsyslog
template(name="HandbookLine" type="string"
         string="%timegenerated:::date-rfc3339% %fromhost-ip% %hostname% %syslogtag%%msg%\n")

if $programname == "handbook-test" then {
    action(type="omfile" file="/var/log/handbook-format.log"
           template="HandbookLine")
}
```

Built-in `RSYSLOG_SyslogProtocol23Format` represents an RFC 5424-style wire message suitable for compatible receivers. Choose templates agreed by sender and receiver. For JSON, use proper JSON escaping/structured template options rather than manually concatenating quotes around untrusted message text.

### Rulesets

A ruleset groups rules into an independent processing path. Local/default inputs normally run the default ruleset. A network listener can bind to a named ruleset so received traffic does not fall into local rules or get forwarded back accidentally. Define named rulesets and templates before referencing them in lab snippets.

### Queues

| Queue type | Purpose |
|------------|---------|
| Main queue | Accepts input before default processing |
| Ruleset queue | A named ruleset may have its own queue |
| Action queue | Isolate a slow destination |
| Disk-assisted queue | Use memory plus disk under configured conditions |
| Disk-only queue | Store only on disk under configured conditions |

`maxDiskSpace`, queue capacity, retry limits, disk availability, shutdown and crash behavior all affect potential loss.

### Queue tuning

```rsyslog
action(type="omfile" file="/var/log/handbook.log"
       queue.type="LinkedList"
       queue.filename="handbook_q"
       queue.maxDiskSpace="512m"
       queue.saveOnShutdown="on"
       action.resumeRetryCount="-1")
```

### Transport failover

Forward to an alternative server during failure:

```rsyslog
action(type="omfwd" target="primary.lab" port="514" protocol="tcp"
       queue.type="LinkedList" queue.filename="handbook_fwd"
       queue.maxDiskSpace="512m" queue.saveOnShutdown="on"
       action.resumeRetryCount="-1")
action(type="omfwd" target="backup.lab" port="514" protocol="tcp"
       template="RSYSLOG_SyslogProtocol23Format")
```

Use queue tuning and failover targets for resilience.

---

## Part 12: Linux Audit Architecture and Event Types

Linux Audit consists of a kernel subsystem, a userspace daemon and tools. auditd is the userspace process, not a kernel process. The kernel evaluates loaded audit policy and sends corresponding records across netlink [kernel/userspace communication]. Userspace components such as PAM can also submit auditable events. Some audit copies may appear in journald, but the dedicated audit pipeline is separate.

```text
User process -> system call -> kernel audit rule evaluation
                            -> record generation -> kernel backlog
                            -> netlink -> auditd -> audit.log
                                       -> optional audit plugins
PAM or other audit-aware user-space producer -> audit subsystem
```

Operational logs can say an application reported success; audit can independently record a watched operation's syscall return and other context. Neither gives every security fact by default. Audit requirements depend on the actual compliance policy; no universal claim that every compliance scheme mandates auditd is justified.

### Installing auditd by Distribution

| Distribution | Package | Install Command | Service |
|-------------|---------|----------------|---------|
| Ubuntu/Debian | `auditd` | `sudo apt install auditd` | `auditd.service` |
| RHEL/CentOS/Fedora | `auditd` | `sudo dnf install auditd` | `auditd.service` |
| Arch | `audit` | `sudo pacman -S audit` | `auditd.service` |
| openSUSE | `audit` | `sudo zypper install audit` | `auditd.service` |

After installation:

```bash
# Enable and start auditd
sudo systemctl enable --now auditd

# Check status
sudo systemctl status auditd

# List current rules
sudo auditctl -l

# Check auditd status
sudo auditctl -s
```

### auditd rule language

auditd supports multiple filter lists:

| Filter list | Purpose |
|-------------|---------|
| `task` | Process creation |
| `exit` | System call and filesystem auditing |
| `user` | User-space audit message filtering |
| `exclude` | Exclusion of audit records |
| `filesystem` | Filesystem-level filtering |
| `io_uring` | Auditing operations performed through io_uring |

Rule syntax:

```bash
# Always audit executions of /usr/bin/sudo
sudo auditctl -a always,exit -F arch=b64 -S execve -F exe=/usr/bin/sudo -k sudo_exec

# Watch writes to /etc/passwd
sudo auditctl -w /etc/passwd -p wa -k passwd_write

# Watch all writes to /etc/
sudo auditctl -w /etc/ -p wa -k etc_writes

# List all rules
sudo auditctl -l

# Delete a rule by key
sudo auditctl -W passwd-writes

# Delete all rules
sudo auditctl -D
```

Rule fields:
- `-w /path` — watch this file or directory
- `-p rwa` — permissions: `r` read, `w` write, `x` execute, `a` append
- `-k key` — search key for finding records later
- `-S syscall` — match specific system call (e.g., `-S execve`, `-S openat`)
- `-F arch=b64` — match architecture (b32, b64)
- `-F auid=UID` — match audit user ID
- `-F uid=UID` — match real user ID
- `-F euid=UID` — match effective user ID
- `-F suid=UID` — match saved user ID
- `-F fsuid=UID` — match filesystem user ID
- `-F success=1|0` — match successful or failed syscalls
- `-F exit=-13` — match specific exit code

### Reading auditd Records

```bash
# Search by key
sudo ausearch -k passwd-writes

# Search by message type
sudo ausearch -m SYSCALL

# Search by time
sudo ausearch -ts recent

# Generate a report
sudo aureport
sudo aureport -l  # login events
sudo aureport -x  # executable events
```

### Lab: Create and Find an Audit Record

```bash
# Create a watch rule
sudo auditctl -w /etc/hostname -p wa -k hostname-change

# Make a change (in a disposable VM only!)
sudo hostnamectl set-hostname test-host

# Find the audit record
sudo ausearch -k hostname-change

# Clean up
sudo auditctl -W hostname-change
sudo hostnamectl set-hostname original-host
```

**Proves:** auditd recorded the file change at the kernel level.

**Does not prove:** rsyslog or journald also captured the event.

**Undo:** Remove the watch rule and restore the original hostname.

### Modern persistent rules (example 64-bit x86_64 host)

Inspect `uname -m`; architecture filters must match. For x86_64, `b64` is native and `b32` may matter where 32-bit compatibility is enabled. Test the specific platform and policy scope.

Create `/etc/audit/rules.d/70-handbook.rules` only in the disposable VM, keeping existing configuration:

```conf
-a always,exit -F arch=b64 -F path=/tmp/handbook-audit/demo -F perm=wa -k handbook_write
-a always,exit -F arch=b64 -S execve -F exe=/usr/bin/id -k handbook_id_exec
```

```bash
sudo augenrules --check
sudo augenrules --load
sudo auditctl -l
sudo auditctl -s
/usr/bin/id
sudo ausearch -k handbook_id_exec -ts recent -i
```

On systems configured to use `augenrules`, it assembles `rules.d` files into `audit.rules` and loads the kernel policy. Check service configuration to confirm the rule loader; RHEL 10 deployment tooling may differ. Inspect for immutable finalize policy before editing. Rollback: remove only the handbook rules file, reload using the configured loader, and verify no lab rules remain. If the existing production policy cannot be safely reloaded, use a VM instead.

### Audit daemon storage and retention

Inspect `/etc/audit/auditd.conf`. Significant settings include `log_file`, `write_logs`, `flush`, `freq`, `max_log_file`, `num_logs`, `max_log_file_action`, `space_left`, `space_left_action`, `admin_space_left_action`, `disk_full_action` and `disk_error_action`.

Audit storage policy differs from ordinary application log rotation. Configure based on compliance and outage requirements, not arbitrary defaults. A full disk, stopped daemon or overloaded audit backlog can lose evidence or trigger configured failure actions. Do not set failure behavior casually because it can affect host availability.

```bash
sudo auditctl -s
sudo ausearch -m CONFIG_CHANGE -ts today -i
sudo ausearch -m USER_AUTH,USER_LOGIN -ts recent -i
sudo ausearch -k handbook_write -ts recent -i
sudo aureport --summary
sudo aureport -l
sudo aureport -x
```

A zero-result search might reflect rule scope, producer behavior, time selection, missing data, exclusions or permissions. Always check lost/backlog and rule loading.

---

## Part 14: Authentication, Session and Common Logs

### A real SSH login is several observations

1. The SSH daemon (`sshd`) receives a connection and negotiates authentication.
2. `sshd` writes authentication/session messages according to its configuration.
3. If PAM is used, relevant PAM modules run and may log or emit audit records.
4. Audit-aware software and the kernel can emit additional audit data.
5. Session accounting may update login records where the platform/session type supports it.

This is not a guarantee of the same records on all hosts. Determine `sshd LogLevel`, `SyslogFacility` and `UsePAM` using the effective `sshd` configuration when available.

```bash
sudo sshd -T | grep -E 'loglevel|syslogfacility|usepam'
sudo journalctl -t sshd --since '1 hour ago'
sudo journalctl -u ssh.service --since '1 hour ago'
sudo journalctl -u sshd.service --since '1 hour ago'
sudo ausearch -m USER_AUTH,USER_LOGIN -ts recent -i
last
who
sudo lastb
```

`last` typically reads `wtmp`, `lastb` reads `btmp` and `who` commonly reads `utmp`. These accounting records may be absent or replaced by newer implementations depending on distribution and login method. Check actual local paths and output. They are not text syslog channels.

### Common source inventory

| Producer | Purpose | Common destination; verify locally |
|----------|---------|-----------------------------------|
| `sshd` / PAM | SSH authentication/session | journal; Ubuntu `auth.log` / RHEL `secure` if configured |
| `sudo` | privilege invocation | journal/syslog; optional sudo I/O logs; audit records when supported |
| `cron` / `crond` | scheduled tasks | journal, syslog or cron file |
| `systemd` | service state | journal |
| kernel | drivers, hardware, errors, firewall rule logging | ring buffer and journal |
| `auditd` | security audit | `audit.log` |
| AppArmor / SELinux | access enforcement | journal/kernel/audit depending on policy |
| `apt` / `dpkg` | package activity | `/var/log/apt/history.log`, `/var/log/dpkg.log` |
| `dnf` / `rpm` | package activity | distro package logs and history |
| Nginx / Apache | HTTP requests and errors | configured access/error files |
| Docker or other container runtime | container streams | configured logging driver or runtime files |
| `NetworkManager` / `systemd-networkd` | network operations | journal or configured text output |
| `systemd-resolved` / `named` / `dnsmasq` | DNS activity | depends on producer logging configuration |
| `nftables` / firewall | selected packet metadata | explicit log rules, kernel/journal or configured backend |

There is no single switch that logs all process creation, network connections, DNS queries and file reads. Each activity requires a suitable producer or audit/telemetry policy.

Example SSH investigation in a disposable lab: use an existing authorized test account to make one ordinary login, record the UTC time, compare `sshd` journal, distro auth file, audit event IDs/serials and accounting data. Do not simulate success using `logger -t sshd`: that only creates a misleading tag, not an actual authentication.

---

## Part 15: Collector and SIEM Integration

The transport choice determines what context survives. A gateway's syslog listener is a different role from an endpoint's file/journal reader.

```text
Endpoint A                         Gateway VM                       SIEM
journal -> journal receiver ---+
audit.log -> file receiver ----+--> collector output -> gateway input -> processing -> destination
application file -> file input-+

Alternative:
endpoint rsyslog omfwd -> gateway syslog receiver -> processing -> SIEM destination
```

Inspect the actual collector configuration on each deployed host: input components, processors, outputs, state/checkpoint directory, authentication and transport. Do not assume a single diagram corresponds to identical receiver roles on all agents.

| Source | Collect with | Preserve |
|--------|-------------|----------|
| journal | native journal receiver, or journal export/rsyslog | timestamps, unit, transport, trusted fields where supported |
| audit log | supported audit collection or file reader | record type, original audit serial and all correlated records |
| auth text | file or forwarded syslog | original message, timestamp, host |
| app text | file input with parser | record boundaries, fields, app identity |
| remote device syslog | UDP/TCP/TLS receiver | peer and original sender metadata; framing |

### Event contract

A collector needs to preserve at minimum the event timestamp, original host, original message and source identity. Keep receiver timestamp and immediate sender IP separately from original event values. For audit retain timestamp+serial, type and process/user context. Preserve raw records as permitted by policy.

Choose the SIEM log type after confirming actual raw format matches its supported parser. A tag called `sshd` does not automatically select or validate a parser. Check each source's raw and normalized records in the tenant. In Google SecOps verify UDM field population, event timestamp, `metadata.log_type` and `metadata.event_type` using observed records; do not assume mappings solely from a generic syslog example.

### Duplicates and delays

Collecting `/var/log/auth.log` and the same SSH messages from journald can duplicate records. Collecting `imjournal` and `imuxsock` for overlapping data can do likewise. An audit event may comprise multiple lines, which is not itself duplication. Retries after a checkpoint can replay records.

For SIEM delay investigation compare:

- producer event timestamp (may be inaccurate due to host clock)
- journal entry or rsyslog receipt timestamp
- collector receive/export metrics and queue/backpressure
- gateway ingress/egress
- SIEM ingestion timestamp and parser behavior

Synchronize test clocks (`timedatectl status`); time zones and timestamp semantics matter. Capture a unique lab marker per source. Compare counts over the same bounded interval and document whether records or original actions are counted.

Do not infer log rate from CPU alone: collector memory/CPU can rise for queue retries, parsing, compression, batching, reconnection or downstream slowdown.

---

## Part 16: Troubleshooting: Find a Missing Event

Work from left to right rather than enabling every service.

| Boundary | Check | What a positive result establishes |
|----------|-------|-----------------------------------|
| Action -> producer | actual app configuration and test action | producer expected to emit that event |
| Producer -> local transport | `strace` (safe lab), socket status, stdout mapping | submission/transport attempted |
| Transport -> journal | `journalctl -t tag` or `-u unit` | journal captured record |
| Journal -> rsyslog | input configuration, unique marker and output | chosen routing observed locally |
| File -> file input | readable file, checkpoint, parser | record accessible and reader progressing |
| Kernel audit -> auditd | `auditctl -s`/`-l`, `ausearch` | specific audit policy and recorded event |
| rsyslog filters -> output | `-N1`, rule order, permissions, `impstats` | config valid; marker proves match/output |
| Sender -> network | `ss`, `tcpdump` on isolated lab, queue metrics | traffic/connection evidence |
| Network -> receiver | listener, receiver file, allowlist, TLS errors | receiving application captured marker |
| Receiver -> SIEM | collector logs/metrics, destination health | export and eventual indexing verified separately |
| Raw -> normalized | compare raw record with parsed fields | parser maps the needed fields |

### Symptom reference

| Symptom | Likely places to inspect |
|---------|--------------------------|
| Journal has no record | producer level, unit redirect, permission, time range, rate limit |
| Journal has record but no file | rsyslog disabled, wrong input path, filter, stop, file permissions |
| Only logs after service start | live socket path instead of journal history reader |
| Same event in two files | multiple matching actions; often intentional |
| Duplicate records at SIEM | overlapping inputs, file/journal replay, retries, relay loops |
| Remote listener exists but no record | transport mismatch, firewall, framing, listener ruleset, TLS |
| Sender queue grows | destination unreachable/slow, handshake, output backpressure |
| Restarted receiver but missing events | queue exhaustion, UDP loss, cursor/state expiry, retry settings |
| Audit record absent | rule missing, architecture, exclusion, immutable policy, lost counters |
| File exists but ingest stopped | permissions, rotation/inode, collector checkpoint or storage |
| Logs disappear after reboot | volatile journal, retention, file policy |
| Unexpected time | NTP, timezone, missing year, source vs receive time |

Useful lab commands:

```bash
systemctl status systemd-journald rsyslog auditd --no-pager
sudo journalctl -u rsyslog --since '15 minutes ago'
sudo rsyslogd -N1
sudo ss -lntup
sudo auditctl -s
sudo auditctl -l
sudo ausearch -m AVC -ts recent -i
sudo journalctl --disk-usage
df -h; df -i
timedatectl status
# authorized isolated lab only: capture transport metadata
sudo tcpdump -ni any 'port 514 or port 6514'
```

Network captures may contain sensitive data; avoid dumping production payloads. Never disable SELinux, firewall, audit policy, TLS verification or delete logs merely to make troubleshooting easier.

---

## Part 17: End-to-End Exercise and Quick Reference

### Recommended order and success criteria

| Exercise | Required evidence | Does not prove |
|----------|------------------|----------------|
| logger syslog | `_TRANSPORT=syslog` and marker in journal | audit or SIEM |
| systemd service | unit field and stdout stream records | every service uses journal |
| native journal | custom field and transport | text export retains fields |
| kernel | observed genuine kernel entries | every syscall logged |
| rsyslog local path | expected A/B/C routing matrix | remote forwarding |
| imfile | marker from direct file | journal contains it |
| UDP/TCP direct | receiver marker | sender daemon path |
| sender omfwd | local source and receiver marker | SIEM indexed |
| TLS | receiver marker with verified certificate settings; negative peer test | all future delivery |
| audit | grouped records with lab key and matching operation | all file/execution events |
| SIEM | raw and normalized marker; field and count comparison | all sources fully covered |

Keep a small evidence worksheet: test ID, UTC time, producer, unique marker, source host, observed local record path, observed receiver, SIEM ID, latency and result. Use separate labels `expected`, `observed`, `failed` and `not tested`. Undo only your own changes.

### Quick reference

| Task | Command |
|------|---------|
| Check actual local socket | `readlink -f /dev/log ; sudo ss -xap` |
| Generate operational marker | `logger -p local0.notice -t handbook-test hello` |
| Inspect effective journal config | `systemd-analyze cat-config systemd/journald.conf` |
| Inspect journal entry | `sudo journalctl -t handbook-test -o verbose -n 1` |
| View transport | `sudo journalctl _TRANSPORT=syslog` |
| Follow service | `sudo journalctl -u UNIT -f` |
| Kernel | `sudo dmesg ; sudo journalctl -k -b` |
| Check journal retention | `sudo journalctl --disk-usage ; sudo journalctl --list-boots` |
| Validate rsyslog | `sudo rsyslogd -N1` |
| Inspect TCP/UDP listeners | `sudo ss -lntup` |
| Verify audit policy | `sudo auditctl -s ; sudo auditctl -l` |
| Correlate audit records | `sudo ausearch -k KEY -ts recent -i` |
| Check rotation | `sudo logrotate -d /etc/logrotate.conf` |

### Common misconceptions corrected

- journald is a collector/storage service; `journalctl` is a reader.
- `/dev/log` is normally a local socket, not a log file.
- stdout/stderr is not inherently syslog; process descriptor routing matters.
- rsyslog is optional for journal capture.
- `imuxsock` does not mean reading binary journal files; `imjournal` does.
- auditd's kernel-to-userspace path is independent.
- `authpriv.err` selects err and higher; `local0.=notice` is exact notice.
- `@@host:6514` is not automatically TLS.
- audit permission `a` is attribute change.
- `auditctl -W` removes matching path watches, not arbitrary key strings.
- rsyslog syntax validation is not a functional test.
- log severity is not equivalent to SOC alert risk, and a producer-supplied tag is not authenticated identity.

---

## Part 18: Documentation and Test Status

Primary documentation consulted for the architecture, configuration mechanisms and audit policy. Installed local man pages remain important because module parameters and distribution defaults can differ.

- systemd journald service: https://www.freedesktop.org/software/systemd/man/255/systemd-journald.service.html
- Journald configuration: https://www.freedesktop.org/software/systemd/man/255/journald.conf.html
- Journal fields: https://www.freedesktop.org/software/systemd/man/255/systemd.journal-fields.html
- systemd service execution settings: https://www.freedesktop.org/software/systemd/man/256/systemd.exec.html
- systemd journal-to-syslog forwarding mechanisms: https://www.freedesktop.org/software/systemd/man/249/journald.conf.html
- glibc syslog API: https://www.man7.org/linux/man-pages/man3/syslog.3.html
- rsyslog input/output/ruleset structure: https://docs.rsyslog.com/doc/configuration/basic_structure.html
- imuxsock: https://docs.rsyslog.com/doc/configuration/modules/imuxsock.html
- imjournal: https://docs.rsyslog.com/doc/configuration/modules/imjournal.html
- imjournal checkpoint: https://docs.rsyslog.com/doc/reference/parameters/imjournal-statefile.html
- imfile: https://docs.rsyslog.com/doc/configuration/modules/imfile.html
- multiple rulesets: https://docs.rsyslog.com/doc/concepts/multi_ruleset
- RHEL 9 remote logging and TLS: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/security_hardening/assembly_configuring-a-remote-logging-solution_security-hardening
- RHEL 9 audit policy: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/epub/security_hardening/configuring-auditd-for-a-secure-environment_auditing-the-system
- Installed references: `man logger`, `man journalctl`, `man journald.conf`, `man rsyslog.conf`, `man auditctl`, `man auditd.conf`, `man ausearch`, `man logrotate`.
- Protocol standards for further reading: RFC 3164, RFC 5424, RFC 5425, RFC 6587.

**Validation:** handbook structure and examples reviewed against documented mechanisms. Commands and configuration fragments have not been run against real Ubuntu 24.04 or RHEL 9/10 VMs. The current authoring environment is not the target lab. In particular, verify TLS driver/parameter versions, distribution-specific service naming, audit rule loader and collector parser mappings locally. Example records, outputs and expected routing matrices are illustrative; they are not observed live test results.

**Next chapter dependencies:** [Linux index](../../overview/docs/00-index.md) · [Host security](../../security/docs/02-host.md)