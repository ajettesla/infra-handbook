# Windows Security

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Pilot endpoint controls, preserve investigation evidence and test an independent restore. Understand security baselines, protection controls, and recovery procedures for Windows endpoints.

## Host Protection and Recovery

### 1. Establish a baseline

A baseline [reviewed starting configuration] includes build and update revision, installed roles, local administrators, interactive and service logon rights, listening services, effective audit settings, firewall profile, approved software and recovery status. Download the matching Microsoft security baseline and compare with the current GPOs. Use separate role policies. Record the owner and reason for every exception, a review date and a way to reverse the change.

```powershell
# Collect baseline evidence
Get-NetFirewallProfile | Select-Object Name, Enabled, DefaultInboundAction, LogBlocked, LogAllowed
Get-MpComputerStatus | Select-Object AMRunningMode, AntivirusEnabled, RealTimeProtectionEnabled, AntivirusSignatureLastUpdated
Get-MpPreference | Select-Object EnableControlledFolderAccess, AttackSurfaceReductionRules_Ids, AttackSurfaceReductionRules_Actions
Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard |
    Select-Object VirtualizationBasedSecurityStatus, SecurityServicesConfigured, SecurityServicesRunning
```

Feature availability varies. Missing Defender cmdlets can reflect an absent role or another product. "Configured" and "running" may differ when the VM lacks virtualization extensions or firmware support. Never treat an empty result as a compliant host.

### 2. Pilot a protection decision

1. In a dedicated test policy use **Computer Configuration → Administrative Templates → Windows Components → Microsoft Defender Antivirus**. Review real-time monitoring, behavior monitoring, cloud-delivered protection, sample submission privacy, potentially unwanted applications, scheduled scans and exclusion ownership. Tamper Protection can reject changes made outside the authorized system.
2. Under Microsoft Defender Exploit Guard → Attack Surface Reduction, pick one supported rule for a defined business application. Record the rule GUID [unique identifier] and existing mode. Pilot Audit mode through the owning policy, preserve all existing rules and assign only to the pilot. Avoid replacing a full rule array with a single entry.
3. Test an authorized workflow, review Defender Operational 1122 audit versus 1121 blocked decisions. Controlled Folder Access uses 1124 audit and 1123 block. Network Protection can report 1125 audit and 1126 block. Check rule ID, path, process, time and actual result. No event is expected if the workflow never meets the rule conditions.
4. Check 5007 for changed settings and inspect 1116 plus 1117 for detection and actual action. Do not infer quarantine from the detection alone. Review `Get-MpThreatDetection` locally under approved access. An optional `Start-MpScan -ScanType QuickScan` exercises scan health. Schedule full scans during an appropriate capacity window.
5. Compare expected business behavior, false positives and user impact. Record a narrow exception, responsible owner and expiration only where justified. Revert the lab assignment and verify effective settings. Leave centrally required protection in place.

### 3. Diagnose a firewall decision

Windows Filtering Platform (WFP) supplies filtering mechanisms. Firewall profiles depend on the active network. Check direction, full application or service, protocol, source and destination, interface and active profile. Explicit blocks normally override conflicting allows, and explicit allows override default blocking. Check authenticated exceptions and local policy merging. Rules do not behave as a simple top-to-bottom list.

```powershell
# Check firewall profile state
Get-NetConnectionProfile
Get-NetFirewallRule -Enabled True -PolicyStore ActiveStore -Direction Inbound |
    Where-Object DisplayName -like '*WinRM*' |
    Get-NetFirewallPortFilter
Get-NetIPsecRule -PolicyStore ActiveStore
Get-NetIPsecMainModeSA

# Display names vary by language. Inspect the relevant rule object's application, service and address filters.
# A connection security rule can require IPsec authentication independently of a firewall allow rule.
# In Windows Defender Firewall with Advanced Security → Properties inspect each profile's Logging settings.
# Follow [the WFP and file lab](../../logging/docs/README.md#613-firewall-decisions-and-changes).
# Compare 5156/5157 decisions, 5152 drops, rule changes and effective settings.
# A change in default action can be as important as a new rule. Check 4950 and applicable service events if supported.
# Never switch off a profile simply to test connectivity.
```

