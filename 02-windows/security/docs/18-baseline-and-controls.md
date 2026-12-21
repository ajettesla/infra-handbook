# Test a Windows security baseline on one machine

A baseline is an approved set of settings for a role and version. A kiosk, file server, domain controller and administrative workstation need different exceptions. Start on an isolated member with console access. Record the responsible policy owner and one business operation that must continue to work.

## Prepare an evidence set

Create a restricted folder using [the initial state procedure](../../logging/docs/README.md#32-save-settings-before-a-change). Protect the reports because they can reveal exclusions and account names.

```powershell
Get-MpComputerStatus | Select-Object AMRunningMode,AntivirusEnabled,RealTimeProtectionEnabled,BehaviorMonitorEnabled,IsTamperProtected,AntivirusSignatureLastUpdated
$pref = Get-MpPreference
$pref | Select-Object PUAProtection,EnableControlledFolderAccess,EnableNetworkProtection,ScanScheduleDay,ScanScheduleTime,MAPSReporting,SubmitSamplesConsent
for ($i=0; $i -lt $pref.AttackSurfaceReductionRules_Ids.Count; $i++) {
    [pscustomobject]@{Rule=$pref.AttackSurfaceReductionRules_Ids[$i];Action=$pref.AttackSurfaceReductionRules_Actions[$i]}
}
Get-NetFirewallProfile -PolicyStore ActiveStore |
    Select-Object Name,Enabled,DefaultInboundAction,DefaultOutboundAction,LogBlocked,LogAllowed |
    Export-Csv "$out\firewall-before.csv" -NoTypeInformation
Get-NetFirewallRule -PolicyStore ActiveStore -Enabled True |
    Select-Object DisplayName,Profile,Direction,Action,PolicyStoreSourceType
Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard |
    Select-Object VirtualizationBasedSecurityStatus,SecurityServicesConfigured,SecurityServicesRunning
```

Check product mode, platform and antivirus provider first. A missing cmdlet on a machine without the role is different from a disabled feature. A policy may appear configured while the feature is unavailable or a different management system owns it.

## Pilot a protection decision

1. In a dedicated test policy use **Computer Configuration → Administrative Templates → Windows Components → Microsoft Defender Antivirus**. Review real-time monitoring, behavior monitoring, cloud-delivered protection, sample submission privacy, potentially unwanted applications, scheduled scans and exclusion ownership. Tamper Protection can reject changes made outside the authorized system.
2. Under Microsoft Defender Exploit Guard → Attack Surface Reduction, pick one supported rule for a defined business application. Record the rule GUID [unique identifier] and existing mode. Pilot Audit mode through the owning policy, preserve all existing rules and assign only to the pilot. Avoid replacing a full rule array with a single entry.
3. Test an authorized workflow, review Defender Operational 1122 audit versus 1121 blocked decisions. Controlled Folder Access uses 1124 audit and 1123 block. Network Protection can report 1125 audit and 1126 block. Check rule ID, path, process, time and actual result. No event is expected if the workflow never meets the rule conditions.
4. Check 5007 for changed settings and inspect 1116 plus 1117 for detection and actual action. Do not infer quarantine from the detection alone. Review `Get-MpThreatDetection` locally under approved access. An optional `Start-MpScan -ScanType QuickScan` exercises scan health. Schedule full scans during an appropriate capacity window.
5. Compare expected business behavior, false positives and user impact. Record a narrow exception, responsible owner and expiration only where justified. Revert the lab assignment and verify effective settings. Leave centrally required protection in place.

Exploit Protection configures system or application mitigations [protections against unsafe program behavior]. SmartScreen assesses reputation. AppLocker and App Control determine application authorization. Windows Sandbox is a disposable environment subject to edition and virtualization requirements. Each has different evidence. Use [application control event tests](../../logging/docs/README.md#624-applocker-and-app-control-decisions).

## Diagnose a firewall decision

Windows Filtering Platform (WFP) supplies filtering mechanisms. Firewall profiles depend on the active network. Check direction, full application or service, protocol, source and destination, interface and active profile. Explicit blocks normally override conflicting allows, and explicit allows override default blocking. Check authenticated exceptions and local policy merging. Rules do not behave as a simple top-to-bottom list.

```powershell
Get-NetConnectionProfile
Get-NetFirewallRule -Enabled True -PolicyStore ActiveStore -Direction Inbound |
    Where-Object DisplayName -like '*WinRM*' |
    Get-NetFirewallPortFilter
Get-NetIPsecRule -PolicyStore ActiveStore
Get-NetIPsecMainModeSA
```

Display names vary by language. Inspect the relevant rule object's application, service and address filters. A connection security rule can require IPsec authentication independently of a firewall allow rule. In Windows Defender Firewall with Advanced Security → Properties inspect each profile's Logging settings. Follow [the WFP and file lab](../../logging/docs/README.md#613-firewall-decisions-and-changes). Compare 5156/5157 decisions, 5152 drops, rule changes and effective settings. A change in default action can be as important as a new rule. Check 4950 and applicable service events if supported. Never switch off a profile simply to test connectivity.

## Review sign-in protection separately

| Control | Scope and verification |
|---|---|
| VBS, HVCI and Memory Integrity | Virtualization-based security isolates selected functions. HVCI protects kernel code integrity. Compare configured and running states, hardware support and driver compatibility |
| LSA Protection and Credential Guard | LSA Protection uses protected process light (PPL) restrictions for LSASS. Credential Guard isolates selected secrets. Check Wininit and DeviceGuard evidence independently |
| Remote Credential Guard and Restricted Admin | Different RDP credential handling and downstream identity behavior. Validate compatibility, Kerberos path and access to a second service before deployment |
| Secure Boot, TPM and BitLocker | Startup integrity, hardware protection and volume encryption. Verify recovery custody before firmware or boot changes |
| LAPS, Hello and authentication silos | Managed local passwords, device-bound sign-in and restrictions on where accounts may authenticate. Check policy and actual sign-in/backup evidence |
| Privileged access workstations and administration tiers | Separate routine productivity, endpoint management and directory control. Restrict where each administrator signs in and review approvals. Evaluate device, identity and resource for each request |

## Report drift and recovery

Use the Microsoft Security Compliance Toolkit and a baseline matching the OS. Compare applicable CIS Benchmarks or DISA STIGs [prescriptive security configuration guides] only when selected by the organization. Record conflicting guidance, business exceptions, expiration dates and post-change checks. Server 2025 OSConfig instructions do not automatically apply to Server 2022.

After refreshing a test policy, capture the same fields again to a different file. Compare normalized fields by profile and retain the effective GPO report.

```powershell
$before = Import-Csv "$out\firewall-before.csv"
$after = Get-NetFirewallProfile -PolicyStore ActiveStore |
    Select-Object Name,Enabled,DefaultInboundAction,DefaultOutboundAction,LogBlocked,LogAllowed |
    ConvertTo-Csv -NoTypeInformation | ConvertFrom-Csv
Compare-Object $before $after -Property Name,Enabled,DefaultInboundAction,DefaultOutboundAction,LogBlocked,LogAllowed
```

No difference covers only those fields. Separately record password and lockout policy, rights, audit settings, protocol restrictions, installed and pending updates, application control status and vulnerability remediation evidence. For each deviation keep expected state, observed value, owner, risk, correction, exception expiry and a repeated functional test.

## Sources and next steps

- [Defender rule and folder events](https://learn.microsoft.com/en-us/defender-endpoint/attack-surface-reduction-windows-events)
- [Deploy attack surface reduction rules](https://learn.microsoft.com/en-us/defender-endpoint/attack-surface-reduction-rules-deployment-test)
- [Firewall rule precedence](https://learn.microsoft.com/en-us/windows/security/operating-system-security/network-security/windows-firewall/rules)
- [Microsoft security baselines](https://learn.microsoft.com/en-us/windows/security/threat-protection/windows-security-configuration-framework/windows-security-baselines)
- [Server 2025 OSConfig baselines](https://learn.microsoft.com/en-us/windows-server/security/osconfig/osconfig-how-to-configure-security-baselines)
- [Protected accounts](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/appendix-c--protected-accounts-and-groups-in-active-directory)
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging book](../../logging/docs/README.md)

