# Linux Logging

**Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Linux logging works differently from Windows. Windows has a single Event Log service with numbered event IDs and named channels. Linux splits logging across several independent services: the kernel ring buffer, systemd-journald, rsyslog, and auditd. Each writes to its own files or channels. The same action can appear in several places.

By the end of this book you can explain where a Linux log comes from, read it with native tools, enable auditing for selected actions, forward logs to a central collector, and investigate a missing event.

---

## Part 1: What Is Logging? Core Concepts

Before looking at any specific tool, understand what Windows and Linux share and where they differ fundamentally.

### 1.1 What Is an Event?

An **event** is one reported occurrence, such as a service starting, a file being opened, or a network packet being dropped.

### 1.2 What Is a Log Record?

A **log record** [the saved details of one event] is what you can read later. People often call both the event and the saved record an "event."

One action can produce several records on different computers. For example, when a user opens a file on a file server:

- The client computer records that the user signed in.
- The file server records that the user accessed the file.
- The domain controller may record that the user's credentials were validated.

### 1.3 What Is Logging?

**Logging** means choosing which details to record and keeping them for later. Windows does not record everything you do. Linux does not either. Each program, service, driver, or kernel component decides what it can report.

### 1.4 What Is Auditing?

**Auditing** [a record of a selected action or decision] focuses on security-relevant activity, such as file access, privilege use, and account changes. Logging records operational activity; auditing records security-relevant decisions. They overlap, but they are not the same thing.

### 1.5 What Is Telemetry?

**Telemetry** [automatically collected operational information] is data sent from a system to a collector for monitoring, analysis, or alerting. Logging and auditing feed telemetry pipelines.

### 1.6 What Is a Log Producer?

A **log producer** [component that describes and writes events] creates log records. Examples include the Linux kernel, systemd-journald, rsyslog, auditd, SSH, Nginx, and application code.

### 1.7 What Is a Log Collector?

A **log collector** [program that reads selected local data] reads logs from one or more sources and forwards them elsewhere. Examples include rsyslog, systemd-journal-remote, and SIEM agents such as Bindplane or Splunk Universal Forwarder.

### 1.8 What Is a Log Destination?

A **log destination** [where records are kept] can be an EVTX file, a text file in `/var/log/`, a binary journal file, a SIEM index, or a database.

---

## Part 2: How Programs Generate Records

Before learning where Windows and Linux store logs, understand how programs produce them.

### 2.1 Process File Descriptors

A **process** [running copy of a program] usually has file descriptors [numbered references to open input/output resources]:

- `0` — standard input
- `1` — standard output
- `2` — standard error

Writing to standard output or standard error is not the same as logging to a file. The destination depends on how the process was started and how the system is configured.

### 2.2 Application-Controlled Logging

An application knows what happened and decides what to report. A system-wide filter cannot restore a DEBUG message that the application never emitted.

Example shell application:

```bash
printf '%s\n' 'request completed'
printf '%s\n' 'request failed' >&2
printf '%s\n' 'file-only example' >> /tmp/handbook-app.log
```

The first two use process streams. The third opens a file. In an interactive shell those first two normally go to the terminal, not automatically to the journal.

### 2.3 The syslog API

The C library supplies `openlog()`, `syslog()` and `closelog()`. On a typical Linux system this sends a local syslog message to `/dev/log`. The application chooses the facility (category), severity and identifier.

```c
#include <syslog.h>
int main(void) {
    openlog("handbook-c", LOG_PID, LOG_LOCAL0);
    syslog(LOG_NOTICE, "application event: operation=read result=success");
    closelog();
    return 0;
}
```

Save as `/tmp/handbook.c` and, if a compiler is available:

```bash
cc -o /tmp/handbook-c /tmp/handbook.c
/tmp/handbook-c
sudo journalctl -t handbook-c --since '5 minutes ago' -o verbose
```

The shell equivalent:

```bash
logger -p local0.notice -t handbook-test "operation=read result=success"
sudo journalctl -t handbook-test --since '5 minutes ago' -o verbose
```

If `strace` is installed, observe how the local interface is used:

```bash
strace -e trace=socket,connect,sendto,sendmsg,write logger -t handbook-trace "trace marker"
```

Exact syscalls vary by logger build. A socket send proves submission to a local transport, not durable journal storage or remote delivery.

### 2.4 Native Journal API

An application can send structured fields rather than one free-text message. systemd provides `sd_journal_send()` and `sd_journal_print()` in libsystemd. The local collector endpoint normally includes `/run/systemd/journal/socket`.

A convenient `logger` implementation supporting `--journald` allows a shell lab:

```bash
printf 'MESSAGE=Structured lab event\nPRIORITY=5\nSYSLOG_IDENTIFIER=handbook-native\nOPERATION=READ\nRESULT=SUCCESS\n' | logger --journald
sudo journalctl -t handbook-native -o json-pretty -n 1
sudo journalctl OPERATION=READ RESULT=SUCCESS -n 5
```

`OPERATION` and `RESULT` are custom fields, not universal Linux fields. The process cannot create trusted underscore-prefixed journal fields as if it were journald.

### 2.5 Direct File and Network Output

Nginx, database servers, application frameworks and agents may use dedicated files or directly send via a network protocol. Find producer configuration first: e.g., Nginx configuration, an application framework's log handler, or an agent's own output settings.