### 4. Review sign-in protection separately

| Control | Scope and verification |
|---|---|
| VBS, HVCI and Memory Integrity | Virtualization-based security isolates selected functions. HVCI protects kernel code integrity. Compare configured and running states, hardware support and driver compatibility |
| LSA Protection and Credential Guard | LSA Protection uses protected process light (PPL) restrictions for LSASS. Credential Guard isolates selected secrets. Check Wininit and DeviceGuard evidence independently |
| Remote Credential Guard and Restricted Admin | Different RDP credential handling and downstream identity behavior. Validate compatibility, Kerberos path and access to a second service before deployment |
| Secure Boot, TPM and BitLocker | Startup integrity, hardware protection and volume encryption. Verify recovery custody before firmware or boot changes |
| LAPS, Hello and authentication silos | Managed local passwords, device-bound sign-in and restrictions on where accounts may authenticate. Check policy and actual sign-in/backup evidence |
| Privileged access workstations and administration tiers | Separate routine productivity, endpoint management and directory control. Restrict where each administrator signs in and review approvals. Evaluate device, identity and resource for each request |

### 5. Report drift and recovery

Use the Microsoft Security Compliance Toolkit and a baseline matching the OS. Compare applicable CIS Benchmarks or DISA STIGs [prescriptive security configuration guides] only when selected by the organization. Record conflicting guidance, business exceptions, expiration dates and post-change checks. Server 2025 OSConfig instructions do not automatically apply to Server 2022.

After refreshing a test policy, capture the same fields again to a different file. Compare normalized fields by profile and retain the effective GPO report.

```powershell
# Compare firewall before and after
$before = Import-Csv "$out\firewall-before.csv"
$after = Get-NetFirewallProfile -PolicyStore ActiveStore |
    Select-Object Name,Enabled,DefaultInboundAction,DefaultOutboundAction,LogBlocked,LogAllowed |
    ConvertTo-Csv -NoTypeInformation | ConvertFrom-Csv
Compare-Object $before $after -Property Name,Enabled,DefaultInboundAction,DefaultOutboundAction,LogBlocked,LogAllowed
```

No difference covers only those fields. Separately record password and lockout policy, rights, audit settings, protocol restrictions, installed and pending updates, application control status and vulnerability remediation evidence. For each deviation keep expected state, observed value, owner, risk, correction, exception expiry and a repeated functional test.

## Test a Windows security baseline on one machine

### Prepare an evidence set

