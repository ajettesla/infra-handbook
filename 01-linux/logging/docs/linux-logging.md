# Linux Logging

**Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Linux logging works differently from Windows. Windows has a single Event Log service with numbered event IDs and named channels. Linux splits logging across several independent services: the kernel ring buffer, systemd-journald, rsyslog, and auditd. Each writes to its own files or channels. The same action can appear in several places.

By the end of this book you can explain where a Linux log comes from, read it with native tools, enable auditing for selected actions, forward logs to a central collector, and investigate a missing event.

---

## Part 1: Where Linux Logs Come From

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

---

## Part 2: What Are "Events" in Linux?

Linux does **not** use numeric event IDs like Windows (4624 for logon, 4720 for account creation). Instead:

| Linux concept | Windows equivalent | Where it appears |
|---------------|-------------------|------------------|
| Facility + priority (syslog) | Event ID + provider | rsyslog channels |
| `_COMM`, `_PID`, `_UID`, `MESSAGE` (journald fields) | Event fields | `journalctl -o json` |
| Record type `SYSCALL`, `USER_START`, `CRYPTO_KEY_USER` (auditd) | Event categories | `/var/log/audit/audit.log` |

**syslog facility** tells you which subsystem generated the message:
- `auth` / `authpriv` — authentication and authorization
- `kern` — kernel messages
- `mail` — mail system
- `daemon` — system daemons
- `user` — user-level messages
- `local0` through `local7` — reserved for local use

**syslog priority** tells you how serious it is (from lowest to highest):
- `debug`, `info`, `notice`, `warning`, `err`, `crit`, `alert`, `emerg`

A **selector** combines facility and priority: `authpriv.err` means "all authpriv messages at error level or higher."

### journald fields

journald stores structured data. Each journal entry has fields such as:

- `_PID` — process ID
- `_UID` — user ID
- `_COMM` — command name
- `_EXE` — executable path
- `MESSAGE` — the log message
- `_BOOT_ID` — identifies which boot this record belongs to
- `_HOSTNAME` — the host name

You view these with `journalctl -o json` or `journalctl -o verbose`.

---

## Part 3: The logger Program — Creating Test Events

Before you can investigate logging, you need to generate test events. The `logger` command sends a message to the system logger:

```bash
logger -t myapp "This is a test message"
logger -p user.notice -t handbook "Application started"
logger -p authpriv.info -t sshd "Test login attempt"
```

Options:
- `-t` — tag (identifier shown in the log)
- `-p` — priority (facility.level)
- `-s` — also send to standard error
- `-f` — read message from a file

### Lab: Generate and Find a Test Event

Run these commands:

```bash
# Generate a test message
logger -t handbook-test "Hello from the lab"

# Find it in journald
journalctl -t handbook-test --since "1 minute ago"

# Find it in syslog (if rsyslog is running)
grep handbook-test /var/log/syslog      # Ubuntu/Debian
grep handbook-test /var/log/messages    # RHEL/CentOS/Fedora
```

**Proves:** The logger command can write to the system logger and the message is retrievable.

**Does not prove:** That auditd captured the event, or that the message reached a remote collector.

**Undo:** No cleanup needed — log rotation will eventually remove old entries.

---

## Part 4: journald — Systemd's Journal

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

## Part 5: rsyslog — The Classic Syslog Daemon

rsyslog is the traditional Linux syslog daemon. It receives messages from applications and the kernel, filters them by facility and priority, and writes them to text files in `/var/log/`.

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
| `local0`–`local7` | Reserved for local applications |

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

---

## Part 6: auditd — Linux Security Auditing

auditd is the Linux kernel's audit daemon. It records security-relevant events at the kernel level, independent of syslog and journald.

### Why auditd is Separate from syslog/journald

| | syslog/journald | auditd |
|---|-----------------|--------|
| Purpose | Operational logging | Security auditing |
| Hook level | Application/service level | Kernel syscall level |
| Can be disabled | Yes | Requires kernel support |
| Survives syslog restart | Yes | Yes (kernel-level) |
| Required for compliance | No | Yes (PCI-DSS, STIG, CIS) |

auditd runs independently. Even if rsyslog or journald stops, auditd continues recording at the kernel level.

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

### auditd Rules

auditd rules tell the kernel what to watch:

