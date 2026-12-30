# 11.05 — Credential stores, DPAPI, smart cards, Windows Hello and security boundaries

[← 11.04 Service authentication](service-authentication-delegation.md) · [Chapter guide](../../11-authentication/README.md) · [11.06 Audit and investigation →](authentication-evidence.md)

**Scope:** on-premises Windows 11 / Server 2022/2025. No cloud identity configuration. Use only disposable accounts and synthetic markers; no dumping, extraction or export of real credential material. Read [04 accounts](../../accounts/docs/accounts-complete.md), [12 certificates](../../certificates/docs/certificates-complete.md) and [13 AD FS](../../ad-fs/docs/ad-fs-complete.md) before certificate-dependent projects. Live validation pending.

## 1. What Windows stores and why

Credentials are not all stored in one place. The authentication subsystem needs protected account/verifier information, session state, keys and ticket data. Apps may also persist credentials for future connections. Authorization tokens have distinct content/lifetime. This table describes responsibilities, not methods for accessing protected material.

| Store / facility | Responsibility | How to administer safely |
|---|---|---|
| Local SAM | Local account authority | LocalAccounts cmdlets, authorized password changes |
| AD DS (NTDS) | Domain identity authority | AD cmdlets and delegated operations |
| LSA/LSASS | Logon sessions, credential-related state, policy | Supported identity/service tools, event logs, protection inventory |
| Cached domain logon verification | Eligible offline interactive domain login | Policy and normal sign-in evidence |
| Kerberos ticket cache | Ticket/session context for LUID | Current authorized klist metadata |
| Credential Manager | Saved credentials for applicable apps/targets | User-facing manager, cmdkey inventory; approved removal |
| DPAPI | Protect user/machine application data | Documented APIs, synthetic test |
| Certificate store and CNG/CAPI providers | Certificate and key references, private key protections | certlm/certmgr, certutil metadata, trusted CA admin |
| TPM or smart card | Hardware-backed key operations when configured | Supported enrollment, PIN/key recovery process |
| Windows LAPS | Managed local administrator password backed up to AD in this course | Delegated authorized support; no password logging |
| gMSA | Managed service identity password lifecycle | Approved host eligibility, Test-ADServiceAccount |

Protect not only passwords but also every valid authentication artifact. A credential is different from an identity SID, access token, certificate or saved target name. BitLocker protects disks at rest, not arbitrary secrets accessible to a running authorized process. EFS and RMS protect different data surfaces. See [08 storage](../../storage/docs/storage-complete.md) and [AD RMS](../../active-directory/docs/ad-rms.md).

## 2. Credential Manager and cmdkey

Credential Manager manages saved Windows and other supported credentials for the current security context. A saved credential target name is not proof of attempted/successful logon. Applications may also have their own vaults or service-account configuration separate from Credential Manager.

```powershell
cmdkey.exe /list
control.exe /name Microsoft.CredentialManager
```

Inspect locally in the **actual test user's** session; do not export listing to public storage because it includes target names and usernames. `cmdkey /list` reports metadata, not passwords. See `cmdkey /?` for options. `/add` or `/generic` creates a credential entry; `/delete:targetname` removes the matching saved entry, which may disrupt app/remote access. Use supported interactive prompt for lab credentials, never put cleartext passwords on command line. Do not enumerate other accounts' stores.

**Optional local-only exercise:** use a unique temporary lab target name with a disposable nonprivileged credential and Credential Manager GUI. Verify exact entry via cmdkey /list, then remove that entry only through GUI or `cmdkey /delete:exact-test-target`. Verify not listed. No connection or password disclosure is needed; storing an entry does not authenticate to target.

When diagnosing repeated account lockout, examine agreed credential dependencies: scheduled task principal, service account, mapped SMB session, app service configuration, and named stored credentials. Do not assume Credential Manager is always the cause. See [05 services](../../services/docs/services-complete.md), [06 Scheduler](../../scheduled-tasks/docs/task-scheduler-reference.md).

## 3. Data Protection API (DPAPI) and key boundaries

DPAPI (Data Protection API) protects bytes using Windows-managed protection associated with a user or machine context. The application gets encrypted data and later asks Windows to recover it under eligible context. The underlying key/master-key management is handled by Windows; do not treat a Base64 string as encryption or assume DPAPI removes every credential risk.

```mermaid
flowchart LR
    A["Application data (synthetic marker)"] --> B["CryptProtectData / ProtectedData"]
    C["User or machine protection context"] --> B
    B --> D["Protected blob"]
    D --> E["CryptUnprotectData in eligible context"]
    C --> E
    E --> F["Recovered application data"]
```

| Scope | What it means |
|---|---|
| CurrentUser | Generally bound to appropriate user logon and machine, subject to supported roaming/recovery |
| LocalMachine | Protection associated with machine; other eligible users of machine can recover with access to blob, so enforce filesystem ACLs |
| Optional entropy | Additional app-supplied data needed by both protection/unprotection; not magic salt for access control |
| DPAPI-NG | Newer protection mechanisms using protection descriptors in supported scenarios |
| Recovery | Account/key recovery and supported backup matter; changing user/profile/device state can affect access |