A file-only record remains file-only until another process reads it. A network-only record may have no local copy. Always identify the producer and output mechanism.

---

## Part 3: Syslog Message Format, Facility and Severity

Syslog is both a logging convention and a protocol family. rsyslog is an implementation, not the protocol itself. journald can receive traditional local syslog messages even without rsyslog installed.

### 3.1 Syslog Facility

| Code | Facility | Intended category |
|------|----------|---------|
| 0 | kern | kernel |
| 1 | user | user applications |
| 2 | mail | mail |
| 3 | daemon | background services |
| 4 | auth | authentication/security |
| 5 | syslog | syslog service |
| 9 | cron | scheduler |
| 10 | authpriv | private authentication/security |
| 16–23 | local0–local7 | reserved for local use |

Facility is metadata assigned by the producer or collector. It is not proof of an authentic security event.

### 3.2 Severity

| Code | Name | Meaning |
|------|------|---------|
| 0 | emerg | unusable system |
| 1 | alert | immediate action |
| 2 | crit | critical |
| 3 | err | error |
| 4 | warning | warning |
| 5 | notice | notable normal event |
| 6 | info | informational |
| 7 | debug | diagnostic |

Smaller numerical values mean higher severity. The priority value (PRI) is facility × 8 + severity. `local0.notice` = 16 × 8 + 5 = 133. In a syslog wire message the prefix is `<133>`.

### 3.3 Wire Format

Illustrative traditional RFC 3164-style message:

```text
<133>Dec 26 10:00:00 client01 handbook-test: operation=read result=success
```

Illustrative RFC 5424 message:

```text
<133>1 2026-12-26T10:00:00+05:30 server01 handbook-test 1234 EVENT01 - operation=read result=success
```

RFC 5424 defines VERSION, TIMESTAMP, HOSTNAME, APP-NAME, PROCID, MSGID, structured-data and optional message. RFC 3164-style output often lacks year/time zone; format and timestamp semantics affect SIEM parsing. A local journal generally has richer process metadata than forwarded plain syslog.

TCP needs framing [how record boundaries are identified], such as newline or octet-counting. Match the receiving parser. TLS protects the transport; it does not prescribe an application-specific schema.

---

## Part 4: The Kernel Ring Buffer

The kernel produces its own records for drivers, devices, network stack, memory and boot. Kernel code uses `printk` and related macros; messages enter a bounded ring buffer [fixed space in which newer data can replace older data]. It is not a conventional append-only text file.

```text
kernel code -> printk -> kernel log buffer -> /dev/kmsg -> journald
                            +-> dmesg
```

```bash
sudo dmesg | tail -30
sudo dmesg --level=err,warn
sudo journalctl -k -b
sudo journalctl -k -p warning
cat /proc/sys/kernel/dmesg_restrict
cat /proc/sys/kernel/printk
```

`dmesg` displays the current kernel buffer. `journalctl -k` shows retained kernel records from the journal (normally current boot; choose another boot explicitly). Journal persistence and buffer overwrite explain different results. Console log level controls which messages appear on the console, not the entire set of retained messages.

Do not modify `dmesg` restrictions or clear the kernel buffer for ordinary logging tests. User-space logger messages tagged `kern` are not equivalent to a genuine kernel event.

---

## Part 5: systemd and journald Internals

### 5.1 Services versus logging

systemd is the service manager on the target distributions. systemd-journald is a separate process. When PID 1 starts a service, its unit can determine where stdout and stderr are connected. A service that calls `syslog()` may independently use `/dev/log` even if stdout goes elsewhere.

```ini
[Service]
StandardOutput=journal
StandardError=journal
SyslogIdentifier=handbook-service
```

`SyslogIdentifier` here applies to captured streams, not a tag chosen separately by an application's `syslog()` calls. Other `StandardOutput` choices include `null`, `tty` and `append:/path/to/file`.

### 5.2 journald Inputs

| Interface | Typical data |
|-----------|-------------|
| `/dev/log` (often symlink to `/run/systemd/journal/dev-log`) | traditional local syslog |
| `/run/systemd/journal/stdout` | stream output of services and `systemd-cat` |
| `/run/systemd/journal/socket` | native structured records |
| `/dev/kmsg` | kernel ring buffer |
| audit netlink socket where enabled | audit copies |

Unix sockets are local IPC [communication between processes] endpoints represented by filesystem names or other socket addressing. Datagram sockets carry message units, while stream sockets carry ordered byte streams. systemd socket units can establish endpoints before the service processes them.

```bash
systemctl list-sockets --all | grep -E 'journal|syslog'
systemctl cat systemd-journald.service
systemctl cat systemd-journald.socket
sudo ls -l /dev/log /run/systemd/journal/
sudo ss -xap | grep -E 'journal|dev-log'
```

### 5.3 How journald Processes Entries

1. Accept input through a configured interface.
2. Determine payload and source transport.
3. Attach trusted metadata where obtainable (process credentials, executable, boot, unit).
4. Apply storage, severity and rate-limit policy.
5. Store an indexed binary record when enabled.
6. Optionally forward a copy to configured secondary destinations.

