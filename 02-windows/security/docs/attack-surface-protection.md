# Attack Surface Reduction, Controlled Folder Access and Exploit Protection

**Chapter 19 · Further study 19.03**

[Main book](security-complete.md) · [← Defender Antivirus](defender-antivirus.md) · [Next → Firewall and WFP](firewall-wfp.md)

> Use a dedicated disposable endpoint with Microsoft Defender Antivirus available. Windows build, product mode, policy ownership, rule dependencies and actual feature support vary. Live validation pending.

## 1. Different protection decisions

```mermaid
flowchart TD
    A["Application attempts action"] --> B["ASR: behavior-specific rule"]
    A --> C["CFA: protected folder write decision"]
    A --> D["Exploit Protection: process mitigation"]
    A --> E["Network Protection: destination reputation"]
    B --> F["Audit / block / supported warn"]
    C --> F
    D --> G["System or application mitigation"]
    E --> F
    F --> L["Defender Operational"]
    G --> M["Security-Mitigations / related provider"]
```

ASR rules restrict defined classes of behavior, not arbitrary user-authored regular expressions. Controlled Folder Access (CFA) restricts writes by untrusted applications to selected folders; it supplements NTFS ACLs, does not replace backup or disk encryption. Exploit Protection configures memory/process mitigations. Network Protection evaluates connections using protection intelligence; it is not a replacement for WFP firewall rules. SmartScreen reputation for apps/downloads/web differs from local antivirus verdict. Some features require cloud-delivered intelligence; here identify that dependency without configuring cloud products.

| ASR action | Numeric policy value | Interpretation |
|---|---|---|
| Disabled | 0 | Rule not enforced by this configured entry; not recommended as a trial |
| Block | 1 | Prevents qualifying action |
| Audit | 2 | Records would-block, does not block |
| Warn | 6 | Warning/block with restricted user override where supported; varies by rule/build |
| Not configured | absent or policy-defined | Other management policies/defaults can apply |

Microsoft recommends standard protective rules in Block for supported scenarios; test new rules before rollout. Never turn a currently enforced rule into audit merely to demonstrate activity.

## 2. ASR rule catalogue

Use [machine-readable ASR rule reference](../config/asr-rule-reference.csv). It contains the 19 rules documented in the Microsoft reference consulted for this writing pass. The names below are short teaching labels; use GUID to join event/action maps. Rule applicability differs by Windows version, role and management method. Some rules have limited exclusions, newer features or Warn restrictions. Confirm exact supported rules and prerequisites with the linked Microsoft reference before enabling.

| GUID | Target behavior | Investigate |
|---|---|---|
| 56a863a9-875e-4185-98a7-b882c64b5ce5 | vulnerable driver saved | driver source and approval |
| 9e6c4e1f-7d60-472f-ba1a-a39ef669e4b2 | LSASS access protection | process and legitimacy; high audit rate |
| e6db77e5-3df2-4cf1-b95a-636979351e5b | WMI subscription persistence | management registration context |
| 7674ba52-37eb-4a4f-a9a1-f0f9a1619a2c | Adobe Reader child process | PDF workflow |
| d4f940ab-401b-4efc-aadc-ad5f3c50688a | Office child process | parent, child, installation path |
| be9ba2d9-53ea-4cdc-84e5-9b1eeee46550 | executable mail content | approved attachment path |
| 01443614-cd74-433a-b99e-2ecdc07bfc25 | executable trust/prevalence | intelligence availability |
| 5beb7efe-fd9a-4556-801d-275e5ffc04cc | obfuscated script | approved script and AMSI |
| d3e037e1-3eb8-44c8-a917-57927947596d | downloaded file launched by JS/VBS | context of authorized script |
| 3b576869-a4ec-4529-8536-b80a7769e899 | Office creates executable | generated file and authoring workflow |
| 75668c1f-73b5-4cf0-bb93-3ecf5cb7cc84 | Office injection | observe only approved evidence |
| 26190899-1602-49e8-8b27-eb1d0a1ce869 | Office communication child | communication workflow |
| d1e49aac-8f56-4280-b9ba-993a6d77406c | PsExec/WMI process | approved remote management |
| 33ddedf1-c6e0-47cb-833e-de6133960387 | Safe Mode reboot request | approved maintenance |
| b2b3f03d-6a65-4f7b-a9c7-1c7ef74a9ba4 | untrusted USB executable | removable-device context |
| c0033c00-d16d-4114-a5a0-dc9b3a7d2ceb | impersonated/copied system tool | signer, actual path |
| a8f5898e-1dc8-49a9-9878-85004b8a61e6 | Exchange webshell creation | supported Exchange role, not general IIS |
| 92e97fa1-2edf-4476-bdd6-9dd0b4dddc7b | Office macro Win32 calls | macro owner and necessity |
| c1db55ab-c21a-4637-bb3f-a12568109d35 | ransomware behavior | intelligence, signed file and application context |

Rules relating to executable prevalence, obfuscated scripts and ransomware depend on cloud-delivered protection; treat unavailable dependency as not tested, not a false negative. LSASS and Office injection rules do not support Warn in cited documentation. No credential extraction, WMI persistence creation, injection, forced restart, ransomware or webshell test is necessary. Observe existing approved data or use official benign demonstration resources in an isolated lab.

## 3. Read rule state, configure scoped pilot

```powershell
$p=Get-MpPreference -ErrorAction Stop
$ids=@($p.AttackSurfaceReductionRules_Ids | Where-Object {$_})
$actions=@($p.AttackSurfaceReductionRules_Actions)
if ($ids.Count -ne $actions.Count) { throw 'Rule/action arrays differ; inspect provider' }
$catalog=Import-Csv .\config\asr-rule-reference.csv
for ($i=0; $i -lt $ids.Count;$i++) {
    $label=$catalog | Where-Object RuleGuid -eq $ids[$i]
    [pscustomobject]@{Guid=$ids[$i];Action=$actions[$i];Rule=$label.Rule}
}
```

