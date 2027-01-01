# Credential Guard, LSA protection, VBS and memory integrity

**Chapter 19 · Further study 19.07**

[Main book](security-complete.md) · [Previous → App Control](app-control-code-integrity.md) · [Next → Boot and encryption](boot-disk-encryption.md)

> Windows 11 and Server 2022/2025; features depend on hardware, edition, build and role. Use a disposable VM and console. Live validation pending. Read [kernel and drivers](../../internals/docs/kernel-drivers-memory.md) and [credential protection](../../authentication/docs/credential-protection.md).

## 1. Why ordinary process permissions are not enough

The Local Security Authority (LSA) authenticates users and constructs security context. Its LSASS process holds sensitive authentication state; it is a valuable target. Windows applies distinct mechanisms to protect authentication material and kernel integrity.

```mermaid
flowchart TD
    H["Hardware virtualization / hypervisor"] --> V["VBS isolated execution environment"]
    V --> I["Isolated LSA (when Credential Guard runs)"]
    V --> C["Hypervisor-protected Code Integrity (HVCI)"]
    L["Normal-world LSASS"] -->|"Controlled interface"| I
    P["LSA protected process light (PPL)"] --> L
    C --> K["Kernel executable memory and driver trust"]
    L --> T["Logon sessions and access tokens"]
```

Virtualization-based security (VBS) uses isolation provided by the hypervisor and secure kernel. Credential Guard protects supported domain credentials (including certain NTLM secrets and Kerberos TGTs) from exposure in ordinary OS memory. It does not make every application password, local account, service secret, session token or ticket immune to theft. LSA protection (PPL) restricts access to LSASS by processes and loading of unsuitable LSA code; it is not the same as VBS. HVCI, also called memory integrity, protects kernel code integrity with virtualization isolation. Vulnerable driver blocking and App Control complement these protections.

| Control | Scope | Not proof of |
|---|---|---|
| Credential Guard | Isolation of supported authentication material | No stolen tickets or compromised domain controllers |
| LSA protection | LSASS protected process access/loading | Credential Guard running |
| Memory integrity | Kernel code integrity protection | All drivers safe |
| Remote Credential Guard | Supported RDP credential handling using Kerberos | Server or user session uncompromised |

## 2. Check prerequisites and running status

```powershell
Get-CimInstance Win32_ComputerSystem |
    Select-Object Manufacturer,Model,HypervisorPresent
Get-Tpm | Select-Object TpmPresent,TpmReady
Confirm-SecureBootUEFI
$dg = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard
$dg | Select-Object VirtualizationBasedSecurityStatus,SecurityServicesConfigured,
    SecurityServicesRunning,AvailableSecurityProperties,RequiredSecurityProperties
Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name RunAsPPL,RunAsPPLBoot -ErrorAction SilentlyContinue
```

VirtualizationBasedSecurityStatus: 0 not enabled, 1 enabled but not running, 2 running. SecurityServicesConfigured and SecurityServicesRunning are arrays; value 1 means Credential Guard and 2 means memory integrity, not a count. Newer services can have additional values. A registry flag or Device Guard policy alone is not evidence of runtime status. Firmware, VM nested virtualization, vTPM, incompatible drivers and Windows role restrictions must be considered. Correct defaults differ by release.

## 3. Pilot configuration without trapping administrative access

In a fresh lab snapshot, use GPMC with a dedicated workstation OU or local gpedit.msc. Under Computer Configuration > Administrative Templates > System > Device Guard, configure Turn On Virtualization Based Security. Select requirements supported by the lab hardware and select Credential Guard **Enabled without UEFI lock** for the pilot if available. In System > Local Security Authority, Configure LSASS to run as a protected process, choose **Enabled without UEFI lock** for an supported pilot. Memory integrity can be configured under VBS policy or Windows Security > Device security > Core isolation details. Inspect existing GPOs and driver compatibility first. Some settings require restart.

Run gpresult /scope computer /v after policy refresh, then reboot with console access and rerun the CIM queries. Verify normal sign-in, Kerberos network access, administrative tools and original workload. Never alter a DC or production host without an approved role-specific plan. Do not disable an existing protection to compare behavior. Recovery from locked firmware settings needs documented Microsoft procedures and authorized console access. Restore the disposable lab snapshot only after checking evidence.

## 4. Runtime logs

```powershell
Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='Microsoft-Windows-Wininit';
    Id=12,13,14,15,16,17;StartTime=(Get-Date).AddDays(-2)} -MaxEvents 25
Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-CodeIntegrity/Operational';
    Id=3033,3063,3065,3066;StartTime=(Get-Date).AddDays(-2)} -MaxEvents 25
```

Wininit 12 is evidence of LSASS starting as a protected process; 13 reports Credential Guard startup; 14–17 concern configuration or problems (read the message and build). Code Integrity events 3065/3066 can describe LSA audit incompatibilities; 3033/3063 can identify incompatible code under enforcement. Check the actual channel, policy and message; do not conclude every Code Integrity event involves LSA. Device Guard CIM values and normal function are stronger evidence than a missing event. For details on sign-in, credentials and remote sessions, return to [authentication](../../authentication/docs/credential-protection.md) and [RDP](../../remote-management/docs/rdp-rds.md).

**References:** [Credential Guard](https://learn.microsoft.com/en-us/windows/security/identity-protection/credential-guard/) · [LSA protection](https://learn.microsoft.com/en-us/windows-server/security/credentials-protection-and-management/configuring-additional-lsa-protection) · [Memory integrity](https://learn.microsoft.com/en-us/windows/security/hardware-security/enable-virtualization-based-protection-of-code-integrity).