### 5.4 journald Fields and Provenance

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
| `__CURSOR` | opaque [not designed for manual interpretation] journal position in exported output |
| `__REALTIME_TIMESTAMP` | journal entry realtime in microseconds |
| `__MONOTONIC_TIMESTAMP` | boot-relative timestamp in microseconds |

Underscore-prefixed fields are journal-added trusted metadata, subject to collection and attribution limits. They are not automatically available in a traditional syslog export. A user-selected `SYSLOG_IDENTIFIER` of `sshd` does not prove `sshd` actually generated a record.

### Lab: Compare Three Input Transports

```bash
logger -t handbook-socket 'event=socket'
printf 'event=stream\n' | systemd-cat -t handbook-stream
printf 'MESSAGE=event=native\nSYSLOG_IDENTIFIER=handbook-native\nPRIORITY=5\n' | logger --journald

for tag in handbook-socket handbook-stream handbook-native; do
  sudo journalctl -t "$tag" --since '5 minutes ago' -o verbose
done
```

Expected `_TRANSPORT` values: `syslog`, `stdout` and `journal` respectively, on supported standard implementations. Inspect actual fields rather than assume all are present. The three records can share message-like content but differ in how they arrived.

### Lab: Build a Real Service

```bash
sudo tee /etc/systemd/system/handbook-log.service >/dev/null <<'UNIT'
[Unit]
Description=Handbook logging demonstration

[Service]
Type=oneshot
ExecStart=/bin/sh -c 'echo "event=start"; echo "event=diagnostic" >&2'
StandardOutput=journal
StandardError=journal
SyslogIdentifier=handbook-service
UNIT
sudo systemctl daemon-reload
sudo systemctl start handbook-log.service
sudo journalctl -u handbook-log.service -o verbose -n 15
```

Observe `_SYSTEMD_UNIT`, `_TRANSPORT` and `MESSAGE`. stderr is not automatically severity err; inspect `PRIORITY` and service settings. To remove the lab, delete only this unit, then daemon-reload:

```bash
sudo rm /etc/systemd/system/handbook-log.service
sudo systemctl daemon-reload
```

---

## Part 6: Journal Storage, Reading, Configuration and Retention

### Storage Modes

| Storage | Behavior |
|---------|----------|
| `auto` | persistent if `/var/log/journal` exists; otherwise volatile |
| `persistent` | use `/var/log/journal`, with runtime fallback during early boot/unavailable disk |
| `volatile` | `/run/log/journal` |
| `none` | no local journal storage; other forwarding may still operate |

Journal directories typically contain a machine-ID subdirectory and system/user journal files. Active files end in `.journal`; archived records are managed by journal rotation. Runtime files may be moved/flushed into the persistent journal after the filesystem is mounted.

```bash
sudo systemd-analyze cat-config systemd/journald.conf
sudo journalctl --disk-usage
sudo journalctl --list-boots
sudo ls -lah /var/log/journal /run/log/journal
```

### Persistent Storage Lab

Create a new drop-in only if the filename is unused. Preserve existing site policy.

```bash
sudo mkdir -p /etc/systemd/journald.conf.d
sudo tee /etc/systemd/journald.conf.d/90-handbook.conf >/dev/null <<'CONF'
[Journal]
Storage=persistent
SystemMaxUse=256M
SystemKeepFree=512M
MaxRetentionSec=7day
RuntimeMaxUse=128M
RateLimitIntervalSec=30s
RateLimitBurst=10000
CONF
sudo systemctl restart systemd-journald
sudo journalctl --flush
sudo journalctl --disk-usage
sudo journalctl --list-boots
```

These are lab limits, not a sizing recommendation. Retention can be shorter than seven days due to storage pressure. Rate limiting suppresses excess records; limits may be adjusted by available storage and per-service settings. Inspect suppression messages. A busy producer may generate more records than journald retains.

Additional parameters: `Compress`, `Seal`, `SyncIntervalSec`, `SystemMaxFileSize`, `MaxFileSec`, `MaxLevelStore` and `MaxLevelSyslog`. Sealing requires appropriate key setup and does not substitute for access control or remote storage.

Rollback: remove only the handbook drop-in and restart journald. Previously retained records are not automatically removed. Verify effective configuration again.

### Query the Journal

```bash
sudo journalctl -n 50 --no-pager
sudo journalctl -f
sudo journalctl --since '1 hour ago' --until now
sudo journalctl -b -1                    # previous retained boot
sudo journalctl -k -b                    # kernel, current boot
sudo journalctl -u ssh.service          # Ubuntu common unit
sudo journalctl -u sshd.service         # RHEL common unit
sudo journalctl -t handbook-test
sudo journalctl _TRANSPORT=syslog
sudo journalctl _UID=0 PRIORITY=3
sudo journalctl _SYSTEMD_UNIT=ssh.service + _SYSTEMD_UNIT=sshd.service
sudo journalctl -p warning
sudo journalctl -o json-pretty -n 1
sudo journalctl -o short-iso-precise --utc -n 5
```

Different field matches are ANDed; multiple values for the same field are alternatives. The `+` operator separates OR groups. `-p warning` means warning and higher, unlike `PRIORITY=4`, which is exact notice.

### Cursors, Exports and Rotation