Group Policy: Computer Configuration → Administrative Templates → Windows Components → Microsoft Defender Antivirus → Microsoft Defender Exploit Guard → Attack Surface Reduction → Configure Attack Surface Reduction rules. Create separate pilot policy linked only to approved lab OU, Enable and Show; enter exact GUID and intended mode (2 for new audit pilot). Keep existing rules unchanged, compare effective values after gpupdate. Don't assume GPO configured = runtime enforcement.

For standalone isolated VM only, before new audit rule record full state in restricted folder and confirm rule absent (do not overwrite existing values). Pick benign Office-child rule only if Office installed and supported. Use installed Get-Help and authorized owner; commands commented to avoid blind execution.

```powershell
$id='d4f940ab-401b-4efc-aadc-ad5f3c50688a'
if (@((Get-MpPreference).AttackSurfaceReductionRules_Ids) -contains $id) {
    throw 'Rule already configured; do not change existing protection'
}
# Add-MpPreference -AttackSurfaceReductionRules_Ids $id -AttackSurfaceReductionRules_Actions AuditMode
# Get-MpPreference shows current rules; verify exact entry, existing unchanged.
```

Set-MpPreference with a single ID may replace list, not append. Add-MpPreference for targeted addition where supported. In lab use normal approved Office workflow or official demonstration, record whether it qualifies; launching unrelated app won't trigger ASR. If ordinary workflow yields no audit record, state "no qualifying event observed." Never create a dangerous document or malicious macro. Rollback owning lab-only policy assignment or restore only exact newly added pilot setting under owner; maintain existing protections, verify resultant status and events.

## 4. Controlled Folder Access and Exploit Protection

CFA GPO under Microsoft Defender Exploit Guard → Controlled Folder Access. Protected folders include defaults and optional additions. Use an isolated new directory containing only synthetic text, document current policy and existing folders. Through owning test GPO add that directory, set Audit if CFA not already enforced. Do not reduce Block to Audit. Read Get-MpPreference EnableControlledFolderAccess and review configured folders privately. An approved app writing the file may not trigger event; lack of event isn't failure proof. Inspect actual blocked/audited process, target path and action, use official benign demonstration if authorized. No destructive file activity. Never broadly allow arbitrary apps or remove protected folders. Restore only the test assignment.

Exploit Protection includes DEP (non-executable memory enforcement), ASLR (address randomization), CFG (control-flow validity), ACG (dynamic code restrictions), code integrity guard and process-specific mitigations. System defaults can differ from per-program overrides. Hardware and OS support matter. Check actual configuration; do not enable all mitigations on critical services (compatibility risks).

```powershell
Get-ProcessMitigation -System
Get-ProcessMitigation -Name notepad.exe
# Export all settings only to existing private path before an approved test:
# Get-ProcessMitigation -RegistryConfigFilePath $approvedXml
```

Windows Security → App & browser control → Exploit protection settings → Program settings. On dedicated VM select separately approved harmless executable, inspect system defaults, choose supported audit mode for a particular mitigation (e.g. child-process audit where supported) and observe normal workload. Reopen program so process settings apply. Export resulting XML; GPO deployment uses owner-reviewed XML accessible to target computers. Import with supported Set-ProcessMitigation policy mechanisms only under approved rollout; avoid global replacement. Use original export/own policy and console recovery to revert pilot. DEP/CFG/ASLR may not have all audit modes. Network Protection also has audit/block modes; verify connected intelligence requirements and actual destination event instead of visiting malicious site.

## 5. Event IDs

| Defender Operational ID | Decision |
|---|---|
| 1121 / 1122 | ASR block / audit |
| 1129 | user overrides Warn block where supported |
| 1123 / 1124 | CFA block / audit |
| 1127 / 1128 | sector-write CFA block / audit |
| 1125 / 1126 | Network Protection audit / block |
| 5007 | setting changed |

Exploit Protection events in Microsoft-Windows-Security-Mitigations/UserMode and KernelMode (validate actual channel/provider): 1/2 ACG audit/enforce, 3/4 child process, 5/6 low-integrity images, 7/8 remote images, 9/10 win32k, 11/12 code integrity guard, 13/14 EAF, 15/16 EAF+, 17/18 IAF, 19/20 ROP stack pivot, 21/22 caller check, 23/24 simulated execution. Other providers: WER-Diagnostics Operational 5 CFG block; Win32k Operational 260 untrusted font. These are provider-scoped, not Security event IDs.

```powershell
Get-WinEvent -FilterHashtable @{
    LogName='Microsoft-Windows-Windows Defender/Operational';Id=1121,1122,1123,1124,1125,1126,1127,1128,1129,5007
    StartTime=(Get-Date).AddHours(-2)
} -MaxEvents 50 | Select TimeCreated,Id,ProviderName,RecordId
Get-WinEvent -ListLog '*Security-Mitigations*' -Force | Select LogName,IsEnabled,RecordCount
```

Use actual rule GUID and mode with original process and decision. No event if disabled, unavailable, no matching behavior or lost logs. Confirm correct provider, functional result and configuration/source policy, then verify collection. Events do not prove attacker intent.

References: [ASR rule GUIDs and support](https://learn.microsoft.com/en-us/defender-endpoint/attack-surface-reduction-rules-reference) · [ASR events](https://learn.microsoft.com/en-us/defender-endpoint/attack-surface-reduction-windows-events) · [Exploit Protection XML](https://learn.microsoft.com/en-us/windows/threat-protection/windows-defender-exploit-guard/import-export-exploit-protection-emet-xml).