```bash
# Watch writes to /etc/passwd
sudo auditctl -w /etc/passwd -p wa -k passwd-writes

# Watch executions of /usr/bin/sudo
sudo auditctl -w /usr/bin/sudo -p x -k sudo-exec

# Watch all writes to /etc/
sudo auditctl -w /etc/ -p wa -k etc-writes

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

---

## Part 7: rsyslog Configuration Reference

### Complete rsyslog.conf Example

```ini
# /etc/rsyslog.conf

# Modules
module(load="imuxsock")    # systemd journal
module(load="imklog")      # kernel messages

# UDP listener (remote syslog)
module(load="imudp")
input(type="imudp" port="514")

# Global directives
global(workDirectory="/var/lib/rsyslog")
global(net.timeout="10")

# Rules
authpriv.*                                              /var/log/secure
mail.*                                                  -/var/log/maillog
cron.*                                                  /var/log/cron
kern.*                                                  /var/log/kern.log
*.info;mail.none;authpriv.none;cron.none                /var/log/messages

# Forward to remote
*.* @@192.168.1.100:514
```

### Testing rsyslog Changes

```bash
# Validate configuration
sudo rsyslogd -N1

# Restart service
sudo systemctl restart rsyslog

# Check status
systemctl status rsyslog

# Check for errors
journalctl -u rsyslog --no-pager | tail -20

# Test message flow
logger -t rsyslog-test "Configuration test message"
tail -5 /var/log/syslog
```

---

## Part 8: Complete Logging Pipeline

Here is how a single action travels through a Linux logging system:

```
┌─────────────┐
│ Application │
│ (sshd, etc) │
└──────┬──────┘
       │
    syslog() call
       │
       ▼
┌─────────────┐      ┌──────────────┐
│  journald   │─────▶│   rsyslog    │
│  (binary)   │      │  (text/syslog)│
└──────┬──────┘      └──────┬──────┘
       │                   │
       ▼                   ▼
  /var/log/journal/   /var/log/syslog
                        /var/log/auth.log
                        /var/log/messages
       │
       ▼
   auditd (separate path)
       │
       ▼
  /var/log/audit/audit.log

Forwarding:
rsyslog → @192.168.1.100:514 (UDP)
rsyslog → @@192.168.1.100:514 (TCP)
```

### Verification Checklist

| Check | Command |
|-------|---------|
| journald running | `systemctl status systemd-journald` |
| rsyslog running | `systemctl status rsyslog` |
| auditd running | `systemctl status auditd` |
| journald persistent | `ls /var/log/journal/` |
| rsyslog config valid | `sudo rsyslogd -N1` |
| auditd rules active | `sudo auditctl -l` |
| Remote forwarding | Check receiving host's syslog |

---

## Part 9: Troubleshooting

| Symptom | Likely Cause | Fix |
|---------|-------------|-----|
| `journalctl` shows nothing | journald not running | `sudo systemctl start systemd-journald` |
| rsyslog not writing files | Syntax error in config | `sudo rsyslogd -N1` |
| Remote logs not arriving | Firewall blocking port 514/6514 | Open firewall port |
| auditd not recording | Rule not loaded | `sudo auditctl -l` to verify |
| Journal too large | No retention limit | Set `SystemMaxUse` in journald.conf |
| Logs missing after reboot | journald volatile storage | Set `Storage=persistent` |
| SELinux blocking rsyslog | SELinux in Enforcing mode | Check `ausearch -m avc` |

---

## Part 10: Quick Reference Card

| Task | Command |
|------|---------|
| View kernel messages | `journalctl -k -n 20` |
| View service logs | `journalctl -u sshd -n 20` |
| Follow logs live | `journalctl -f` |
| Search by tag | `journalctl -t myapp` |
| Generate test log | `logger -t test "hello"` |
| Check audit rules | `sudo auditctl -l` |
| Add audit watch | `sudo auditctl -w /etc/passwd -p wa -k passwd` |
| Search audit by key | `sudo ausearch -k passwd` |
| Check rsyslog config | `sudo rsyslogd -N1` |
| Restart rsyslog | `sudo systemctl restart rsyslog` |
| Check journal size | `journalctl --disk-usage` |
| Vacuum journal | `sudo journalctl --vacuum-size=500M` |
| View all boots | `journalctl --list-boots` |

---

## Linux Index

[Linux index](../../overview/docs/00-index.md) · [Protect administrative access and test a second session](../../security/docs/02-host.md)