```bash
sudo journalctl -n 1 --show-cursor
sudo journalctl --since '10 minutes ago' -o json > /tmp/handbook-journal.jsonl
sudo journalctl --verify
```

Save a cursor and pass it to `journalctl --after-cursor` when reading subsequent events. A collector commonly maintains such a checkpoint. Journal retention can remove records before a stalled reader catches up; a cursor is not a delivery acknowledgement.

For an isolated lab, administrators can explicitly rotate journal files and vacuum archived records using `journalctl --rotate` and `--vacuum-size=500M`. Vacuuming deletes history; never use this as a routine troubleshooting step where forensic retention matters. It affects archived files, not the entire active journal.

Reading full system journals generally requires root, appropriate ACLs or membership in a suitable distribution group. Treat exported logs as sensitive.

---

## Part 7: Connecting journald to rsyslog

This is the most important boundary in the handbook.

### Path A: imuxsock, Live Socket Forwarding

```text
application -> /dev/log -> journald
                        -> /run/systemd/journal/syslog
                        -> rsyslog imuxsock -> filters/actions
```

When journald's `ForwardToSyslog=yes` and the socket receiver exists, it can pass a traditional syslog copy to the socket. On systemd systems imuxsock can receive from that provided socket. This path does not inherently replay all stored journal history and normally lacks the full structured journal field set.

Inspect rather than blindly adding module lines:

```bash
sudo grep -REn 'imuxsock|imjournal|imklog|IncludeConfig|include\(' /etc/rsyslog.conf /etc/rsyslog.d 2>/dev/null
sudo systemd-analyze cat-config systemd/journald.conf | grep -i ForwardToSyslog
systemctl status syslog.socket --no-pager
sudo ss -xap | grep '/run/systemd/journal/syslog'
```

If building a lab specifically for this path, use a journald drop-in with `[Journal] ForwardToSyslog=yes`, and ensure rsyslog loads imuxsock once with its system-socket input enabled. Restart the services as required and test. The installed distro may already configure this path.

### Path B: imjournal, Journal Reader

```text
application -> journald -> journal files -> journal API
                                       -> rsyslog imjournal
                                       -> filters/actions
```

imjournal reads journal entries and can access structured data. It does not require `ForwardToSyslog=yes`. StateFile records the journal cursor. Typical configuration fragment (do not duplicate an existing module; validate availability and working directory):

```rsyslog
module(load="imjournal"
       StateFile="imjournal.state"
       PersistStateInterval="100")
```

Its checkpoint helps resume reading after restart but does not guarantee that every forwarded message is committed remotely. Restart/replay and expired journal history can cause duplicates or gaps. The module has its own rate-limit settings as well.

### Choosing a Path

| Factor | imuxsock | imjournal |
|--------|----------|-----------|
| Source | live Unix socket | journal API |
| Requires `ForwardToSyslog` | for journald socket forwarding | no |
| Journal history | not a history reader | can resume retained records |
| Structured journal fields | limited | available via journal metadata mapping |
| Typical consideration | simplicity/live forwarding | richer context/checkpoint |

Do not enable both for the same stream without a deliberate deduplication strategy. Some distributions use additional inputs for distinct data, such as imuxsock for private sockets or imklog for kernel messages. A duplicate kernel stream can arise if imklog and journal import ingest the same events. Actual defaults depend on distribution and package configuration.

### Prove the Connection

```bash
marker="journal-route-$(date +%s)"
logger -p user.notice -t handbook-route "$marker"
sudo journalctl -t handbook-route --since '5 minutes ago' | grep -F "$marker"
sudo grep -F "$marker" /var/log/syslog /var/log/messages 2>/dev/null
```

A match in both destinations proves two observations, not which rsyslog input is responsible. To prove the route, inspect active inputs, effective journal configuration and the output rule. In a controlled VM, use one input path at a time and repeat with a fresh marker.

---

## Part 8: rsyslog Configuration Language and Processing Model

rsyslog functions like a log router. Think of a Bindplane pipeline: source -> processing -> destination. rsyslog expresses that flow with inputs, rulesets, filters, templates, actions and queues.

```text
Input module -> input instance -> bound ruleset -> filters
                                      -> template -> action queue -> output
                                      -> second action (optional)
                                      -> stop (optional)
```

### Modules versus Instances

| Module | Role |
|--------|------|
| imuxsock | local socket input |
| imjournal | journal reader |
| imklog | kernel log input |
| imfile | text file input |
| imudp | UDP listener |
| imtcp | TCP/TLS listener |
| omfile | file output |
| omfwd | network syslog forwarding |
| impstats | internal rsyslog metrics |

Loading `imtcp` makes it available. It does not create a port listener until an `input()` instance is configured. Similarly, `omfwd` is an output action and does not listen on a port.

### Configuration Inspection

```bash
rsyslogd -v
sudo cat /etc/rsyslog.conf
sudo ls -l /etc/rsyslog.d/
sudo rsyslogd -N1
```

The main file usually loads distribution drop-ins with an `include()` or legacy `$IncludeConfig` statement. Read where it occurs: rules before or after the include can change outcomes. Use numeric file prefixes to control order within matching includes. Avoid replacing the entire main file on a configured host.

Install if needed:

```bash
# Ubuntu
sudo apt update
sudo apt install rsyslog
# RHEL
sudo dnf install rsyslog
# both
sudo systemctl enable --now rsyslog
```

