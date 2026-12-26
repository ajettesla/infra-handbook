# Role-specific backup and restore drills

**Chapter 22 — Backup and recovery**

[← 21 Investigation and forensics](../../forensics/docs/forensics-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [23 Integrated lab workbook →](../../labs/docs/labs-complete.md)

**Further study:** [Backup, bare-metal and AD forest recovery](backup-bare-metal-forest.md). See the course map for prerequisites; complete the main path first if these labs require later chapters.

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Prove that a backup can restore the service. Verify contents, permissions, ownership, and successful business transaction after isolated recovery.

## Prerequisites

- One isolated member server with independent dedicated backup disk.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Server editions and first lab](../../basics/docs/01-server-basics.md).
- [Host protection and recovery](../../security/docs/security-complete.md) for baseline security context.

## Steps

**Choose the matching recovery unit.**

```mermaid
flowchart TD
    A{"What was lost?"}
    A -->|One file| B["Restore alternate file and compare hash"]
    A -->|GPO or DHCP config| C["Role-specific supported restore"]
    A -->|Boot or critical volumes| D["Bare-metal recovery"]
    A -->|AD DS or SYSVOL| E["AD-aware system-state recovery"]
    E --> F{"Whole forest compromised?"}
    F -->|Yes| G["Isolated forest recovery plan"]
    F -->|No| H["Supported DC or object recovery"]
    B --> I["Verify actual workload"]
    C --> I
    D --> I
    H --> I
    G --> I
```

A backup job can succeed yet omit the key, policy, dependency or file permissions needed for a working service. Define a recovery point objective (RPO) [maximum acceptable data loss] and recovery time objective (RTO) [maximum service outage]. Record the last verified recovery point and the time to a successful business transaction.

### 1. Start with a real file restore

1. Use an isolated member server, an independent dedicated backup disk and a separate restore directory. Confirm disk identity, free space, authorized readers and storage protection. A virtual disk on the same failing physical laptop provides limited protection.

2. Install Windows Server Backup with Server Manager or `Install-WindowsFeature Windows-Server-Backup` on the authorized lab server. Create the harmless marker below. Retain the original untouched for comparison.

3. In Windows Server Backup → Local Backup → Backup Once → Different options → Custom, include the test folder. Choose the approved separate target. Review any disk formatting notice and stop if the destination is uncertain. Run once and verify a new version.

4. Use **Recover → Files and folders** and select the recorded version. Restore to a **different empty folder** with security information when supported. Do not overwrite the source. Compare contents, timestamps, ownership, permissions and the intended test user's read access.

```powershell
$base = Join-Path $env:ProgramData ('RestoreTest-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $base -ErrorAction Stop | Out-Null
$source = Join-Path $base 'evidence.txt'
Set-Content -LiteralPath $source -Value 'Handbook file recovery' -Encoding UTF8 -NoClobber
Get-FileHash $source
(Get-Acl $source).Sddl
vssadmin.exe list writers
wbadmin.exe get status
wbadmin.exe get versions
Get-WinEvent -ListLog '*Backup*' -Force
```

```powershell
# Set this to the actual restored file after recovery
$copy = 'D:\RestoredLab\evidence.txt'
if ((Get-Item $copy -ErrorAction Stop).FullName -eq $source) { throw 'Choose a separate copy' }
if ((Get-FileHash $source).Hash -ne (Get-FileHash $copy).Hash) { throw 'Content mismatch' }
Compare-Object -ReferenceObject @((Get-Acl $source).Sddl) -DifferenceObject @((Get-Acl $copy).Sddl)
```

An inherited permission may differ at the new parent. Explain every difference. Save the backup version, target, result and elapsed time. Confirm the backup remains usable after removing only your temporary files. VSS [Volume Shadow Copy Service] coordinates point-in-time copies using application writers. A previous version on the same machine is not an independent recovery source.

### 2. Match the failure to the recovery unit

