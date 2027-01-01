# App Control for Business (WDAC) and Code Integrity

**Chapter 19 · Further study 19.06**

[Main book](security-complete.md) · [Previous → AppLocker](applocker.md) · [Next → Credential and kernel protection](credential-kernel-protection.md)

> Disposable lab with a validated recovery path. Windows Defender Application Control (WDAC) is now called App Control for Business. Feature/command availability varies. Live validation pending.

## 1. Policy is about trust in executable code

Code Integrity checks code under Windows trust rules. App Control can restrict kernel-mode code and, with user-mode code integrity (UMCI), user-mode binaries and supported script hosts/installers. It is distinct from per-user AppLocker rules. Signed code can still be vulnerable or malicious; App Control reduces eligible code, while antivirus inspects content and behavior.

```mermaid
flowchart TD
    A["Code: executable, DLL, driver or supported script"] --> I["Code Integrity / integrated host"]
    P["Base policy IDs and rule options"] --> I
    S["Authorized supplemental policies"] --> P
    T["Signer, file attributes, hash, supported trust sources"] --> I
    I --> D{"Policy permits code?"}
    D -->|"Audit mode"| E["Record would-block"]
    D -->|"Enforce mode"| B["Allow or block"]
    B --> L["Code Integrity operational events"]
    E --> L
```

A base policy defines the initial rules. Supplemental policies expand an associated base when that base permits them. With multiple enforced base policies, code must satisfy the applicable bases; a supplemental allow is not a general override of a deny. Driver allow rules, Microsoft vulnerable driver blocklist, signature and boot requirements need separate review. Managed Installer and reputation-based authorization have their own prerequisites; this on-premises lesson uses explicit trust rules, not a cloud service.

| Rule level (ConfigCI) | What it recognizes |
|---|---|
| Hash | Specific file; update needs new hash |
| Publisher | Signer identity at documented matching level |
| FilePublisher | Signer and relevant file attributes/version |
| SignedVersion | Signer and version constraint |
| FilePath | Path rule where supported; protect directory from user write |

## 2. Inspect code and policy

```powershell
Get-AuthenticodeSignature -FilePath "$env:windir\System32\notepad.exe"
Get-Command -Module ConfigCI
Get-ChildItem "$env:windir\schemas\CodeIntegrity\ExamplePolicies" -ErrorAction SilentlyContinue
if (Get-Command CiTool.exe -ErrorAction SilentlyContinue) {
    CiTool.exe -lp
}
Get-WinEvent -ListLog 'Microsoft-Windows-CodeIntegrity/Operational'
```

CiTool management is available on supported versions, including Windows 11 22H2+ and Windows Server 2025. Do not assume it exists on Server 2022. Follow the supported version-specific deployment method. The policy format, active policies, signatures and policy IDs matter. Do not delete active policy files to troubleshoot.

## 3. Lab: prepare a reviewed audit policy offline

1. In an isolated VM, use a Microsoft example base appropriate to your version or the official App Control policy wizard. Make an editable XML copy in a private lab folder. Preserve unique policy IDs; inspect policy ID/base policy ID, rule options, and signer/file rules. Never create an allow policy by scanning an untrusted whole system.
2. For an independently reviewed unsigned test base, apply Audit Mode (option 3) to the XML. Verify the actual contents. Do not alter existing enforced policy options or signed enforcement policies.
3. Convert the XML to a binary policy. This step creates a file, not a deployed policy.

```powershell
$policyDir = 'C:\HB19\AppControl'
$xml = Join-Path $policyDir 'Reviewed-Audit-Base.xml'
# Existing reviewed lab XML; never point at a live policy.
Set-RuleOption -FilePath $xml -Option 3
[xml]$p = Get-Content -LiteralPath $xml
$p.SiPolicy.PolicyID
$p.SiPolicy.BasePolicyID
$p.SiPolicy.Rules.Rule.Option
$policyId = [string]$p.SiPolicy.PolicyID
$binary = Join-Path $policyDir ($policyId + '.cip')
ConvertFrom-CIPolicy -XmlFilePath $xml -BinaryFilePath $binary
Get-Item $binary
```

If you need to propose rules for a clean, controlled application directory, New-CIPolicy supports -ScanPath, -FilePath, -Level FilePublisher, -Fallback SignedVersion,Publisher,Hash, -UserPEs and -MultiplePolicyFormat on supported systems. Review the output carefully, including all fallback decisions. This is policy authoring, not an invitation to trust every discovered application.

4. Deployment is optional after snapshot/recovery verification and approval; on a supported version CiTool.exe -up binaryPath deploys/updates the specified policy, and CiTool.exe -lp lists policies. Follow Microsoft's deployment instructions for reboot and format requirements. Audit mode only; do not promote to enforcement yet. Existing enforcement still applies. If audit deployment itself fails, restore the isolated VM snapshot in accordance with its recovery plan. Signed policies and UEFI-protected controls need their documented removal procedure, not arbitrary file deletion.
5. Run normal reviewed applications and maintenance tasks. Compare runtime events to expected decisions. An audit event is evidence that the code would fail a policy condition, not a malware verdict.

## 4. Evidence and policy changes

```powershell
Get-WinEvent -FilterHashtable @{
    LogName='Microsoft-Windows-CodeIntegrity/Operational'
    Id=3076,3077,3089,3099
    StartTime=(Get-Date).AddHours(-1)
} -MaxEvents 50 | Select-Object TimeCreated,Id,ProviderName,RecordId,ActivityId
```

| Event | Meaning |
|---|---|
| 3076 | App Control audit decision (would block) |
| 3077 | App Control enforcement block |
| 3089 | Signature information associated with a decision |
| 3099 | Policy loaded |
| 8028 / 8029 | Supported script/MSI audit / block decisions in AppLocker MSI and Script channel |

Correlate signing information via ActivityID when present and compare original XML, policy identifiers, image and signature status. Do not treat an event without its provider/channel as uniquely identified. Event 3099 by itself does not prove a particular app is blocked. Inventory normal apps, install/update paths, drivers, signed boot agents and emergency access before moving to enforce. Document approved exception owner, purpose, expiry and review scope.

**References:** [App Control policy design](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/app-control-for-business/design/appcontrol-design-guide) · [Multiple policies](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/app-control-for-business/design/deploy-multiple-appcontrol-policies) · [CiTool commands](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/app-control-for-business/operations/citool-commands).