### Legacy Syntax

```rsyslog
authpriv.*                  /var/log/secure
local0.notice               /var/log/handbook-notices.log
local0.=notice              /var/log/handbook-exact.log
*.info;mail.none;authpriv.none;cron.none /var/log/messages
```

A selector has `facility.priority` and an action. `notice` matches notice and more severe messages, but `=notice` is exact notice. `none` excludes a facility from that particular selector, not all processing. Multiple matching rules can write the same record to multiple files. A leading `-` on a legacy file action disables per-message syncing; it is not a promise about whether all writes are asynchronous or durable.

### RainerScript

```rsyslog
if $syslogfacility-text == "local0" and $syslogseverity <= 5 then {
    action(type="omfile" file="/var/log/handbook-local0.log")
}
```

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

### Filters and Rule Order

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

### Queue Tuning

```rsyslog
action(type="omfile" file="/var/log/handbook.log"
       queue.type="LinkedList"
       queue.filename="handbook_q"
       queue.maxDiskSpace="512m"
       queue.saveOnShutdown="on"
       action.resumeRetryCount="-1")
```

### Transport Failover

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

## Part 9: Local Routing and File Collection

Use unique filenames. The examples in this chapter are additive drop-ins, not replacements for `/etc/rsyslog.conf`. Run `sudo rsyslogd -N1` before restarting; if validation fails, remove the newly added file and correct it. Check permissions and existing config first.

### Lab 9A: route messages by facility, severity and program

Create `/etc/rsyslog.d/20-handbook-local.conf`:

```rsyslog
if $syslogfacility-text == "local0" then {
    action(type="omfile" file="/var/log/handbook-local0.log")
}
if $syslogfacility-text == "local0" and $syslogseverity <= 4 then {
    action(type="omfile" file="/var/log/handbook-warning.log")
}
if $programname == "handbook-test" and $msg contains "result=fail" then {
    action(type="omfile" file="/var/log/handbook-fail.log")
}
```

```bash
sudo rsyslogd -N1 && sudo systemctl restart rsyslog
logger -p local0.info -t handbook-test "case=A result=ok"
logger -p local0.warning -t handbook-test "case=B result=fail"
logger -p local1.warning -t handbook-test "case=C result=fail"
sudo grep 'case=' /var/log/handbook-{local0,warning,fail}.log
```

Expected independent checks:

| Record | local0 file | warning file | fail file |
|--------|-------------|--------------|-----------|
| A | yes | no | no |
| B | yes | yes | yes |
| C | no | no | yes |

A catch-all distro rule may also receive these records. Undo: remove the drop-in and restart after validation. Preserve test logs unless cleanup is explicitly intended.

### Lab 9B: write only to a custom file

If you intentionally want selected messages to bypass subsequent default rules, a drop-in loaded before those rules can use:

```rsyslog
if $programname == "handbook-exclusive" then {
    action(type="omfile" file="/var/log/handbook-exclusive.log")
    stop
}
```

Test with `logger -t handbook-exclusive`. A matching entry can still exist in the journal because journald processed it before rsyslog. `stop` affects rsyslog processing only.

### Lab 9C: collect a file that does not enter journald

```bash
sudo install -d -m 0755 /var/log/handbook-app
sudo touch /var/log/handbook-app/access.log
sudo chmod 0644 /var/log/handbook-app/access.log
```

Use harmless lab data only; production logs often need stricter permissions. Ensure rsyslog can read the file and write its state directory. Create `25-handbook-file.conf` (load `imfile` only once):

```rsyslog
module(load="imfile")

ruleset(name="handbook_file_ingest") {
    action(type="omfile" file="/var/log/handbook-collected.log")
}

input(type="imfile"
      File="/var/log/handbook-app/access.log"
      Tag="handbook-app:"
      Facility="local2"
      Severity="info"
      PersistStateInterval="100"
      Ruleset="handbook_file_ingest")
```

```bash
sudo rsyslogd -N1 && sudo systemctl restart rsyslog
printf 'event=direct-file marker=%s\n' "$(date +%s)" | sudo tee -a /var/log/handbook-app/access.log
sudo tail /var/log/handbook-collected.log
```

This teaches a new path, not a journal route. imfile assigns facility and severity; they may not reflect the application's real level. It tracks progress with state files in the rsyslog working directory. Multiline entries, rotation, file truncation and restart can affect boundaries and delivery. Never monitor the same file that the selected action writes, or a feedback loop can occur.

### File Rotation and Permissions

A conventional text file grows until a producer or logrotate manages it. logrotate typically renames old files, creates a fresh file and signals the writer so it reopens the path. `copytruncate` can lose or duplicate records around the copy/truncate boundary. Inspect the distro rsyslog rotation policy before creating one.

```bash
sudo cat /etc/logrotate.conf
sudo ls /etc/logrotate.d/
sudo logrotate -d /etc/logrotate.conf
sudo ls -l /var/log/handbook*
```

A separate lab rotation policy (adjust owner/group to the actual writer, add only if not otherwise matched):

```conf
/var/log/handbook-local0.log /var/log/handbook-warning.log /var/log/handbook-fail.log {
    weekly
    rotate 4
    compress
    missingok
    notifempty
    sharedscripts
    postrotate
        /bin/systemctl kill -s HUP rsyslog.service >/dev/null 2>&1 || true
    endscript
}
```

