# Autoruns, Sigcheck and Sysinternals inventory: startup locations and file identity

**Chapter 16 · Further study 16.10 — Diagnostic tools**

[Main lesson](system-and-performance.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](etw-wpr-wpa.md) · [Next →](system-device-diagnostics.md)

> Draft · Windows lab only; read-only inventory. Obtain Sysinternals utilities from Microsoft, verify signed executables. Do not upload hashes/files or modify startup entries without approval.

## 1. Configuration is not execution

```mermaid
flowchart TD
    A["Boot / logon / service / scheduled trigger"] --> B["Registered startup configuration"]
    B --> C["Relevant subsystem reads entry"]
    C --> P["Image or script may execute under chosen identity"]
    P --> E["Process audit / Sysmon"]
    B --> U["Autoruns / Autorunsc inventory"]
    P --> X["Process Explorer current state"]
    B --> S["Signature / hash verification of referenced file"]
```

Autoruns enumerates many automatic launch locations, e.g. Windows services/drivers, logon entries, tasks, shell extensions and other startup mechanisms. It doesn't prove that entry ran, is malicious, or is exhaustive across every custom application. File path is configuration; binary signature and hash describe a specific disk object at measurement time. Running image may differ. Registry key value modifications and startup registration are separate forensic evidence. See [services](../../services/docs/services-complete.md), [tasks](../../scheduled-tasks/docs/scheduled-tasks-complete.md) and [registry](../../registry/docs/registry-complete.md).

## 2. Autoruns UI and Autorunsc

Run approved Autoruns GUI (appropriate architecture). Everything tab is baseline; Logon, Scheduled Tasks, Services, Drivers, Explorer, Winlogon, WMI and other available tabs categorize owners. Read entry name, description, publisher, image path and timestamp; yellow missing file is not necessarily attack, signature warnings require review. Entry Jump to Entry opens owner configuration; Jump to Image opens file location. Verify signatures via Scan Options, do not enable network reputation submission without explicit policy. Hide Microsoft entries is a triage filter, not proof hidden entries safe. Unchecking disables an entry and deletion can break startup—this lab is read-only.

CLI outputs machine inventory (may include usernames/paths). Use local approved directory:
```powershell
autorunsc.exe -?
# All categories; CSV and hashes, signature verification. No VirusTotal options.
autorunsc.exe -a '*' -c -h -s
# Example narrower categories: logon and services, inspect installed help.
autorunsc.exe -a ls -c -s
```

| Option | Meaning |
|---|---|
| -a * | all supported categories; specific letters (l logon, s services/drivers etc.) see help |
| -c / -ct | CSV / tab-delimited output |
| -h | hashes |
| -s | verify signatures (chain retrieval may use configured network) |
| -m | hide Microsoft entries; preserve unfiltered baseline |
| -u | unsigned entries when reputation options aren't enabled |
| -z | supported offline Windows path; don't mount/edit evidence writable |
| -v / related | external reputation functions; not used in this lab |

Avoid interpreting locale-specific textual output as a stable schema; inspect header. Offline scan needs approved mounted system and correct hive context; not a full forensic parser. Use forensic workflow chapter for offline evidence.

## 3. Sigcheck and built-in Authenticode

Authenticode links file digest to signer and certificate trust. Embedded signature or catalog signature can be present; chain, timestamp and revocation determine trust per policy. Valid signature does not guarantee benign behavior. SHA256 identifies bytes, not publisher or execution. File version and timestamps can be changed; compare to trusted source.

```powershell
$file = "$env:windir\System32\notepad.exe"
if (Test-Path -LiteralPath $file) {
    Get-AuthenticodeSignature -FilePath $file | Select Status,StatusMessage,SignerCertificate
    Get-FileHash -LiteralPath $file -Algorithm SHA256
    (Get-Item -LiteralPath $file).VersionInfo | Select FileVersion,ProductVersion,CompanyName
    sigcheck.exe -a -h -i $file
}
```

Sigcheck -a extended info, -h hashes, -i signing chain/catalog info, -s recursive when used with path (costly), -e executable-only scan, -u unsigned under local scan, -c/-ct export. Review sigcheck -? for installed combination. Do not use -r to weaken revocation checking, external lookup/upload options or recursive scan of credential stores. Certificate chain validation can require approved network access; offline unknown trust is not proof malicious. For Defender and application control read [19 Security](../../security/docs/security-complete.md).

## 4. Other inventory tools and native analogues

| Tool | Read-only task | Native equivalent / limit |
|---|---|---|
| Du | directory size/usage, inspect du -? | Get-ChildItem and Measure-Object Length; hardlinks/sparse/streams change physical use |
| Streams | enumerate NTFS alternate data streams | Get-Item -Stream *, no deletion |
| Junction | enumerate reparse points | Get-Item LinkType,Target, fsutil reparsepoint query (read only) |
| AccessChk | inspect effective access to file/key/service | Get-Acl shows descriptor, effective identity still requires token/group evaluation |
| AccessEnum | GUI file/registry permissions inventory | ACL review; not proof user accessed |
| WinObj | object manager namespace (devices, named objects) | not ordinary disk tree |
| ListDLLs | loaded DLLs for selected PID | Get-Process -Module, may need matching architecture/rights |
| PsInfo | system info | Get-ComputerInfo, CIM |
| PsList | process/thread observation | tasklist, Get-Process |
| PsService | SCM inspection | Get-Service/sc.exe |
| PsLoggedOn | current local/resource logons where visible | quser, Get-SmbSession; not historical |
| PsPing | targeted TCP/ICMP timing | Test-NetConnection, Test-Connection |
| PsExec, PsSuspend, PsKill | remote execution / suspension / termination | change state; not read-only, use scoped approved administration |
| Sysmon | persistent filtered telemetry | [18 Sysmon](../../collection/docs/collection-complete.md); not a live process viewer |
| SDelete | data destruction | excluded from diagnostic/evidence workflow |

Read the installed help before using any option. Streams -d deletes alternate streams; Junction -d removes junction; do not use in investigation. Don't run remote tools just because available.

## 5. Lab: prove configured versus running

Select an existing benign scheduled task visible locally and note path, action executable and identity without exposing arguments. Read Get-ScheduledTask and Get-ScheduledTaskInfo; compare Autoruns Scheduled Tasks row, then signature/hash of exact local executable. Task last result is not execution proof of every action. Compare TaskScheduler/Operational (if enabled) and process creation events with time, actor, task name and execution identity. For a test service compare Get-CimInstance Win32_Service (Name,State,ProcessId,StartName) and Autoruns Services; 7045/4697 indicate install as applicable, not running state. Sysmon 12–14 and Security 4657 may show configured registry changes with correct settings; compare current state and recorded action. Do not disable legitimate entries. Acceptance: explain inventory, file identity, runtime and event evidence separately.

References: [Autoruns](https://learn.microsoft.com/en-us/sysinternals/downloads/autoruns) · [Sigcheck](https://learn.microsoft.com/en-us/sysinternals/downloads/sigcheck) · [Sysinternals utilities](https://learn.microsoft.com/en-us/sysinternals/).