### 3.1 Lab — protect and recover a marker, not a password

Windows PowerShell 5.1, ordinary test user. This uses a synthetic string and memory only. Do not use it to search for or decrypt existing stored data.

```powershell
Add-Type -AssemblyName System.Security
$marker = [Text.Encoding]::UTF8.GetBytes('Handbook synthetic data only')
$protected = [Security.Cryptography.ProtectedData]::Protect(
    $marker, $null, [Security.Cryptography.DataProtectionScope]::CurrentUser)
$recovered = [Security.Cryptography.ProtectedData]::Unprotect(
    $protected, $null, [Security.Cryptography.DataProtectionScope]::CurrentUser)
[pscustomobject]@{
    InputBytes = $marker.Length
    ProtectedBytes = $protected.Length
    RoundTrip = ([Text.Encoding]::UTF8.GetString($recovered) -eq 'Handbook synthetic data only')
}
Remove-Variable marker,protected,recovered
```

Expected RoundTrip True. This proves the API can protect/recover that lab data in the current context, not that external vaults are secure. A different context may fail depending on scope and supported recovery; do not try to recover another user’s data. No files created. DPAPI Activity auditing has specific master-key related events (4692–4695 as applicable); this round trip is not guaranteed to generate any of them. See [17.02](../../logging/docs/audit-policy-reference.md).

SecureString and DPAPI are not identical. A SecureString avoids casual plaintext display in approved workflows; it does not guarantee protection against all code on the same endpoint. Avoid writing serialized credentials as automation configuration. Prefer managed identity or approved secret vault and least privilege. See [03 PowerShell](../../powershell/docs/powershell-complete.md).

## 4. Smart card sign-in: what PKINIT changes

Password-based Kerberos preauthentication proves access to password-derived key material. PKINIT (Public Key Cryptography for Initial Authentication) allows supported key-based proof. A smart card stores private key material and performs key operations under its access controls; PIN unlocks key use, not a domain password. Certificate conveys public key and trust/name/mapping information. The KDC must validate certificate trust, validity, applicable EKUs, revocation/path, possession and account mapping; client must also trust the KDC.

```mermaid
sequenceDiagram
    participant U as User / smart card
    participant C as Windows credential provider
    participant D as DC KDC
    U->>C: PIN unlocks supported card key use
    C->>D: Kerberos AS-REQ with PKINIT proof
    D->>D: Validate certificate, mapping and proof
    D-->>C: Protected AS-REP and TGT if authorized
    C->>C: LSA creates logon and token
    C->>D: Later TGS requests for services
```

Requirements depend on build and policies. Common domain smart-card design involves trusted enterprise CA and appropriate DC/KDC authentication certificate, approved user authentication certificate/template, strong mapping to intended account and reachable required certificate validation infrastructure. Modern patched AD DS enforces certificate mapping security requirements; audit and fix weak/ambiguous mappings with CA/account owners, do not relax enforcement. Not every certificate with UPN or email is suitable. Private key must remain in intended protected provider; never export real smart-card key.

Read-only certificate information for authorized lab systems:

```powershell
Get-ChildItem Cert:\CurrentUser\My |
    Select Subject,Issuer,Thumbprint,NotBefore,NotAfter,HasPrivateKey,EnhancedKeyUsageList
Get-ChildItem Cert:\LocalMachine\My |
    Select Subject,Issuer,Thumbprint,NotAfter,HasPrivateKey
Get-WinEvent -ListLog '*SmartCard*','*CAPI2*' -ErrorAction SilentlyContinue |
    Select LogName,IsEnabled,RecordCount
```