Verify existing file mode and ownership behavior after rotation. Journal retention and auditd retention are configured separately. Do not use generic logrotate to manage journal binaries.

---

## Part 10: Remote Collection: Client versus Server Configuration

For a working lab use two VMs on an isolated private network. Example addresses: client `192.168.56.11`, receiver `192.168.56.12`. Replace with actual addresses. Avoid exposing unencrypted listeners outside the lab.

```text
VM 1 (sender)                         VM 2 (receiver)
producer -> local log input           imudp/imtcp listener
    -> ruleset -> omfwd ----network----> receiver ruleset
                                             -> omfile
                                             -> optional onward action
```

Each machine needs its own rsyslog configuration. A listener and an output are not the same thing. Think of Bindplane endpoint collectors and gateway collectors: their roles and deployed configurations differ even if they appear together in a UI diagram.

### Receiver Configuration: UDP and TCP into Separate Paths

On VM 2 create `/etc/rsyslog.d/30-handbook-receiver.conf`. Load each module once; use alternate unused lab ports if 514 is already assigned.

```rsyslog
module(load="imudp")
module(load="imtcp")

ruleset(name="handbook_udp") {
    action(type="omfile" file="/var/log/handbook-remote-udp.log")
}
ruleset(name="handbook_tcp") {
    action(type="omfile" file="/var/log/handbook-remote-tcp.log")
}

input(type="imudp" address="192.168.56.12" port="514"
      ruleset="handbook_udp")
input(type="imtcp" address="192.168.56.12" port="514"
      ruleset="handbook_tcp")
```

UDP and TCP can use the same port number because they are different transport protocols.

```bash
sudo rsyslogd -N1 && sudo systemctl restart rsyslog
sudo ss -lunp | grep ':514'
sudo ss -ltnp | grep ':514'
sudo journalctl -u rsyslog --since '5 minutes ago'
```

Permit only the private lab client/network in your active firewall. For Ubuntu with UFW enabled, for example:

```bash
sudo ufw allow from 192.168.56.11 to any port 514 proto tcp
sudo ufw allow from 192.168.56.11 to any port 514 proto udp
```

On RHEL with firewalld, inspect active zones and apply limited rules to the actual lab zone, not a broad public exposure. For SELinux, inspect AVC denials and permitted syslog ports, not disable enforcement.

### Direct Network Test (bypasses sender rsyslog)

From VM 1:

```bash
logger --udp --server 192.168.56.12 --port 514 -p local0.notice -t handbook-wire "transport=udp marker=wire-test"
logger --tcp --server 192.168.56.12 --port 514 -p local0.notice -t handbook-wire "transport=tcp marker=wire-test"
```

On VM 2:

```bash
sudo grep -F wire-test /var/log/handbook-remote-{udp,tcp}.log
```

This tests the network and receiver. It does not prove the sender's local rsyslog forwarding is configured.

### Sender Configuration: filter and forward

On VM 1 create `/etc/rsyslog.d/35-handbook-forward.conf`:

```rsyslog
if $programname == "handbook-forward" then {
    action(type="omfwd"
           target="192.168.56.12" port="514" protocol="tcp"
           template="RSYSLOG_SyslogProtocol23Format"
           queue.type="LinkedList"
           queue.filename="handbook_fwd"
           queue.maxDiskSpace="512m"
           queue.saveOnShutdown="on"
           action.resumeRetryCount="-1")
}
```

Check that rsyslog's global `workDirectory` exists and is writable, and queue filename is unique. The queue can spill to disk under pressure and save pending work on orderly shutdown; it is not an assurance of zero loss. Use a dedicated action queue to isolate delays from other actions. For UDP, change `protocol` to `udp` in a separate experiment; UDP cannot detect most network delivery failures.

```bash
sudo rsyslogd -N1 && sudo systemctl restart rsyslog
marker="sender-forward-$(date +%s)"
logger -p local0.notice -t handbook-forward "$marker"
sudo journalctl -t handbook-forward --since '5 minutes ago'
```

Check the exact marker on VM 2. For legacy configuration, `*.* @host:514` is UDP and `*.* @@host:514` is TCP. Neither syntax alone configures encryption. Avoid forwarding all messages until volume, loops and data-classification requirements have been reviewed.

### Receiver Routing: separate by source and application

Replace the TCP ruleset for a separate exercise, rather than defining it twice:

```rsyslog
template(name="HandbookRemotePath" type="string"
         string="/var/log/handbook-remote/%fromhost-ip:::secpath-replace%/messages.log")
ruleset(name="handbook_tcp") {
    action(type="omfile" dynaFile="HandbookRemotePath"
           createDirs="on" dirCreateMode="0750" fileCreateMode="0640")
    if $programname == "sshd" then {
        action(type="omfile" file="/var/log/handbook-remote-ssh.log")
    }
}
```

Dynamic paths need safe pathname handling, controlled permissions, rotation and cardinality [number of distinct directories/files] limits. Use peer IP here for a straightforward lab; forwarded events behind a gateway share its peer IP, so route by authenticated identity or validated original host fields in production.

### Collect and Forward at Once