| Failure | Protect before the loss | Proof after isolated recovery |
|---|---|---|
| One deleted AD user | Review AD Recycle Bin availability and deletion retention ahead of time. Enabling it is a forest decision | In AD Administrative Center → Deleted Objects use an eligible disposable entry. Verify original SID, GUID, groups, OU and sign-in restrictions |
| Damaged member OS | Bare-metal backup includes critical boot volumes. Explicitly include required data volumes and drivers | Boot recovery media in an isolated VM with correctly sized empty disks. Compare services, data, configuration and boot state before reconnecting |
| One DC with healthy partners | Supported AD-aware backups and recovery credentials. Often a clean replacement DC is appropriate | Verify DNS, SYSVOL, NETLOGON, global catalog, role owners, secure channel and replication. A non-authoritative restore accepts newer partner changes |
| Deleted data needing authoritative recovery | Authorized system state backup at a known time and a rehearsed restore plan | An authoritative restore marks selected directory data to propagate. Authoritative SYSVOL recovery is a separate action. Use the exact version-specific forest guide |
| Forest-wide compromise or loss | Protected offline backups and a documented forest recovery process including DSRM [Directory Services Restore Mode] secrets | Isolate, establish clean recovery infrastructure, restore a trusted writable DC for the forest root first and follow the plan for each domain. Revalidate trust, secrets and replication before controlled reconnection |
| DNS | Back up AD-integrated zones with directory state. Preserve file-backed zones and separate server configuration | Compare SOA, SRV, A/AAAA/PTR, updates, forwarding and answers from each intended resolver |
| DHCP | Back up database and configuration, leases, authorization and failover design. Store credentials separately | Restore on an isolated segment without a second active responder. Check scopes, options, exclusions, leases, reservations, DNS ownership and partner state |
| GPO | GPMC backup, link and filtering inventory, WMI filters, scripts and dependencies | Restore or import to a practice policy. Recheck links, security, AD and SYSVOL versions, resultant settings and actual action |
| AD CS | CA certificate/key or supported HSM recovery, database, logs, settings, templates and publication locations | Verify chain, prior requests, CRL availability and one approved isolated enrollment. Never run two independent active copies of an issuing identity |
| AD FS | Supported configuration backup, service identity, keys or reissuance plan, TLS and token certificates, trusts, endpoints and WAP settings | Match issuer, application acceptance, external path, signing key and new audit record. Check rapid restore tool support for installed version |
| Encrypted data | Approved handling for EFS user keys, recovery agents, BitLocker recovery material and application keys | A restored file hash is insufficient. Confirm authorized decryption on a controlled system without publishing recovery material |

### 3. Inspect role backups without restoring over production

Run each block on the named role only. Use a private, newly created `$out` directory on supported protected storage with adequate capacity. Protect exports separately from source credentials and never commit them.

```powershell
# DC with a dedicated backup target verified as E: in this example
Get-Volume -DriveLetter E
wbadmin.exe get versions -backupTarget:E:
# After checking the target, storage impact and change approval
wbadmin.exe start systemstatebackup -backupTarget:E:
wbadmin.exe get versions -backupTarget:E:
```

```powershell
# GPO management workstation with GroupPolicy
Backup-GPO -All -Path $out
Get-GPOReport -All -ReportType Xml -Path (Join-Path $out 'policy-report.xml')
# DHCP server with DhcpServer
Backup-DhcpServer -Path (Join-Path $out 'DhcpDB')
Export-DhcpServer -File (Join-Path $out 'dhcp.xml') -Leases
```

A system state backup and a full bare-metal backup serve different recovery needs. Check Microsoft backup and restore events, writer health, backup verification and an actual isolated restoration. For ransomware recovery preserve evidence, identify the last clean point, rebuild the management path, follow authorized credential recovery, validate offline and stage reconnection with extra monitoring. Record the business owner's acceptance and unresolved risks.

### 4. Verify the restored service

After any isolated restore, verify the service actually works:

1. Confirm the service starts and reaches the expected state.
2. Check that dependent services are healthy.
3. Verify the intended test user can access the restored data.
4. Compare file hashes, ownership, and permissions with the original.
5. Test a business transaction that uses the restored service.
6. Record the elapsed time from restore start to successful transaction.

## Verify