Create a restricted folder using [the initial state procedure](../../logging/docs/README.md#32-save-settings-before-a-change). Protect the reports because they can reveal exclusions and account names.

```powershell
# Prepare restricted folder
$out = Join-Path $env:USERPROFILE ('SecurityBook-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $out -ErrorAction Stop | Out-Null
```

### Pilot a protection decision

1. In a dedicated test policy use **Computer Configuration → Administrative Templates → Windows Components → Microsoft Defender Antivirus**. Review real-time monitoring, behavior monitoring, cloud-delivered protection, sample submission privacy, potentially unwanted applications, scheduled scans and exclusion ownership. Tamper Protection can reject changes made outside the authorized system.
2. Under Microsoft Defender Exploit Guard → Attack Surface Reduction, pick one supported rule for a defined business application. Record the rule GUID and existing mode. Pilot Audit mode through the owning policy, preserve all existing rules and assign only to the pilot.
3. Test an authorized workflow, review Defender Operational 1122 audit versus 1121 blocked decisions.
4. Check 5007 for changed settings and inspect 1116 plus 1117 for detection and actual action.
5. Compare expected business behavior, false positives and user impact. Record a narrow exception, responsible owner and expiration only where justified. Revert the lab assignment and verify effective settings. Leave centrally required protection in place.

### Diagnose a firewall decision

Check direction, full application or service, protocol, source and destination, interface and active profile. Explicit blocks normally override conflicting allows, and explicit allows override default blocking.

### Review sign-in protection separately

| Control | Scope and verification |
|---|---|
| VBS, HVCI and Memory Integrity | Virtualization-based security isolates selected functions. |
| LSA Protection and Credential Guard | LSA Protection uses protected process light (PPL) restrictions for LSASS. |
| Remote Credential Guard and Restricted Admin | Different RDP credential handling. |
| Secure Boot, TPM and BitLocker | Startup integrity, hardware protection and volume encryption. |
| LAPS, Hello and authentication silos | Managed local passwords, device-bound sign-in. |
| Privileged access workstations and administration tiers | Separate routine productivity, endpoint management and directory control. |

### Report drift and recovery

Use the Microsoft Security Compliance Toolkit and a baseline matching the OS. Record conflicting guidance, business exceptions, expiration dates and post-change checks.

## Sources and next steps

- [Configure Policy Settings for Windows LAPS](https://learn.microsoft.com/en-us/windows-server/identity/laps/laps-management-policy-settings) · Microsoft
- [Microsoft Defender Antivirus event IDs and error codes](https://learn.microsoft.com/en-us/defender-endpoint/troubleshoot-microsoft-defender-antivirus?view=o365-worldwide) · Microsoft
- [Understanding App Control event IDs](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/app-control-for-business/operations/event-id-explanations) · Microsoft
- [Configure added LSA protection](https://learn.microsoft.com/en-us/windows-server/security/credentials-protection-and-management/configuring-additional-lsa-protection) · Microsoft
- [BitLocker recovery overview](https://learn.microsoft.com/en-us/windows/security/operating-system-security/data-protection/bitlocker/recovery-overview) · Microsoft
- [Windows Server Update Services (WSUS) Overview](https://learn.microsoft.com/en-us/windows-server/administration/windows-server-update-services/get-started/windows-server-update-services-wsus) · Microsoft
- [Microsoft Security Compliance Toolkit Guide](https://learn.microsoft.com/en-us/windows/security/operating-system-security/device-management/windows-security-configuration-framework/security-compliance-toolkit-10) · Microsoft
- [Active Directory Forest Recovery - Procedures](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-procedures) · Microsoft
- [DeviceProcessEvents table in the advanced hunting schema](https://learn.microsoft.com/en-us/microsoft-365/security/defender/advanced-hunting-deviceprocessevents-table?view=o365-worldwide) · Microsoft
- [Use Windows LAPS event logs](https://learn.microsoft.com/en-us/windows-server/identity/laps/laps-management-event-log) · Microsoft
- [Configure an AppLocker policy for audit only](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/app-control-for-business/applocker/configure-an-applocker-policy-for-audit-only) · Microsoft
- [BitLocker FAQ](https://learn.microsoft.com/en-us/windows/security/operating-system-security/data-protection/bitlocker/faq?adhoc_referrer=5643158014) · Microsoft
- [Troubleshooting with the Windows Sysinternals Tools](https://learn.microsoft.com/en-us/sysinternals/resources/troubleshooting-book) · Microsoft
- [Windows LAPS Overview: Manage Admin Passwords](https://learn.microsoft.com/en-us/windows-server/identity/laps/laps-overview) · Microsoft
- [AD Forest Recovery - Backing up the System State data](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-backing-up-system-state) · Microsoft
- [wbadmin get versions](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wbadmin-get-versions) · Microsoft
- [Attack surface reduction events in Windows Event Viewer](https://learn.microsoft.com/en-us/defender-endpoint/attack-surface-reduction-windows-events) · Microsoft