A dedicated ruleset can run both `omfile` and `omfwd` actions. Add a unique onward action to the receiving ruleset with its own queue and next-hop address. Do not point it back to VM 1 or ingest its own destination file. This is the basis of a syslog gateway.

Rollback: remove created sender/receiver drop-ins, validate, restart, revert exact firewall rules added, and retain lab evidence as appropriate.

---

## Part 11: Reliable Transport, TLS and Operational Limits

### What Transport Proves

| Mechanism | Delivery properties |
|-----------|---------------------|
| UDP | datagrams; no connection or delivery confirmation |
| TCP | ordered byte stream while connected; congestion/backpressure |
| TLS over TCP | encryption and peer authentication when correctly configured |
| RELP (additional module/protocol) | application-level acknowledgements between compatible peers |

TCP ACK means bytes were acknowledged by the remote TCP stack, not proof a SIEM indexed the event. RELP improves delivery tracking at compatible peers but is not end-to-end SIEM indexing proof either.

### TLS: Mutually Authenticated Configuration Outline

TLS needs a CA trust chain, a receiver certificate with DNS SAN matching its identity, a sender certificate if mutual authentication is required, corresponding protected private keys, the appropriate rsyslog TLS driver and matching framing. Use organization-managed PKI or a dedicated lab CA. Do not disable peer verification.

Both endpoints must have the GnuTLS rsyslog plugin installed, commonly `rsyslog-gnutls` on Ubuntu and RHEL (verify package availability). Example names: `collector.lab` and `client.lab`. Place suitable CA/cert/key files in protected paths accessible to the service. The following fragment uses `gtls`; validate installed module/version and certificate policy before running.

Receiver: `/etc/rsyslog.d/36-handbook-tls-receiver.conf`:

```rsyslog
# Add to the existing global configuration without conflicting duplicate settings.
global(DefaultNetstreamDriverCAFile="/etc/rsyslog.d/tls/ca.pem"
       DefaultNetstreamDriverCertFile="/etc/rsyslog.d/tls/receiver.pem"
       DefaultNetstreamDriverKeyFile="/etc/rsyslog.d/tls/receiver-key.pem")

# Load imtcp once. If already loaded, merge its module-level setup as appropriate.
module(load="imtcp")

ruleset(name="handbook_tls") {
    action(type="omfile" file="/var/log/handbook-remote-tls.log")
}
input(type="imtcp" port="6514"
      address="192.168.56.12"
      StreamDriver.Name="gtls" StreamDriver.Mode="1"
      StreamDriver.AuthMode="x509/name"
      PermittedPeer="client.lab"
      ruleset="handbook_tls")
```

Sender: `/etc/rsyslog.d/36-handbook-tls-sender.conf`:

```rsyslog
global(DefaultNetstreamDriverCAFile="/etc/rsyslog.d/tls/ca.pem"
       DefaultNetstreamDriverCertFile="/etc/rsyslog.d/tls/client.pem"
       DefaultNetstreamDriverKeyFile="/etc/rsyslog.d/tls/client-key.pem")

if $programname == "handbook-tls" then {
    action(type="omfwd" target="collector.lab" port="6514" protocol="tcp"
           StreamDriver="gtls" StreamDriverMode="1"
           StreamDriverAuthMode="x509/name"
           StreamDriverPermittedPeers="collector.lab"
           template="RSYSLOG_SyslogProtocol23Format"
           queue.type="LinkedList" queue.filename="handbook_tls_fwd"
           queue.saveOnShutdown="on" action.resumeRetryCount="-1")
}
```

On both hosts validate `rsyslogd -N1`, restart, inspect service logs. Resolve `collector.lab` to the receiver. Use restricted TCP firewall rule for 6514, then:

```bash
logger -p local0.notice -t handbook-tls "tls-marker-$(date +%s)"
```

Verify the receiver's TLS file and check service messages for handshake errors. In a disposable lab, an incorrect peer-name setting should prevent successful TLS delivery; restore the correct setting before further testing. A socket on port 6514 alone does not establish TLS. Use compatible version-specific rsyslog TLS documentation if any parameter fails validation. The TLS example is documentation-reviewed, not executed.

### Queues and Availability

- Main queue accepts input before default processing.
- A named ruleset may have its own queue.
- Action queues isolate a slow destination.
- Disk-assisted queues use memory plus disk under configured conditions; disk-only storage and sync policies are separate choices.
- `maxDiskSpace`, queue capacity, retry limits, disk availability, shutdown and crash behavior all affect potential loss.
- A stalled sender can queue data; journal/file retention can still delete upstream unread data.
- Retrying after uncertain delivery may duplicate events.
- UDP cannot reliably notify a sender that a receiver dropped a datagram.

Plan capacity from measured input rate and outage duration. Example: 2 MB/s × 600 seconds = 1.2 GB of input bytes before queue overhead; this is not enough information to determine exact disk requirements.

### Observe Internal Status

```bash
sudo journalctl -u rsyslog --since '15 minutes ago'
sudo ss -tnp
df -h /var/log
df -i /var/log
sudo ls -lah /var/spool/rsyslog /var/lib/rsyslog 2>/dev/null
```

rsyslog `impstats` can emit module/queue counters. In a lab, if not already loaded:

