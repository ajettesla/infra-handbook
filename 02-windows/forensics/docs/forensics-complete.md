# Windows Forensics: Evidence Collection and Analysis

**Chapter 21 — Investigation and forensics**

[← 20 Detection engineering](../../detections/docs/detections-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [22 Backup and recovery →](../../recovery/docs/recovery-complete.md)

> **Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

This chapter provides a complete guide to Windows forensics, from preserving the minimum useful set of evidence to understanding file systems and selecting tools with specific questions. Learn how to reconstruct a Windows event without overstating the evidence, build ordered timelines and work with file systems, registry hives and other forensic sources.

## Goal

Reconstruct a Windows event without overstating the evidence. Distinguish what the records prove from what remains possible, and identify where a missing result first disappears.

## Prerequisites

- One Windows member server or workstation with an authorized evidence directory.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Windows logging book](../../logging/docs/logging.md).

## 1. Preserve the Minimum Useful Set

**Evidence path from source to analysis copy.**

```mermaid
flowchart TD
    A["Authorized scope and acquisition plan"] --> B["Record host, time and tool"]
    B --> C["Collect approved volatile and persistent evidence"]
    C --> D["Hash exported artifacts"]
    D --> E["Secure original evidence and record custody"]
    E --> F["Create working copy"]
    F --> G["Timeline and correlation"]
    G --> H["Report conclusions, uncertainty and evidence IDs"]
```

### 1. Record Case Minimum Information

1. Record case owner, scope, source computer, original timezone, UTC offset, clock health, relevant user SID, suspected time and collection method. A reported local time is ambiguous around daylight saving changes.
2. Check retention and potential rollover. Preserve time-sensitive logs and obtain specialist approval for any live response or memory acquisition. Dumps, hibernation data, browser history and transcripts can contain secrets.
3. Use a fresh restricted evidence directory. Export selected logs in native format and compute hashes. Preserve originals separately, track access and work on copies. Document gaps, tool versions and every transformation.
4. Build an ordered timeline with original time, converted UTC, provider, channel, record number, user, host, object and source file. Keep event time and collection time in separate columns.

```powershell
# On a permitted lab host. Use a new private $out folder.
$dest = Join-Path $out 'System-last-hour.evtx'
if (Test-Path $dest) { throw 'Choose a new file' }
wevtutil.exe epl System $dest '/q:*[System[TimeCreated[timediff(@SystemTime) <= 3600000]]]'
if ($LASTEXITCODE -ne 0) { throw 'Event export failed' }
Get-FileHash -LiteralPath $dest -Algorithm SHA256
Get-WinEvent -Path $dest -Oldest -MaxEvents 5 |
    Select-Object TimeCreated,MachineName,ProviderName,Id,RecordId
```

