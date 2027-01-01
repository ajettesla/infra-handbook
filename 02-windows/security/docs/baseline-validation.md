# Security baseline, effective policy and verification automation

**Chapter 19 · Further study 19.12**

[Main book](security-complete.md) · [Previous → Patch management](patch-management.md) · [Next → 20 Detection engineering](../../detections/docs/detections-complete.md)

> On-premises lab, administrator-approved read-only inventory. Live validation pending. Return to [policy precedence](protection-architecture.md), [audit policies](../../logging/docs/audit-policy-implementation.md) and [collection acceptance](../../collection/docs/collection-validation.md).

## 1. Four separate types of evidence

```mermaid
flowchart LR
    A["Intended baseline / approved exception"] --> B["Configured GPO and local policy"]
    B --> C["Effective running state"]
    C --> D["Benign behavior test"]
    D --> E["Local evidence"]
    E --> F["Collector / SIEM receipt"]
    F --> G["Review and document drift"]
```

A baseline [reference configuration against which changes are compared] is not a magic security switch. Version and role matter. A workstation, DC, CA, Hyper-V server and file server have different requirements. Security Compliance Toolkit (SCT) includes Microsoft baseline packages, Policy Analyzer for comparison and LGPO for managing local policy. Use the baseline matching OS and role. Server 2025 can use OSConfig security baseline tooling where supported; do not assume it is present on older servers. Do not blindly import an entire GPO or mix baselines.

| Layer | Tool or evidence | Failure example |
|---|---|---|
| Intended | Versioned approved settings and exceptions | Wrong role baseline |
| Configured | GPMC, gpresult, Policy Analyzer, policy backup | GPO not linked or security filtered |
| Running | Get-MpComputerStatus, ActiveStore, DeviceGuard CIM, BitLocker status | Restart pending or policy conflict |
| Behavior | Audit test, approved file/share, app decision | Rule matches a different process |
| Local log | Provider, channel, ID, original XML | Channel disabled or audit subcategory absent |
| Delivery | WEF/agent and SIEM matching original source | Parser/retention loss |

## 2. Collect a small read-only snapshot

[Get-ProtectionSnapshot.ps1](../scripts/Get-ProtectionSnapshot.ps1) returns structured objects. It checks selected Defender/ASR features, firewall profiles, VBS, TPM/Secure Boot, encrypted-volume status, SMB signing, relevant service states and recent event metadata. It does not modify policies, scan files, reveal recovery passwords, export raw messages, query LAPS secrets or make remote network requests. The status for each section is separate: OK, NoEvents, Unavailable or QueryFailed. An OK query does not mean the queried settings are secure.

```powershell
# From the security chapter directory, in an authorized elevated PowerShell session:
$snapshot = & .\scripts\Get-ProtectionSnapshot.ps1 -Hours 24 -MaxEventsPerChannel 30
$snapshot.Sections.Name
$snapshot.Sections | Select-Object Name,Status,Count
$snapshot.Sections | Where-Object Name -eq 'DeviceGuard' | Select-Object -ExpandProperty Data

# Optional authorized private local output, not inside a public repository:
$snapshot | ConvertTo-Json -Depth 8
```

Inspect what is available on the host before comparing. NoEvents means no matching events in that query window, not proof of no activity. The script caps event results and indicates truncation. QueryFailed includes an error category (not raw diagnostic messages); troubleshoot with native cmdlets in an approved interactive session. Restrict inventory files because hostnames, settings and identifiers may reveal internal posture. Use consistent time windows and UTC timestamps.

## 3. Apply one scoped improvement and prove it

1. Record role/build, baseline release, ownership and known exceptions. Use the previous lessons to inspect one control.
2. Back up applicable GPO using GPMC or a reviewed Backup-GPO operation; record policy links and scope separately. For local configurations, record precise prior values. Confirm console access and recovery.
3. Test a single policy change in a dedicated pilot OU. Review conflict/precedence and obtain approval. Apply and restart only as required.
4. Collect before/after snapshots and compare relevant fields, not raw text ordering. Confirm ordinary sign-in and service function. Perform the associated benign behavior test (firewall lab, ASR audit or application-control reviewed test).
5. Verify provider events locally, on collector and in SIEM. Read [17 event field correlation](../../logging/docs/event-field-correlation.md) and [18 acceptance](../../collection/docs/collection-validation.md). Keep expected failure modes separate.
6. Restore only the intentional lab change or dispose of the lab. Compare final state to original; record exceptions, responsible owner, expiry and test evidence.

```powershell
gpresult /scope computer /v
auditpol /get /category:*
Get-NetFirewallProfile -PolicyStore ActiveStore
Get-MpComputerStatus | Select-Object AMRunningMode,AntivirusEnabled,RealTimeProtectionEnabled
```

Don't treat a registry value, a GPO screenshot or an empty returned event list as sufficient proof. Report unsupported/unavailable controls separately from misconfiguration. Do not suppress legitimate policy errors to obtain a tidy compliance report.

## 4. Review questions

- Why does an ASR configuration entry not prove an ASR decision was made?
- Why does a BitLocker encryption percentage not tell whether key protectors are active?
- Which policy owner decides if local firewall rules contribute to ActiveStore?
- Why can Wininit and Win32_DeviceGuard provide different evidence than a registry value?
- How do you demonstrate the same event arrived at your SIEM without exposing recovery material?

If you cannot answer a question, revisit its numbered lesson. The next chapter turns these verified data sources into detection rules.

**References:** [Security Compliance Toolkit](https://learn.microsoft.com/en-us/windows/security/operating-system-security/device-management/windows-security-configuration-framework/security-compliance-toolkit-10) · [Windows Server security baselines](https://learn.microsoft.com/en-us/windows-server/security/osconfig/osconfig-how-to-configure-security-baselines).