```rsyslog
module(load="impstats" interval="60" severity="7"
       log.syslog="off" log.file="/var/log/handbook-impstats.log")
```

Monitor queue size, enqueue and discard/suspend counters that exist in your version. A rising queue may indicate unavailable or slow destination, not more produced events. For a reliability test, stop the disposable receiver, send numbered records, observe the sender queue, restart the receiver, compare unique IDs and duplicates. Do not deliberately disrupt a production collector.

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

### Install and examine

```bash
# Ubuntu
sudo apt install auditd
# RHEL
sudo dnf install audit
# inspect on either host
sudo systemctl status auditd --no-pager
sudo auditctl -s
sudo auditctl -l
```

Enable service using the distribution's supported lifecycle commands. RHEL 9 recommends the service `auditd` start/stop/restart commands for signal attribution; `systemctl enable` and `status` can still be used. An audit-enabled kernel and privileges are required; containers may lack them.

```bash
sudo systemctl enable auditd
# Ubuntu if service isn't started
sudo systemctl start auditd
# RHEL if service isn't started
sudo service auditd start
```

`auditctl -s` reveals enabled state (2 means immutable until reboot), daemon PID, lost records, backlog and policy settings. If existing audit policy is immutable, do not try to bypass it; perform rules labs in an independent VM.

### Record Types and Grouping

A single audit event can contain `SYSCALL`, `PATH`, `CWD` and `PROCTITLE` records. Group by host and audit event identifier: `msg=audit(timestamp:serial)`. It is not appropriate to treat each line as a separate attack.

Illustrative, shortened event (not copied from a host):

```text
type=SYSCALL msg=audit(1798260000.123:501): arch=c000003e syscall=257 success=yes exit=3 auid=1000 uid=0 euid=0 pid=2121 exe="/usr/bin/touch" key="handbook_write"
type=CWD msg=audit(1798260000.123:501): cwd="/tmp"
type=PATH msg=audit(1798260000.123:501): item=0 name="/tmp/handbook-audit/demo" nametype=NORMAL
```

`SYSCALL` describes operation and result; `PATH` shows affected objects; `CWD` supplies working directory; `PROCTITLE` and `EXECVE` may supplement process information. syscall numbers and arguments depend on architecture. `ausearch -i` interprets encoded fields and identifiers where possible.

| Field or record | Use |
|-----------------|-----|
| `auid` | login audit UID; tracks original login identity if set |
| `uid`/`euid` | real/effective UID at operation |
| `ses` | audit session |
| `pid`/`ppid` | process IDs |
| `exe`/`comm` | executable and command name |
| `success`/`exit` | syscall outcome |
| `key` | administrator-assigned audit rule tag |
| `USER_AUTH` | authentication-stage audit event |
| `USER_LOGIN` | login outcome where emitted |
| `USER_START`/`USER_END` | session start/end where emitted |
| `USER_ACCT` | account validation |
| `CONFIG_CHANGE` | audit configuration change |
| `AVC` | SELinux access decision |

`auid` can be unset for system services (often displayed as `4294967295`). UID 0 by itself does not identify who performed an action through `sudo`.

### Install and examine

```bash
# Ubuntu
sudo apt install auditd
# RHEL
sudo dnf install audit
# inspect on either host
sudo systemctl status auditd --no-pager
sudo auditctl -s
sudo auditctl -l
```

Enable service using the distribution's supported lifecycle commands. RHEL 9 recommends the service `auditd` start/stop/restart commands for signal attribution; `systemctl enable` and `status` can still be used. An audit-enabled kernel and privileges are required; containers may lack them.

```bash
sudo systemctl enable auditd
# Ubuntu if service isn't started
sudo systemctl start auditd
# RHEL if service isn't started
sudo service auditd start
```

`auditctl -s` reveals enabled state (2 means immutable until reboot), daemon PID, lost records, backlog and policy settings. If existing audit policy is immutable, do not try to bypass it; perform rules labs in an independent VM.

---

## Part 13: Audit Rules, Persistence and Investigation

### Rule Model

A rule specifies a filter list, action and conditions. For example, `always,exit` applies an audit decision at syscall exit. File/path, architecture, UID, syscall name, permission category and other conditions select activity.

For compatibility old watch syntax uses `-w path -p permissions -k key`. In this context `a` means attribute changes (e.g., ownership/mode), not append. `r`=read, `w`=write, `x`=execute. Modern syscall-form rules are preferred for new policy.

### Safe lab: track writes to a disposable file

```bash
sudo mkdir -p /tmp/handbook-audit
sudo touch /tmp/handbook-audit/demo
sudo auditctl -w /tmp/handbook-audit/demo -p wa -k handbook_write
printf 'test\n' | sudo tee -a /tmp/handbook-audit/demo
sudo chmod 0600 /tmp/handbook-audit/demo
sudo ausearch -k handbook_write -ts recent -i
sudo auditctl -W /tmp/handbook-audit/demo -p wa -k handbook_write
```

Delete the same exact rule by its path and conditions, not by writing `-W handbook_write`. Check `auditctl -l` after cleanup. Do not run `auditctl -D` on operational systems; it deletes existing loaded rules.

**Proves:** a configured file modification or attribute change can generate correlated audit records. **Does not prove:** logging of every file or forwarding to SIEM.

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