The hash checks whether the copy changed later. It cannot prove the source was complete or accurate. For a specific event use [single-record export](../../logging/docs/logging.md#56-prove-delivery-from-source-to-detection).

### 2. Evidence by Question

| Evidence | Possible contribution | Important limit |
|---|---|---|
| **Prefetch** under Windows\Prefetch | Application launch history and referenced files on supported systems | Availability, retention and configuration vary. Pair with 4688 or Sysmon 1 |
| **Amcache and Shimcache** | Program inventory, compatibility and file metadata | A recorded path alone cannot prove execution by a particular user |
| **UserAssist, BAM and DAM** | Per-user Shell or background activity on supported builds | Coverage differs by launch method, OS and retention |
| **SRUM** [System Resource Usage Monitor] | Historical per-app resource and network usage | A usage interval cannot identify the transferred content |
| **Recent items, Jump Lists and LNK shortcuts** | A user profile's association with a path, volume or application | A shortcut can remain after the target moved or disappeared |
| **ShellBags** | Folder browsing and view state | Folder visibility cannot prove every contained file was read |
| **Windows Timeline or activity databases** | Historical activity on supported older builds | Often unavailable on current builds. Do not make it a required source |
| **Recycle Bin** | Original path, per-user deletion metadata and retained content | Network, application and permanent deletions may bypass it |
| **Browser and download history** | Profile, URL, destination and approximate download time | Sync, private browsing and cleanup complicate user attribution |
| **Mark of the Web (MOTW)** | Zone.Identifier alternate data stream can show download origin context | Streams may be absent after copying or conversion. Absence cannot prove local creation |
| **PowerShell history and transcripts** | Interactive text and selected input/output | History can omit scripts or record unsuccessful commands. Protect secrets |
| **Registry hives and transaction logs** | Configuration, profile and persistence evidence | Last write usually applies to a key. Use 4657, 4670 or endpoint evidence for the operation |
| **NTFS MFT** [Master File Table] | File record, names, timestamps, attributes and file references | Multiple names or reused records require full file reference and timeline |
| **USN change journal** | Volume-level changes including create, rename and delete reasons | Bounded history. It lacks reliable full actor attribution |
| **Event logs, task definitions and service entries** | User, process, configuration and execution evidence | A registered task or installed service need not have run |
| **VSS and independent backups** | Compare versions at known times | Snapshot age and exclusions matter. A snapshot can share the failed disk |
| **USB, network profiles and wireless** | Device arrival, network association, DHCP and related times | Neither a connected device nor a network profile proves a transfer |
| **Windows Error Reporting and crash dumps** | Faulting process, module, crash context | A crash is not proof of compromise |
| **Memory, page file and hibernation** | Potential runtime context with stale fragments | Highly sensitive, version-dependent and incomplete. Use authorized forensic handling only |

### 3. Understand the File Beneath the Path

NTFS provides access lists, multiple data streams, hard links and journaling. ReFS capabilities vary by Windows release and workload. FAT32 and exFAT are common on removable media and do not preserve NTFS security and stream semantics. A hard link names the same file record on one volume. A symbolic link points to another path. A junction redirects a directory through a reparse point [filesystem redirection metadata]. Inspect the target before recursive collection. Hidden or System attributes affect display independently of access rights.

```powershell
# Disposable local file from the recovery exercise, not original incident media
Get-Item -LiteralPath $source -Force |
    Select-Object FullName,Length,Attributes,CreationTimeUtc,LastWriteTimeUtc,LinkType,Target
Get-Item -LiteralPath $source -Stream *
Get-Acl -LiteralPath $source | Select-Object Owner,AreAccessRulesProtected
fsutil.exe hardlink list $source
fsutil.exe usn queryjournal C:
```

Use NTFS and the correct volume. The journal query reads configuration. It does not enable a missing journal. Compare the [before and restored copy](../../recovery/docs/recovery-complete.md), including owner, inheritance and streams. A default stream hash does not cover every alternate stream.

### 4. Select a Tool with a Specific Question

| Need | Starting point |
|---|---|
| Logs and policy | Event Viewer, Get-WinEvent, wevtutil and auditpol. Use Hayabusa or Chainsaw with reviewed rules on copied EVTX files. Confirm every hit in original XML |
| Process and resource use | Process Explorer for owner, tree and loaded modules. Process Monitor for a bounded file or Registry trace. Handle for current open references, RAMMap for memory usage |
| Startup and file trust | Autoruns for startup inventory, Sigcheck for signature and file details, AccessChk for permission checks. Avoid changing entries while collecting |
| Network and performance | TCPView for current endpoints, Sysmon for selected history, Wireshark and Pktmon for authorized captures, Windows Performance Recorder and Analyzer for time-based activity. These replace many retired Message Analyzer workflows |
| Offline analysis | KAPE for approved evidence collection, Eric Zimmerman tools for matching formats, Velociraptor for scoped endpoint queries, Volatility for approved memory images and timeline tools for comparison. Validate each parser on a known sample |

### 5. Worked Investigation

A file path appears in a browser download and Sysmon 11 at 09:01. At 09:03 the same path appears in 4688. A USB device appears at 09:05. That supports a download, a process launch and device arrival. It leaves the proposed copy unresolved. Compare file identity, logged-on session, device mapping and an actual write on the removable volume. Check whether a software installer or a redirected path explains the evidence.

Record observation, source, confidence, missing data, competing explanation, scope, approved response and follow-up. Preserve the original before containment where incident procedure permits. Escalate an active incident through the response owner. Never treat an automatic tool label alone as proof of user intent.

## Verify

- The evidence directory is fresh, restricted and documented with tool versions.
- Exported logs have computed hashes and preserved originals.
- The timeline separates event time from collection time and converts to UTC.
- Each evidence source is paired with its important limit.
- File inspection covers attributes, streams, ACLs and hard links.
- The worked investigation distinguishes what the records prove from what remains possible.
- Missing data and competing explanations are recorded.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Prefetch empty or missing | Feature disabled, retention expired, or system configured differently | Check `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters`, compare 4688 or Sysmon 1 |
| No 4688 for a known launch | Process Creation auditing not enabled | `auditpol /get /subcategory:"Process Creation"`, check command-line capture policy |
| USB event but no file copy evidence | Device arrival alone does not prove transfer | Compare SRUM, USN journal, and actual write on the removable volume |
| Browser history shows download but no execution | Download alone does not prove launch | Compare Prefetch, Amcache, 4688, and Sysmon 1 for the same path |
| Timeline has duplicate or conflicting records | Multiple sources with different clocks or collection times | Compare UTC conversion, source timestamps, and collection method |
| Tool label claims compromise but evidence is weak | Automatic classification without corroboration | Verify each claim against original XML, check competing explanations |

## Sources and Next Steps

- [SANS Windows forensic analysis poster](https://www.sans.org/posters/windows-forensic-analysis) · SANS
- [Windows execution evidence](https://docs.velociraptor.app/docs/forensic/evidence-of-execution/) · Velociraptor
- [Prefetch interpretation](https://docs.velociraptor.app/artifact_references/pages/windows.forensics.prefetch/) · Velociraptor
- [File streams](https://learn.microsoft.com/en-us/windows/desktop/FileIO/file-streams) · Microsoft
- [Change journals](https://learn.microsoft.com/en-us/windows/desktop/FileIO/change-journals) · Microsoft
- [Autoruns](https://learn.microsoft.com/en-us/sysinternals/downloads/autoruns) · Microsoft
- [Process Explorer](https://learn.microsoft.com/en-us/sysinternals/downloads/process-explorer) · Microsoft
- [Windows course map](../../overview/docs/overview-complete.md#windows-course-map) · [Windows logging book](../../logging/docs/logging.md)

---

*This chapter consolidates evidence preservation, file system forensics, tool selection and worked investigations into one complete guide for incident response and analysis.*

---

## Evidence acquisition, live tools and durable provenance

Decide the question before acquisition: current activity, historical record, file metadata, configured persistence, or network state. Volatile [lost as the system changes] information may disappear during acquisition; every live command changes some state. Preserve original evidence and work on verified copies under authorization.

| Evidence | Native acquisition / view | Caution |
|---|---|---|
| EVTX | wevtutil epl; Get-WinEvent -Path | source channel/host, no clear; message resources may differ |
| Current process/network | Get-Process, tasklist /svc, Get-NetTCPConnection | PID reuse; no previous connections guaranteed |
| Services/tasks | Get-CimInstance Win32_Service; Export-ScheduledTask | definitions may contain secrets |
| Registry | targeted read of allowed path, supported export | avoid protected account hives and credentials |
| Files | Get-Item, Get-FileHash, Get-Acl | times change under some conditions; hash of copy not evidence of origin |
| Packet/ETW | approved bounded capture | sensitivity, scope and trace loss |
| Procmon/PML | filtered operations during observation | not historical before capture |
| VSS or image | authorized forensic/backup tooling | specialist procedure; live snapshots not equivalent to full disk image |

Capture tool/version, who performed acquisition, UTC range, source identity, original path, filters, size, SHA256, copy destination, access restrictions, limitations and transfer records. Do not claim a matching hash establishes origin; it establishes byte equality to a trusted prior digest. Do not publish real logs or secrets. Use [log archive operations](../../logging/docs/log-lifecycle.md) for verified export and [tools](../../tools/docs/sysinternals.md) for live inspection.

**Lab:** export only Application in the disposable VM with approved folder, check hash, make a private analysis copy using Copy-Item, verify both SHA256, read Get-WinEvent -Path and named XML. Compare known marker to original. Note any events not included because source rotated or export was time-bounded. Preserve both manifest and query. Do not change system time or event log to make a timeline easier.