- The backup disk is independent, protected, and has adequate capacity.
- A file restore produces matching content, timestamps, ownership and permissions.
- Every permission difference is explained.
- The backup version, target, result and elapsed time are recorded.
- The backup remains usable after removing temporary files.
- The restored service starts, dependencies are healthy, and a business transaction succeeds.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Restored file content mismatch | Backup incomplete, corruption, or wrong version | Compare `Get-FileHash`, check backup logs, verify the recorded version |
| Restored file permissions differ | Inherited permission at new parent, or ACL not preserved | Compare `(Get-Acl).Sddl`, check restore option for security information |
| Service starts but cannot access data | Missing permission, wrong path, or dependency not restored | Check service account, folder ACL, and dependent service state |
| DC restore fails replication | Non-authoritative restore, DNS issue, or secure channel broken | Check DNS, SYSVOL, NETLOGON, global catalog, and replication partners |
| Backup job succeeds but restore fails | Writer failure, missing dependency, or storage issue | Check `vssadmin list writers`, backup logs, and target disk health |
| Ransomware recovery incomplete | Missing clean point, compromised credentials, or untested restore | Preserve evidence, identify last clean point, rebuild management path, validate offline |

## References

- [System state backup](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/ad-forest-recovery-backing-up-system-state) · Microsoft
- [Full server backup](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-backing-up-a-full-server) · Microsoft
- [Forest recovery guidance](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-guide) · Microsoft
- [Non-authoritative domain controller recovery](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-perform-nonauthoritative-restore) · Microsoft
- [DHCP backup](https://learn.microsoft.com/en-us/powershell/module/dhcpserver/backup-dhcpserver) · Microsoft
- [DHCP export](https://learn.microsoft.com/en-us/powershell/module/dhcpserver/export-dhcpserver) · Microsoft
- [CA migration](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority) · Microsoft
- [AD FS rapid restore](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/ad-fs-rapid-restore-tool) · Microsoft
- Continue with [Measure host and collector health](#recovery-design-and-automation-beyond-a-vm-snapshot).
- [Windows course map](../../overview/docs/overview-complete.md#windows-course-map) · [Windows logging book](../../logging/docs/logging.md)# Measure host and collector health

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Compare guest and hypervisor performance at the same time. Capture a repeatable baseline before and after an agent change. Identify whether high latency comes from the host, the guest, or the collector.

## Prerequisites

- One Windows member server or workstation with access to performance counters.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Boot and performance](../../internals/docs/internals-complete.md).
- [Forwarding reliability and parser checks](../../collection/docs/collection-complete.md#forwarding-reliability-and-parser-checks) for delivery calculations.

## Steps

Use Task Manager for a quick per-process view, `resmon.exe` for file paths, disk activity and network connections, and `perfmon.exe` for a repeatable counter set. On a VM compare the guest and hypervisor at the same time. Guest disk latency can rise because a different guest is using the same physical drive.

### 1. Capture a one-minute baseline

These English counter names vary by language. Use `Get-Counter -ListSet *` to discover the installed names. Start from an authorized shell with access to performance counters. Use the same workload for the baseline and agent comparison. Save outputs privately.

```powershell
$counters = @(
    '\Processor(_Total)\% Processor Time',
    '\Memory\Available MBytes',
    '\Memory\Committed Bytes',
    '\Memory\Pages Input/sec',
    '\PhysicalDisk(_Total)\Avg. Disk sec/Read',
    '\PhysicalDisk(_Total)\Avg. Disk sec/Write',
    '\Network Interface(*)\Bytes Total/sec'
)
$samples = Get-Counter -Counter $counters -SampleInterval 2 -MaxSamples 30 -ErrorAction Stop
$samples.CounterSamples | Group-Object Path | ForEach-Object {
    $sorted = @($_.Group.CookedValue | Sort-Object)
    $stats = $sorted | Measure-Object -Minimum -Maximum -Average
    $rank = [int][Math]::Ceiling(0.95 * $sorted.Count)
    [pscustomobject]@{
        Counter=$_.Name;Samples=$stats.Count;Min=$stats.Minimum;Mean=$stats.Average
        P95=$sorted[$rank - 1];Max=$stats.Maximum
    }
}
```

P95 here is the nearest-rank 95th percentile [the value at or above 95 percent of observations]. Inspect invalid counter statuses and sample counts before comparing runs. Convert disk seconds to milliseconds by multiplying by 1,000. A read value of 0.044 means 44 ms. Compare the actual disk hosting the event log, event rate and outstanding requests. A single maximum cannot define a sustained storage issue.

### 2. Watch the right process

```powershell
# Identify collector services
Get-CimInstance Win32_Service |
    Where-Object { $_.Name -match 'splunk|otel|observiq|bindplane' } |
    Select-Object Name, State, StartName, ProcessId

# Check resource usage for those PIDs
Get-CimInstance Win32_PerfFormattedData_PerfProc_Process |
    Where-Object { $_.Name -match 'splunk|otel|observiq|bindplane' } |
    Select-Object Name, IDProcess, PercentProcessorTime, WorkingSetPrivate, IOReadBytesPerSec, IOWriteBytesPerSec

# Verify core services
Get-Service EventLog, WinRM
```

Select by verified service PID and child processes. Multiple instances can share a name. Sum per timestamp before computing minimum, average, p95 and maximum for a multi-process product. A process counter can exceed 100 percent across multiple logical CPUs. Record the processor count and normalization used. Divide working bytes by 1,048,576 for MiB. Do not compare working set with private committed bytes as if they were the same measurement.

### 3. Compare guest and host

On a virtual machine, guest metrics alone can mislead. A different guest on the same physical storage can raise latency without any change inside this VM.

1. Record the guest baseline using the counter set above.
2. On the hypervisor, check the physical disk hosting the guest virtual disk, CPU ready time, memory ballooning and network throughput for the same time window.
3. Compare the two timelines. If guest disk latency rose but the physical disk is healthy, check storage contention from other guests. If guest CPU is high but host CPU ready is low, the workload is genuinely busy inside the guest.

### 4. Persistent monitoring with Data Collector Sets

For a persistent incident create a limited Performance Monitor Data Collector Set with an explicit stop condition.

1. Open `perfmon.msc` → Data Collector Sets → User Defined → New → Data Collector Set.
2. Choose **Create manually** → Performance counter object.
3. Add the counters from step 1, plus any collector-specific counters.
4. Set the sample interval to five seconds and the duration to ten minutes.
5. Choose a restricted output directory and start the set.
6. Explicitly stop the set when the collection window ends.
7. Open the BLG [binary performance log] under Performance Monitor → Properties → Source → Log files.

Where installed, use Windows Performance Recorder for one approved, bounded trace and Windows Performance Analyzer to compare CPU, disk and process activity on a common timeline. Save the profile, duration and host conditions. Treat traces as sensitive.

### 5. Collector-specific health checks

Before tuning queue or storage settings, measure the actual delivery path.

```powershell
# Check event log channel health
Get-WinEvent -ListLog Security, System, Application |
    Select-Object LogName, IsEnabled, RecordCount, MaximumSizeInBytes,
        @{N='SizeMB';E={[math]::Round($_.FileSize / 1MB, 2)}}

# Check oldest and newest records in a channel
$oldest = Get-WinEvent -LogName Security -Oldest -MaxEvents 1
$newest = Get-WinEvent -LogName Security -MaxEvents 1
Write-Host "Oldest: $($oldest.TimeCreated)  Newest: $($newest.TimeCreated)"

# Check disk space for the log directory
Get-Volume | Where-Object DriveLetter | Select-Object DriveLetter, FileSystemLabel,
    @{N='FreeGB';E={[math]::Round($_.SizeRemaining / 1GB, 2)}},
    @{N='UsedGB';E={[math]::Round($_.Size / 1GB, 2)}}
```

Use [delivery calculations](../../collection/docs/collection-complete.md#forwarding-reliability-and-parser-checks) before changing queue or storage settings. Compare a fresh marker locally and downstream before and after the burst.

## Verify

- The baseline counter set runs without errors and produces valid samples.
- Guest and host metrics are captured for the same time window.
- Collector process PIDs are verified before reading per-process counters.
- Disk latency is converted to milliseconds and compared with the actual disk.
- A Data Collector Set has an explicit stop condition and a restricted output path.
- Event log channels show expected size, retention and record counts.

## Troubleshooting

| Symptom | Check together | Control |
|---|---|---|
| High CPU | Busy process, rule evaluation, XML rendering, signature update, host contention | Repeat with the same event mix and time window |
| Low available memory | Commit, page reads, cache and private bytes | Use RAMMap for memory distribution. A large cache can be reclaimable |
| Long delivery delays | Source clock, event rate, disk latency, backlog, errors and network throughput | Compare a fresh marker locally and downstream before and after the burst |
| Slow directory sign-in | Client DNS SRV lookup, site, clock, DC CPU, authentication time and replication | Time a repeatable `Resolve-DnsName` with `Measure-Command`. Record cache state. DNS timing alone is not logon latency |
| Service appears healthy yet no logs | Service state, active subscription, oldest available source record, newest downstream record and selection | Generate one in-scope marker and compare with an intentionally excluded event |
| Guest latency high but host healthy | Storage contention from other guests, virtual disk controller type | Compare physical disk queue from the hypervisor for the same window |

## References

- [RAMMap](https://learn.microsoft.com/en-us/sysinternals/downloads/rammap) · Microsoft
- [Windows Performance Recorder](https://learn.microsoft.com/en-us/windows-hardware/test/wpt/introduction-to-wpr) · Microsoft
- [Performance counters](https://learn.microsoft.com/en-us/windows/win32/perfctrs/about-performance-counters) · Microsoft
- [Forwarding performance](https://learn.microsoft.com/en-us/troubleshoot/windows-server/admin-development/configure-eventlog-forwarding-performance) · Microsoft
- Continue with [Investigation workbook](../../labs/docs/labs-complete.md).
- [Windows course map](../../overview/docs/overview-complete.md#windows-course-map) · [Windows logging book](../../logging/docs/logging.md)

---

## Recovery design and automation beyond a VM snapshot

| Failure | Restore unit | Evidence before and after |
|---|---|---|
| One deleted file | Versioned backup or supported VSS restore | hash/content, ACL, owner, user access |
| Damaged filesystem / disk | volume/image and separate backup | backup catalog, hardware, volume health |
| Lost member server | bare-metal recovery or rebuilt role with data restore | identity, patches, app config, DNS, authentication |
| AD object deletion | AD Recycle Bin if enabled or approved directory restore procedure | object SID/GUID and replicated attributes |
| DC loss | tested system-state/full server backups plus forest recovery plan | AD replication, DNS, SYSVOL, FSMO and sign-in |
| CA loss | CA database, protected signing key, cert, configuration and publication | chain, CRL, issuance and key custody |
| Collector outage | queues, subscription, parser and destination | marker delivered, gap measured and oldest source record |

RPO [recovery point objective] is the maximum acceptable data loss; RTO [recovery time objective] is the maximum acceptable outage. Backup interval, retention, off-host copy, immutable storage where available and verification must support them. A VM checkpoint is not a substitute for application-aware backup. Never roll back domain controllers or clustered storage casually. VSS coordinates requesters, writers and providers so supported backup operations can capture application-consistent state.

```powershell
# On an approved server with Windows Server Backup installed:
Get-WindowsFeature Windows-Server-Backup
Get-Command -Module WindowsServerBackup -ErrorAction SilentlyContinue
wbadmin.exe get versions
vssadmin.exe list writers
# Inspect schedules, not create/modify backup:
Get-ScheduledTask | Where-Object TaskName -match 'backup' | Select TaskPath,TaskName,State
```

If a backup target is offline, report inaccessible rather than no backups. Do not run restore on a live role. In a separate recovery VM test a small approved data set, verify ownership, content and expected identity with the original user, record elapsed time and known lost changes. Protect the backup and recovery keys separately. Use the role-specific procedures above; forest recovery is a planned multi-step operation, not a series of arbitrary VM reverts.

**Automation:** schedule an inventory-only job that checks newest backup catalog, destination space, backup events, and last successful restore test date. Return unknown/failed distinctly. Send a warning on stale backup or missing evidence; do not automatically delete the last good copy. Pair with [Task Scheduler](../../scheduled-tasks/docs/task-scheduler-reference.md) and [log archive operations](../../logging/docs/log-lifecycle.md).

Refs: [AD forest recovery](https://learn.microsoft.com/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-guide), [wbadmin](https://learn.microsoft.com/windows-server/administration/windows-commands/wbadmin), [VSS](https://learn.microsoft.com/windows-server/storage/file-server/volume-shadow-copy-service).

## Recovery implementation workbook

Continue to [file backup, bare-metal recovery and Active Directory forest recovery](backup-bare-metal-forest.md) for explicit backup selection, alternate restore, isolated recovery and evidence. Do not treat a successful backup as proof of recoverability.