Run as actual account when inspecting user store. certmgr.msc (current user), certlm.msc (local machine) help inspect public certificates without exporting private keys. `certutil -scinfo` can inspect attached cards but may prompt/require middleware; do not enter PIN into script or share output. [12.01 certificate fields and stores](../../certificates/docs/crypto-trust-stores.md), [12.03 enrollment](../../certificates/docs/templates-enrollment.md) and [12.05 smart card mapping](../../certificates/docs/certificate-service-bindings.md#5-smart-cards-pkinit-and-ad-identity-mapping) explain the PKI stages. For a configured isolated smart card lab only, sign in with authorized test card and verify Kerberos TGT, 4768 certificate/pre-auth fields when present, actual access and sign-out. Avoid enabling "require smart card" on the only admin account.

## 5. Windows Hello for Business (on-premises)

Windows Hello for Business (WHfB) uses a user-associated asymmetric key on the device (prefer hardware backed), unlocked by a PIN or supported biometric gesture. The PIN is local to the device and is not transmitted to domain services. Basic Windows convenience PIN, WHfB policy, smart card and WebAuthn security keys are not interchangeable. Device registration and directory trust matter; only a supported deployment can authenticate to the local AD domain through the intended model.

```mermaid
flowchart TD
    A["Provision user/device key"] --> B["Register approved public identity / certificate"]
    B --> C["PIN or biometric unlocks local key"]
    C --> D["Use key proof in supported domain authentication"]
    D --> E["KDC validates trust / obtains TGT"]
    E --> F["Normal Windows token + service tickets"]
```

| On-premises model | Prerequisite/design |
|---|---|
| Key trust | On-premises AD FS/device and key registration with supported AD/PKI setup; registered public key mapping |
| Certificate trust | Enterprise PKI, supported certificate registration/issuance and AD FS registration/MFA flow |
| Smart card | Separate card/key/certificate and mapping workflow; not automatically WHfB |

Both on-premises Hello models require supported trust, appropriate DC certificates and planned enrollment. Full build depends on [12 AD CS](../../certificates/docs/certificates-complete.md) and [13 AD FS](../../ad-fs/docs/ad-fs-complete.md); don't provision before those chapters. Use Microsoft's on-premises deployment guides and confirm exact server/client compatibility; no cloud deployment is required here.

```powershell
Get-Tpm
gpresult.exe /scope computer /r
dsregcmd.exe /status
Get-WinEvent -ListLog '*Hello*','*User Device Registration*' -ErrorAction SilentlyContinue |
    Select LogName,IsEnabled,RecordCount
```

Get-Tpm depends on available hardware/VM TPM. dsregcmd is broader device registration diagnostic; treat internal identity/device IDs and output as sensitive. In a configured lab verify policy, enrollment/key readiness, PIN sign-in, appropriate ticket and actual resource access. Plan PIN reset/key loss, certificate/key revocation and device deprovisioning separately. A blocked enrollment is not a reason to disable certificate validation or TPM requirement.

## 6. LSA protection, Credential Guard and related controls

LSA protection (protected process light, PPL) restricts untrusted code interacting with LSASS. Credential Guard uses virtualization-based security (VBS) isolation to protect supported domain credential material from ordinary OS access. They are complementary, not identical. Neither guarantees every app-managed secret, local password, ticket or remote service is protected from all misuse. Enable through supported policy after OS/hardware/driver/app compatibility review; default enablement differs by edition/build/prior configuration.

```mermaid
flowchart TB
    A["Ordinary applications / OS"] --> B["LSASS: LSA / authentication packages"]
    B --> C["Supported isolated LSA credential operations"]
    subgraph V["VBS isolated environment"]
        C
    end
    D["LSA PPL restrictions"] -.-> B
    E["TPM / Secure Boot / hardware support"] --> V
```

Inspect effective running state rather than claiming protected from a registry flag:

```powershell
Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction SilentlyContinue |
    Select VirtualizationBasedSecurityStatus,SecurityServicesConfigured,SecurityServicesRunning
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -ErrorAction SilentlyContinue |
    Select RunAsPPL,RunAsPPLBoot,LsaCfgFlags
Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='Microsoft-Windows-Wininit';Id=12,13,14,15,16,17} -MaxEvents 50 -ErrorAction SilentlyContinue |
    Select TimeCreated,Id,RecordId,ProviderName
Get-WinEvent -ListLog 'Microsoft-Windows-CodeIntegrity/Operational' -ErrorAction SilentlyContinue
```

SecurityServicesRunning containing 1 indicates Credential Guard running (list may contain other service codes). WinInit 12 reports protected LSASS startup if applicable; 13 can report Credential Guard startup; 15/16 diagnostic failures. Verify message/provider and current boot rather than relying on old events. CodeIntegrity events can indicate incompatible LSA code in relevant audit/enforcement modes. Do not dump memory to "test" protection. Review security baseline, compatibility and [Chapter 19](../../security/docs/security-complete.md) for implementation projects.

Other protections complement these: managed service accounts and LAPS (unique credentials), Protected Users restrictions for appropriate privileged domain users, deny unnecessary logon rights, tiered administration, MFA/key-based authentication, SMB signing, TLS/LDAP signing/channel binding, and patching. Test impacts before applying restrictions to service accounts. Monitor policy drift with read-only inventory and appropriate logs.

**Check yourself:** why is a WHfB PIN not a network password? Why does DPAPI CurrentUser differ from LocalMachine? Why is Credential Guard running status not equivalent to "all credentials safe"?

**References:** [CryptProtectData](https://learn.microsoft.com/en-us/windows/win32/api/dpapi/nf-dpapi-cryptprotectdata) · [cmdkey](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/cmdkey) · [On-premises WHfB certificate trust](https://learn.microsoft.com/en-us/windows/security/identity-protection/hello-for-business/deploy/on-premises-cert-trust) · [On-premises key trust AD FS](https://learn.microsoft.com/en-us/windows/security/identity-protection/hello-for-business/hello-key-trust-adfs) · [Credential Guard](https://learn.microsoft.com/en-us/windows/security/identity-protection/credential-guard/configure) · [Additional LSA protection](https://learn.microsoft.com/en-us/windows-server/security/credentials-protection-and-management/configuring-additional-lsa-protection)

[← 11.04 Service authentication](service-authentication-delegation.md) · [11.06 Audit and investigation →](authentication-evidence.md)
