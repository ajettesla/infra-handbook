# Host protection and recovery

**Chapter 19 — Host and domain protection**

[← 18 Log collection](../../collection/docs/collection-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [20 Detection engineering →](../../detections/docs/detections-complete.md)

[Security controls](#defender-firewall-and-security-baselines) · [Restore exercises](../../recovery/docs/recovery-complete.md) · [18.09 Verify collection before testing protection](../../collection/docs/collection-validation.md)

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Numbered implementation lessons

Start with the architecture, then follow each control in order. Use the original overview below as an orientation and recovery checklist. See [chapter index](../../19-security/README.md).

- [19.01 Protection architecture and effective policy](protection-architecture.md)
- [19.02 Defender Antivirus: engine, command line, scans and logs](defender-antivirus.md)
- [19.03 ASR, Controlled Folder Access and Exploit Protection](attack-surface-protection.md)
- [19.04 Windows Firewall, WFP and IPsec](firewall-wfp.md)
- [19.05 AppLocker application policy](applocker.md)
- [19.06 App Control for Business and Code Integrity](app-control-code-integrity.md)
- [19.07 Credential Guard, LSA protection, VBS and HVCI](credential-kernel-protection.md)
- [19.08 Secure Boot, TPM, BitLocker and EFS](boot-disk-encryption.md)
- [19.09 Windows LAPS and delegated password recovery](windows-laps.md)
- [19.10 Active Directory and domain hardening](domain-hardening.md)
- [19.11 Servicing, updates and patch verification](patch-management.md)
- [19.12 Security baseline and verification automation](baseline-validation.md)

## Goal

Pilot endpoint controls, preserve investigation evidence and test an independent restore.

## Prerequisites

- A disposable endpoint, an approved management path and separate recovery storage.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Sysmon, forwarding and SIEM](../../collection/docs/collection-complete.md).

## Steps

A protection plan starts with an inventory. A kiosk, a developer workstation, a DC and a certification authority have different software and recovery requirements. A control that blocks unapproved applications can also stop a required backup agent. Pilot on representative systems and keep an independent console and recovery path.

### 1. Establish a baseline

A baseline [reviewed starting configuration] includes build and update revision, installed roles, local administrators, interactive and service logon rights, listening services, effective audit settings, firewall profile, approved software and recovery status. Download the matching Microsoft security baseline and compare with the current GPOs. Use separate role policies. Record the owner and reason for every exception, a review date and a way to reverse the change.

```powershell
Get-NetFirewallProfile | Select-Object Name, Enabled, DefaultInboundAction, LogBlocked, LogAllowed
Get-MpComputerStatus | Select-Object AMRunningMode, AntivirusEnabled, RealTimeProtectionEnabled, AntivirusSignatureLastUpdated
Get-MpPreference | Select-Object EnableControlledFolderAccess, AttackSurfaceReductionRules_Ids, AttackSurfaceReductionRules_Actions
Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard |
    Select-Object VirtualizationBasedSecurityStatus, SecurityServicesConfigured, SecurityServicesRunning
```

Feature availability varies. Missing Defender cmdlets can reflect an absent role or another product. “Configured” and “running” may differ when the VM lacks virtualization extensions or firmware support. Never treat an empty result as a compliant host.

#### Credentials and local administration

- Use separate ordinary and administration accounts. Do routine work as an ordinary user. Keep directory and CA administrators off general workstations. A privileged access workstation limits where powerful credentials are exposed.
- Windows LAPS [Local Administrator Password Solution] gives managed devices different rotating local recovery passwords. Use the AD destination in this on-premises lab; other backup destinations are outside this lesson. Do not allow broad password read access.
- For an AD-backed lab, patch supported machines, confirm the Windows LAPS tools, review the forest-wide schema extension `Update-LapsADSchema` with a recovery plan, and grant computer self-permission on the test OU with `Set-LapsADComputerSelfPermission`. Delegate password read and reset rights separately to named recovery groups. Inspect `Find-LapsADExtendedRights` for unintended access.
- In Computer Configuration → Administrative Templates → System → LAPS configure backup directory, managed account, rotation policy and supported encryption. For AD password encryption confirm at least 2016 domain functional level and chosen decryptor. Older client builds may require a custom local account to exist beforehand. Target one workstation. Run `Invoke-LapsPolicyProcessing` and review LAPS/Operational. Confirm directory backup success such as 10018 for AD and verify authorized retrieval without putting the password into a log, transcript or screenshot. Test an unauthorized reader as well.
- LSA protection restricts untrusted code loading into LSASS. Credential Guard isolates supported secrets with virtualization-based security. Memory Integrity applies virtualization-backed code integrity to kernel code. These controls solve different problems. Test driver and authentication compatibility before enforcement. Do not disable protections merely to make an old lab tool run.

#### Defender and application controls

Defender Antivirus scans files and behavior. Cloud-delivered protection can add service-side decisions. ASR [attack surface reduction] rules target risky behaviors. Controlled Folder Access limits unauthorized changes in protected folders. SmartScreen provides reputation checks. Exploit Protection applies process protections. Defender for Endpoint adds investigation and response capabilities when licensed and onboarded. A local antivirus event can exist without a cloud EDR record.

On an approved test VM run `Start-MpScan -ScanType QuickScan`. Check Windows Defender/Operational for start and completion such as 1000 and 1001. A clean scan should not produce a threat detection. Compare historical 1116 detection, 1117 action and 5007 configuration change. A configuration record can result from policy refresh or updates. Read the changed property and compare with the management timeline. Never use a broad antivirus exclusion as a troubleshooting shortcut.

AppLocker organizes rules into executable, installer, script, packaged application and DLL collections. Publisher rules can survive updates but depend on signing. Path rules are only as trustworthy as the folder's write permissions. Hash rules tightly identify a file and change with versions. App Control for Business uses a different machine-wide policy model and Code Integrity events.

1. On a supported disposable client open a test GPO → Computer Configuration → Policies → Windows Settings → Security Settings → Application Control Policies → AppLocker. Check Application Identity service prerequisites.
2. In Properties set the selected collection to **Audit only**. Create and review appropriate test rules. Use a known approved application and a separate harmless executable outside the intended allow rules. Run both as the same nonadministrator.
3. In AppLocker → EXE and DLL compare allowed 8002, would-block 8003 and an actual block 8004 where enforced. For App Control check CodeIntegrity/Operational 3076 audit and 3077 enforcement. Inspect path, signer, rule and user. Absence of a would-block does not prove enforcement.
4. Review a representative usage period, including updates, support tools, log agents and recovery applications. Change to enforcement only after testing rollback and out-of-band management.

#### Disk protection and updates

Before enabling BitLocker confirm supported edition, TPM or alternative protector, boot compatibility, backup and recovery-key storage. In Manage BitLocker select the test volume, configure an approved unlock method, store recovery material outside the guest and verify an authorized operator can locate it. Check `manage-bde.exe -status` for encryption percentage and protection state. A disk can be encrypted while protection is temporarily suspended. Do not include protector secrets in screenshots or report files. EFS uses per-user keys inside an unlocked volume and has separate recovery requirements.

Patch in rings [successive groups of machines]. Record current build, pending restarts, update source, maintenance window and post-restart checks. Update a disposable client, then a member, then one redundant server at a time. Check WindowsUpdateClient, Setup, CBS and application tests after restart. `Get-HotFix` does not inventory every update. WSUS remains relevant to existing deployments but is deprecated [no longer receiving new feature development]. Select supported on-premises servicing and management methods for the role.

### 2. Investigate a suspicious process without overclaiming

Start with the original record, source host, time in UTC, user SID and process creation. Retrieve nearby events before restarting the endpoint. For an archive utility launching a script interpreter, compare signed image path, parent process, command arguments, user's session, archive origin, extracted file location and any subsequent DNS or network connection. An ordinary script opened by a developer can resemble the same pattern. Check process lifetime and actual result. A string match alone cannot establish intent.

| Additional evidence | Useful inference | Limitation |
|---|---|---|
| Prefetch, Amcache, application compatibility cache | Application activity or presence, depending on artifact and OS | An inventory entry alone cannot prove execution. Prefetch can be absent. |
| UserAssist, recent links, Jump Lists, ShellBags | User interface interaction, paths and folder history | Artifacts may outlive files and do not cover every command-line action. |
| NTFS MFT and USN journal | File identity, rename, create and delete sequence | Journal wraps and usually lacks the actor. |
| Zone.Identifier, browser history | Possible download origin | Transfer between file systems can remove metadata. |
| PowerShell history and transcripts | Commands or output in covered sessions | Incomplete for unattended commands. Contains private data. |
| SRUM [resource usage database], firewall and DNS logs | Resource and network context | Traffic volume and queries do not prove what data moved. |
| Service definitions, task XML, Registry and Sysmon | Registration, configuration and possible later execution | A registered action may never run. |
| Memory, crash and paging artifacts | Time-sensitive process and system state | Highly sensitive, require approved collection and handling. |

Process Explorer helps inspect trees and signatures. Process Monitor records live file, Registry and process operations. Narrow filters before collecting. Autoruns inventories startup locations. TCPView maps live sockets. For historical investigations retain EVTX, a protected evidence manifest, time offsets and original versions. An EDR [endpoint detection and response system] may map DeviceProcessEvents, DeviceNetworkEvents, DeviceLogonEvents, DeviceFileEvents and DeviceRegistryEvents to a sensor device identifier. Prefer stable identifiers and creation time when names repeat.

### 3. Recovery is a testable outcome

Define RPO [maximum acceptable lost changes] and RTO [maximum acceptable outage]. Keep independent protected copies and record restore prerequisites. Use Windows Server Backup or an approved role-aware product. On a test server install the Windows Server Backup feature, open Local Backup → Backup Once → Custom and select the appropriate volumes or System State. Use a separate supported target. Verify the backup catalogue with `wbadmin.exe get versions` and perform an isolated restore.

| Component | Preserve | Validate after recovery |
|---|---|---|
| Files | Content, ACLs, ownership, required encryption keys | Hash and read test as a normal user |
| AD DS | Supported system-state or full-server backups, DSRM recovery and forest plan | DNS, SYSVOL, DC advertising, replication and a fresh sign-in |
| DHCP | Configuration, leases, reservations and options | Correct authorization and one isolated test renewal |
| DNS | AD-backed partitions or separate zone files and server configuration | SRV lookup, dynamic update and forwarding |
| CA | CA signing key under controlled backup, database, settings, templates, publication plan | Chain, CRL access, historical request lookup and controlled issuance |
| AD FS | Configuration database, account dependencies, certificates, keys, RP trust inventory | HTTPS, sign-in, token acceptance and 1200 evidence |
| SIEM collector | Subscriptions, channel sizes, agent settings and checkpoints | Known marker received once with correct host |

A nonauthoritative DC restore accepts newer directory state from healthy partners. An authoritative restore deliberately makes selected restored data take precedence. A forest-wide incident requires a coordinated recovery sequence. Never improvise one by reverting individual live DC snapshots. Test recovery in an isolated network, verify security controls before reconnecting and document remaining gaps.

## Verify

Compare configured and running controls, then restore a sample file and test content and access.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Protected feature configured but inactive | Guest lacks required hardware support | Check virtual TPM, firmware, virtualization extensions and actual running status. |
| Restored file cannot be opened | Key or permissions missing | Compare owner, ACL and encryption requirements. |

## References

- Related lesson: [Additional server roles](../../server-roles/docs/server-roles-complete.md).
- [Configure Policy Settings for Windows LAPS](https://learn.microsoft.com/en-us/windows-server/identity/laps/laps-management-policy-settings) · Microsoft
- [Microsoft Defender Antivirus event IDs and error codes - Microsoft Defender for Endpoint](https://learn.microsoft.com/en-us/defender-endpoint/troubleshoot-microsoft-defender-antivirus?view=o365-worldwide) · Microsoft
- [Understanding App Control event IDs](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/app-control-for-business/operations/event-id-explanations) · Microsoft
- [Configure added LSA protection](https://learn.microsoft.com/en-us/windows-server/security/credentials-protection-and-management/configuring-additional-lsa-protection) · Microsoft
- [BitLocker recovery overview](https://learn.microsoft.com/en-us/windows/security/operating-system-security/data-protection/bitlocker/recovery-overview) · Microsoft
- [Windows Server Update Services (WSUS) Overview](https://learn.microsoft.com/en-us/windows-server/administration/windows-server-update-services/get-started/windows-server-update-services-wsus) · Microsoft
- [Microsoft Security Compliance Toolkit Guide](https://learn.microsoft.com/en-us/windows/security/operating-system-security/device-management/windows-security-configuration-framework/security-compliance-toolkit-10) · Microsoft
- [Active Directory Forest Recovery - Procedures](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-procedures) · Microsoft
- [DeviceProcessEvents table in the advanced hunting schema - Microsoft Defender XDR](https://learn.microsoft.com/en-us/microsoft-365/security/defender/advanced-hunting-deviceprocessevents-table?view=o365-worldwide) · Microsoft
- [Use Windows LAPS event logs](https://learn.microsoft.com/en-us/windows-server/identity/laps/laps-management-event-log) · Microsoft
- [Configure an AppLocker policy for audit only](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/app-control-for-business/applocker/configure-an-applocker-policy-for-audit-only) · Microsoft
- [BitLocker FAQ](https://learn.microsoft.com/en-us/windows/security/operating-system-security/data-protection/bitlocker/faq?adhoc_referrer=5643158014) · Microsoft
- [Troubleshooting with the Windows Sysinternals Tools - Sysinternals](https://learn.microsoft.com/en-us/sysinternals/resources/troubleshooting-book) · Microsoft
- [Windows LAPS Overview: Manage Admin Passwords](https://learn.microsoft.com/en-us/windows-server/identity/laps/laps-overview) · Microsoft
- [AD Forest Recovery - Backing up the System State data](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-backing-up-system-state) · Microsoft
- [wbadmin get versions](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wbadmin-get-versions) · Microsoft
- [Attack surface reduction events in Windows Event Viewer - Microsoft Defender for Endpoint](https://learn.microsoft.com/en-us/defender-endpoint/attack-surface-reduction-windows-events) · Microsoft
## Defender, firewall and security baselines

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

### Goal

Pilot endpoint controls, preserve investigation evidence and test an independent restore. Record expected state, observed value, owner, risk, correction, exception expiry and a repeated functional test.

### Prerequisites

- One Windows member server or workstation with console access.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Server editions and first lab](../../basics/docs/01-server-basics.md).
- [Host protection and recovery](#host-protection-and-recovery) for baseline context.

### Steps

A baseline is an approved set of settings for a role and version. A kiosk, file server, domain controller and administrative workstation need different exceptions. Start on an isolated member with console access. Record the responsible policy owner and one business operation that must continue to work.

#### 1. Prepare an evidence set

Create a restricted folder using [the initial state procedure](../../logging/docs/logging.md#32-save-settings-before-a-change). Protect the reports because they can reveal exclusions and account names.

```powershell
Get-MpComputerStatus | Select-Object AMRunningMode, AntivirusEnabled, RealTimeProtectionEnabled, BehaviorMonitorEnabled, IsTamperProtected, AntivirusSignatureLastUpdated
$pref = Get-MpPreference
$pref | Select-Object PUAProtection, EnableControlledFolderAccess, EnableNetworkProtection, ScanScheduleDay, ScanScheduleTime, MAPSReporting, SubmitSamplesConsent
for ($i=0; $i -lt $pref.AttackSurfaceReductionRules_Ids.Count; $i++) {
    [pscustomobject]@{Rule=$pref.AttackSurfaceReductionRules_Ids[$i]; Action=$pref.AttackSurfaceReductionRules_Actions[$i]}
}
Get-NetFirewallProfile -PolicyStore ActiveStore |
    Select-Object Name, Enabled, DefaultInboundAction, DefaultOutboundAction, LogBlocked, LogAllowed |
    Export-Csv "$out\firewall-before.csv" -NoTypeInformation
Get-NetFirewallRule -PolicyStore ActiveStore -Enabled True |
    Select-Object DisplayName, Profile, Direction, Action, PolicyStoreSourceType
Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard |
    Select-Object VirtualizationBasedSecurityStatus, SecurityServicesConfigured, SecurityServicesRunning
```

Check product mode, platform and antivirus provider first. A missing cmdlet on a machine without the role is different from a disabled feature. A policy may appear configured while the feature is unavailable or a different management system owns it.

#### 2. Pilot a protection decision

1. In a dedicated test policy use **Computer Configuration → Administrative Templates → Windows Components → Microsoft Defender Antivirus**. Review real-time monitoring, behavior monitoring, cloud-delivered protection, sample submission privacy, potentially unwanted applications, scheduled scans and exclusion ownership. Tamper Protection can reject changes made outside the authorized system.

2. Under Microsoft Defender Exploit Guard → Attack Surface Reduction, pick one supported rule for a defined business application. Record the rule GUID [unique identifier] and existing mode. Pilot Audit mode for a new rule through the owning policy, never lower an enforced rule, preserve all existing rules and assign only to the pilot. Avoid replacing a full rule array with a single entry.

3. Test an authorized workflow, review Defender Operational 1122 audit versus 1121 blocked decisions. Controlled Folder Access uses 1124 audit and 1123 block. Network Protection can report 1125 audit and 1126 block. Check rule ID, path, process, time and actual result. No event is expected if the workflow never meets the rule conditions.

4. Check 5007 for changed settings and inspect 1116 plus 1117 for detection and actual action. Do not infer quarantine from the detection alone. Review `Get-MpThreatDetection` locally under approved access. An optional `Start-MpScan -ScanType QuickScan` exercises scan health. Schedule full scans during an appropriate capacity window.

5. Compare expected business behavior, false positives and user impact. Record a narrow exception, responsible owner and expiration only where justified. Revert the lab assignment and verify effective settings. Leave centrally required protection in place.

#### 3. Understand additional controls

Exploit Protection configures system or application mitigations [protections against unsafe program behavior]. SmartScreen assesses reputation. AppLocker and App Control determine application authorization. Windows Sandbox is a disposable environment subject to edition and virtualization requirements. Each has different evidence. Use [application control event tests](../../logging/docs/logging.md#624-applocker-and-app-control-decisions).

#### 4. Diagnose a firewall decision

Windows Filtering Platform (WFP) supplies filtering mechanisms. Firewall profiles depend on the active network. Check direction, full application or service, protocol, source and destination, interface and active profile. Explicit blocks normally override conflicting allows, and explicit allows override default blocking. Check authenticated exceptions and local policy merging. Rules do not behave as a simple top-to-bottom list.

```powershell
Get-NetConnectionProfile
Get-NetFirewallRule -Enabled True -PolicyStore ActiveStore -Direction Inbound |
    Where-Object DisplayName -like '*WinRM*' |
    Get-NetFirewallPortFilter
Get-NetIPsecRule -PolicyStore ActiveStore
Get-NetIPsecMainModeSA
```

Display names vary by language. Inspect the relevant rule object's application, service and address filters. A connection security rule can require IPsec authentication independently of a firewall allow rule. In Windows Defender Firewall with Advanced Security → Properties inspect each profile's Logging settings. Follow [the WFP and file lab](../../logging/docs/logging.md#613-firewall-decisions-and-changes). Compare 5156/5157 decisions, 5152 drops, rule changes and effective settings. A change in default action can be as important as a new rule. Check 4950 and applicable service events if supported. Never switch off a profile simply to test connectivity.

#### 5. Review sign-in protection separately

| Control | Scope and verification |
|---|---|
| VBS, HVCI and Memory Integrity | Virtualization-based security isolates selected functions. HVCI protects kernel code integrity. Compare configured and running states, hardware support and driver compatibility |
| LSA Protection and Credential Guard | LSA Protection uses protected process light (PPL) restrictions for LSASS. Credential Guard isolates selected secrets. Check Wininit and DeviceGuard evidence independently |
| Remote Credential Guard and Restricted Admin | Different RDP credential handling and downstream identity behavior. Validate compatibility, Kerberos path and access to a second service before deployment |
| Secure Boot, TPM and BitLocker | Startup integrity, hardware protection and volume encryption. Verify recovery custody before firmware or boot changes |
| LAPS, Hello and authentication silos | Managed local passwords, device-bound sign-in and restrictions on where accounts may authenticate. Check policy and actual sign-in/backup evidence |
| Privileged access workstations and administration tiers | Separate routine productivity, endpoint management and directory control. Restrict where each administrator signs in and review approvals. Evaluate device, identity and resource for each request |

#### 6. Report drift and recovery

Use the Microsoft Security Compliance Toolkit and a baseline matching the OS. Compare applicable CIS Benchmarks or DISA STIGs [prescriptive security configuration guides] only when selected by the organization. Record conflicting guidance, business exceptions, expiration dates and post-change checks. Server 2025 OSConfig instructions do not automatically apply to Server 2022.

After refreshing a test policy, capture the same fields again to a different file. Compare normalized fields by profile and retain the effective GPO report.

```powershell
$before = Import-Csv "$out\firewall-before.csv"
$after = Get-NetFirewallProfile -PolicyStore ActiveStore |
    Select-Object Name, Enabled, DefaultInboundAction, DefaultOutboundAction, LogBlocked, LogAllowed |
    ConvertTo-Csv -NoTypeInformation | ConvertFrom-Csv
Compare-Object $before $after -Property Name, Enabled, DefaultInboundAction, DefaultOutboundAction, LogBlocked, LogAllowed
```

No difference covers only those fields. Separately record password and lockout policy, rights, audit settings, protocol restrictions, installed and pending updates, application control status and vulnerability remediation evidence. For each deviation keep expected state, observed value, owner, risk, correction, exception expiry and a repeated functional test.

### Verify

- The evidence folder is restricted and reports are protected.
- Defender product mode, platform and antivirus provider are checked first.
- An Attack Surface Reduction rule is piloted in Audit mode with a defined business application.
- Defender Operational events (1121, 1122, 1123, 1124, 1125, 1126) are reviewed.
- Firewall decisions (5156, 5157, 5152) and rule changes are compared.
- Sign-in protection controls are reviewed separately.
- Baseline drift is reported with expected state, observed value, owner, risk, correction, exception expiry and a repeated functional test.

### Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Defender cmdlet missing | Feature not available on this edition or role | Check `Get-MpComputerStatus`, product mode, and installed features |
| ASR rule audit shows no events | Workflow never meets the rule conditions | Verify rule GUID, path, process, and actual workflow behavior |
| Firewall blocks expected traffic | Explicit block, wrong profile, or IPsec rule | Check effective matching rules, profile, and connection security rules |
| Tamper Protection rejects changes | Change made outside the authorized system | Verify the change was made through the owning policy or management system |
| Baseline comparison shows no difference | Only compared a subset of fields | Separately record password, rights, audit, protocol, updates, and application control |
| Sign-in protection not effective | Hardware support, driver compatibility, or policy not applied | Check `Win32_DeviceGuard`, Wininit events, and effective GPO report |

### References

- [Defender rule and folder events](https://learn.microsoft.com/en-us/defender-endpoint/attack-surface-reduction-windows-events) · Microsoft
- [Deploy attack surface reduction rules](https://learn.microsoft.com/en-us/defender-endpoint/attack-surface-reduction-rules-deployment-test) · Microsoft
- [Firewall rule precedence](https://learn.microsoft.com/en-us/windows/security/operating-system-security/network-security/windows-firewall/rules) · Microsoft
- [Microsoft security baselines](https://learn.microsoft.com/en-us/windows/security/threat-protection/windows-security-configuration-framework/windows-security-baselines) · Microsoft
- [Server 2025 OSConfig baselines](https://learn.microsoft.com/en-us/windows-server/security/osconfig/osconfig-how-to-configure-security-baselines) · Microsoft
- [Protected accounts](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/appendix-c--protected-accounts-and-groups-in-active-directory) · Microsoft
- Related lesson: [Investigation workbook](../../labs/docs/labs-complete.md).
- [Windows course map](../../overview/docs/overview-complete.md#windows-course-map) · [Windows logging book](../../logging/docs/logging.md)

---

## Windows protection layer map and policy verification

**Defense in depth and independent evidence.**

```mermaid
flowchart TD
    A["User or workload"] --> I["Identity and resource authorization"]
    I --> N["Network filtering and firewall"]
    N --> P["Application, process and endpoint protection"]
    P --> D["Disk and data protection"]
    I --> L["Audit evidence"]
    N --> L
    P --> L
    D --> L
    L --> V["Independent verification, response and recovery plan"]
```

Security is not a single switch. A baseline is an agreed starting state, not the current effective state. Keep local, domain and application policy separate.

| Layer | Mechanism | Inspect before changing |
|---|---|---|
| Boot trust | Secure Boot, TPM, BitLocker | msinfo32, Confirm-SecureBootUEFI, Get-Tpm, Get-BitLockerVolume / manage-bde -status |
| Sign-in and secrets | Windows LAPS, Credential Guard, protected LSA | AD LAPS delegated rights; msinfo32; relevant WinInit and LSA logs |
| Elevation / authorization | UAC, access tokens, integrity level, ACL, user rights | whoami /all; secpol.msc; gpresult; icacls |
| Execution | WDAC/App Control for Business, AppLocker, Defender | CodeIntegrity/Operational; AppLocker logs; Get-AppLockerPolicy -Effective where supported |
| Network | Windows Defender Firewall, IPsec | wf.msc; Get-NetFirewallProfile; Get-NetFirewallRule -PolicyStore ActiveStore |
| Malware defense | Microsoft Defender Antivirus | Get-MpComputerStatus, Get-MpPreference (protect exported details); Windows Defender/Operational |
| Recovery | backups, BitLocker recovery material, break-glass authorization | recovery exercise, verified restore |

Read-only approved baseline collection, elevated on supported client/server editions:

```powershell
Get-NetFirewallProfile | Select Name,Enabled,DefaultInboundAction,DefaultOutboundAction,LogAllowed,LogBlocked,LogFileName,LogMaxSizeKilobytes
Get-MpComputerStatus | Select AMServiceEnabled,AntivirusEnabled,RealTimeProtectionEnabled,AntivirusSignatureLastUpdated
Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard |
    Select VirtualizationBasedSecurityStatus,SecurityServicesConfigured,SecurityServicesRunning
Get-WinEvent -ListLog 'Microsoft-Windows-CodeIntegrity/Operational' | Select IsEnabled,LogMode,RecordCount
auditpol.exe /get /category:*
```

Some modules/classes are unavailable on certain editions or installations. Record unavailable rather than disabled. Never export recovery keys, LAPS passwords, credentials or sensitive policy exclusions to the repository. Do not change Secure Boot, encryption, Defender or application-control policy on a production system to generate evidence; use audit-only pilots where supported and an approved rollback path with console access. A firewall allow rule is not proof that the listener exists, and a connection permit is not successful authentication.

**Policy proof:** choose one approved setting, record intended GPO, resultant policy and current runtime configuration; generate one permitted benign action and compare provider, host and event. Record what you could not verify. Read [Group Policy](../../active-directory/docs/active-directory-complete.md) and [logging](../../logging/docs/logging.md) before configuring audit or execution policies.

References: [Windows security documentation](https://learn.microsoft.com/windows/security/), [Windows Defender Firewall](https://learn.microsoft.com/windows/security/operating-system-security/network-security/windows-firewall/), [Windows LAPS](https://learn.microsoft.com/windows-server/identity/laps/laps-overview).
