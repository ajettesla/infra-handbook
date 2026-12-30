# 12.03 — Certificate templates, permissions, manual enrollment and autoenrollment

[← 12.02 CA deployment](ca-architecture-deployment.md) · [Chapter guide](../../12-certificates/README.md) · [12.04 Publication and revocation →](publication-revocation.md)

**Lab:** one-tier CA01, APP01, CL01, domain lab.example; topology B requires substituting the authorized issuing CA. Configure [publication](publication-revocation.md) and [audit](certificate-audit-security.md) first. Use isolated test objects only. Live validation pending.

## 1. Template, enrollment policy, request and certificate are distinct

An enterprise template is an AD object describing eligibility and certificate configuration. It is not a certificate, nor a GPO. A CA offering the template, a client discovering it, the caller obtaining Read and Enroll rights, the CA accepting the request and the application using the result are separate conditions.

```mermaid
sequenceDiagram
  participant C as APP01 or CL01
  participant D as AD Configuration partition
  participant A as CA01
  participant K as Client key provider
  C->>D: Discover CA and compatible template
  D-->>C: Published template and policy
  C->>K: Create private and public key
  K-->>C: Signed certificate request
  C->>A: Authenticated request
  A->>D: Template and authorization information
  A->>A: Policy: eligibility, subject, EKU, approval
  A-->>C: Issued, pending or denied - request ID
  C->>K: Associate response with existing key
  Note over C,A: Enrollment does not install an app binding
```

The template is replicated forest-wide in the Configuration partition, so directory replication and CA refresh matter. Display name is the GUI label, template name/CN is the internal name used by tools, and template OID identifies the template version family. Template schema versions represent supported features (v1 original built-ins and restricted editing, v2 more configurable/autoenrollment, v3 CNG features, v4 newer compatibility features). Compatibility settings affect available features and supported client/CA versions; no version number is a safety guarantee.

## 2. Understand every major template tab

Open certtmpl.msc, choose an existing template without modifying it. Duplicate only when a documented use case exists.

| Tab | What controls | Design question |
|---|---|---|
| Compatibility | minimum CA and client versions | Which real hosts can enroll? |
| General | display/internal name, validity, renewal period, publication to AD where selected | Who owns renewal and how many days before expiry? |
| Request Handling | intended key purpose, exportability, archival, user interaction, renewal key reuse where applicable | Should a private key ever leave the device? |
| Cryptography | CSP/KSP category, algorithm, minimum size, provider selection, hash options where supported | Does a hardware provider support these requirements? |
| Subject Name | AD-derived subject/SAN versus supplied request | Can a requester legitimately assert another name? |
| Extensions | application policies/EKUs, key usage, issuance policies and constraints | Does it need authentication, encryption, signing or other use? |
| Security | ACEs granting Read, Enroll, Autoenroll and administration | Who can obtain it and who can change those rules? |
| Issuance Requirements | manager approval, authorized signatures and policy | What independent approval is required? |
| Superseded Templates | replacement relationship | Which prior certificates and keys are affected? |
| Server | supported CA-side behavior where available | How is renewal/reissue validated? |
| Attestation / associated provider options | assurance about hardware key generation on eligible versions | Is the relying party expecting device-bound keys? |

Read = see template, Enroll = permitted request, Autoenroll = automatic enrollment in addition to Read/Enroll. WriteDACL, WriteOwner, GenericAll or broad attribute writes can indirectly change who enrolls. CA security (Request Certificates, Manage CA, Issue and Manage Certificates) is separate from template security. Effective access includes groups and inheritance, not just explicit grants. See [04 Windows accounts and access checks](../../accounts/docs/accounts-complete.md).

### 2.1 Inspect template definitions and published list

Run on approved management station with AD module:

```powershell
Import-Module ActiveDirectory
$config = (Get-ADRootDSE).configurationNamingContext
$base = "CN=Certificate Templates,CN=Public Key Services,CN=Services,$config"
Get-ADObject -SearchBase $base -LDAPFilter '(objectClass=pKICertificateTemplate)' -Properties displayName,msPKI-Template-Schema-Version,pKIExtendedKeyUsage |
    Select-Object Name,DisplayName,msPKI-Template-Schema-Version,pKIExtendedKeyUsage
```

For one created template (later in this lesson), inspect flags as **integers**; their bits and applicability are defined by the protocol, and GUI values can correspond to multiple bits.

```powershell
$template = Get-ADObject -SearchBase $base -LDAPFilter '(cn=LabComputer)' -Properties *
if (-not $template) { throw 'LabComputer not found' }
$template | Select-Object Name,displayName,msPKI-Certificate-Name-Flag,msPKI-Enrollment-Flag,msPKI-Private-Key-Flag,msPKI-RA-Signature,pKIExtendedKeyUsage,msPKI-Cert-Template-OID
(Get-Acl -Path ('AD:\' + $template.DistinguishedName)).Access |
    Select-Object IdentityReference,ActiveDirectoryRights,ObjectType,AccessControlType,IsInherited
```

| Directory attribute | Function |
|---|---|
| msPKI-Certificate-Name-Flag | Subject/SAN source and related naming rules |
| msPKI-Enrollment-Flag | Enrollment behavior and policy decisions |
| msPKI-Private-Key-Flag | Key requirements including export/archival options |
| msPKI-RA-Signature | Required registration-authority signature count |
| pKIExtendedKeyUsage, msPKI-Certificate-Application-Policy | Intended application purposes; evaluate both where relevant |
| pKIExpirationPeriod, pKIOverlapPeriod | Encoded validity and renewal overlap intervals, not plain day strings |
| nTSecurityDescriptor | Template security descriptor |
| msPKI-Cert-Template-OID | Template OID |

Compare the directory definition with the CA's actual offered list:

```powershell
certutil.exe -config 'CA01\LAB-Lab-Root-CA' -catemplates
# Run locally on CA, elevated:
Get-CATemplate
```

Get-CATemplate does not return every template in the forest. certutil -v -template on an appropriate domain host shows detailed template metadata. Avoid bulk exports of directory data; inspect the named lab object.

## 3. Build a controlled web server template

The earlier lab uses APP01 at app01.lab.example. Create a narrow TLS-only template, not an authentication template:

1. On CA01/management workstation in certtmpl.msc duplicate Web Server. Display name Lab Web Server, internal name LabWebServer. Set supported compatibility, modern RSA KSP, minimum RSA 3072 for this lab, nonexportable key, limited validity (e.g. 90 days), renewal period planned with the operator.
2. Subject Name: Supply in the request only for this controlled service name exercise. The caller must not be able to assert arbitrary names without an authorization decision. Leave only Server Authentication as application purpose. Enable CA certificate manager approval for the manually requested lab service name.
3. Security: create a dedicated lab enrollment group containing only the approved request administrator account for the CLI exercise (or APP01$ for machine-context MMC). Grant Read and Enroll, preserve CA read and required admin permissions. Remove unnecessary broad enrollment grants; inspect effective permissions and template control rights. Do not add Client Authentication or Smart Card Logon to the web template.
4. On CA01 publish only the new custom template: certsrv.msc → Certificate Templates → New → Certificate Template to Issue. Or after inspection, the corresponding ADCSAdministration command:

```powershell
Get-CATemplate
Add-CATemplate -Name LabWebServer
Get-CATemplate
```

Do not publish a template until its rights and settings have replicated and been reviewed. Remove publication (not the directory object) after the lab only if no dependent requests/renewals exist.

## 4. Manual request with MMC or a repeatable INF

### 4.1 Understand the three identities

The requesting account authenticated to the CA, the machine/user key context, and the requested X.509 subject can be different. The MachineKeySet option creates the key under the computer context; it does not turn the caller's Windows identity into APP01$. For CLI use the specifically authorized lab request operator in elevated PowerShell on APP01; for MMC machine enrollment grant the approved computer group and use machine context. Never grant broad enroll rights to compensate for a mismatch.

On APP01 create C:\PKILab only if not already present, with appropriate ACLs; name a new request file and do not overwrite another pending key request. Save this text as app.inf (ANSI or compatible UTF-16 text, no extra .txt extension):

```ini
[Version]
Signature="$Windows NT$"
[NewRequest]
Subject="CN=app01.lab.example"
MachineKeySet=TRUE
Exportable=FALSE
KeyLength=3072
KeyAlgorithm=RSA
ProviderName="Microsoft Software Key Storage Provider"
HashAlgorithm=sha256
RequestType=PKCS10
[Extensions]
2.5.29.17="{text}"
_continue_="dns=app01.lab.example"
[RequestAttributes]
CertificateTemplate=LabWebServer
```

| INF field | Why |
|---|---|
| Version/Signature | Marks a valid Windows INF file |
| Subject | Proposed identity, not authorization |
| MachineKeySet | Machine key scope |
| Exportable | Key-export policy for the generated software key, still subject to provider/template |
| KeyAlgorithm / KeyLength | Public key construction |
| ProviderName | Key storage implementation |
| HashAlgorithm | Request signature digest |
| RequestType | PKCS#10 request syntax |
| Extensions/SAN OID | DNS name for TLS hostname validation |
| RequestAttributes/CertificateTemplate | Intended published internal template |

The CA can override or reject requested fields under its policy. Do not use generic request tools to test arbitrary names. Inspect the signed issued certificate rather than assuming every requested extension was retained.

```powershell
certreq.exe -new C:\PKILab\app.inf C:\PKILab\app.req
certutil.exe -dump C:\PKILab\app.req
certreq.exe -submit -config 'CA01\LAB-Lab-Root-CA' C:\PKILab\app.req C:\PKILab\app.cer
```

Record issuer and numeric request ID from response. If pending, stop and arrange CA manager review. In CA console Pending Requests verify actual requester, expected APP01 name and TLS-only policy, then issue only approved request. If denied, inspect disposition and fix authorized cause; do not resubmit blindly. Retrieve by ID on APP01 (replace illustrative 42 with the recorded ID):

```powershell
certreq.exe -retrieve -config 'CA01\LAB-Lab-Root-CA' 42 C:\PKILab\app.cer
certutil.exe -dump C:\PKILab\app.cer
certreq.exe -accept -machine C:\PKILab\app.cer
Get-ChildItem Cert:\LocalMachine\My | Select-Object Subject,Thumbprint,HasPrivateKey,NotAfter
```

If the first submit immediately returns the expected issued response, skip retrieve. -accept is the stage relating the existing key to the issued certificate, not generating a new private key. Check exactly the new serial/thumbprint. Do not delete pending request items before receipt. In MMC alternative: certlm.msc → Personal → Certificates → Request New Certificate; select eligible template, supply approved SAN, submit, follow pending enrollment, verify. Use only one method for one lab request.

## 5. Managed computer autoenrollment

A machine certificate for one controlled use is separate from the web certificate. On DC management station create a dedicated global security group in the lab OU, e.g. GG_LabCertComputers, add only CL01$ via ADUC or AD cmdlets following [10.02](../../active-directory/docs/identity-lifecycle.md). Refresh the computer token with a planned reboot, not just user sign-out.

Duplicate the Computer template to LabComputer. Build subject from AD, choose only required purpose (Client Authentication for an approved device-identity exercise if needed), nonexportable key, approved validity and renewal, no interactive approval prompts for the intended automated use, restricted Read/Enroll/Autoenroll for the lab group. Make sure each CA and management identity can read it. Publish LabComputer.

```mermaid
flowchart TD
  G["Computer GPO: autoenrollment enabled"] --> C["CL01 machine policy"]
  T["AD template ACL and subject rules"] --> C
  A["CA publication and availability"] --> C
  C --> Q{"Need new, renewed or updated cert?"}
  Q -->|No| N["Keep existing eligible certificate"]
  Q -->|Yes| R["Generate or reuse permitted key and request"]
  R --> I["CA returns result"]
  I --> P["Machine store and client evidence"]
  P --> S["App may separately select certificate"]
```

In a new GPO linked **only** to the dedicated pilot computer OU:

Computer Configuration → Policies → Windows Settings → Security Settings → Public Key Policies → Certificate Services Client – Auto-Enrollment. Enable configuration model; decide whether to renew expired certificates, update pending certificates and remove revoked certs; decide whether to update certificates that use certificate templates. These affect lifecycle, not automatic app binding. Apply and inspect on CL01:

```powershell
gpupdate.exe /target:computer /force
gpresult.exe /r /scope computer
certutil.exe -pulse
Get-ChildItem Cert:\LocalMachine\My |
    Select-Object Subject,Issuer,SerialNumber,NotAfter,HasPrivateKey
Get-WinEvent -ListLog '*CertificateServicesClient*' |
    Select-Object LogName,IsEnabled,RecordCount
```

User autoenrollment has the parallel User Configuration policy and uses current user's store and autoenrollment evaluation. Do not use machine GPO to claim a new user certificate. User-side trigger can use certutil -user -pulse. An existing usable cert may suppress a new request; an output of zero new events is not automatically failure.

## 6. State, renewal and errors

Request ID is a CA-local row identity, cert serial is issuer-scoped, thumbprint identifies a copy, and client store is a separate local state. A denied request may have no serial. A certificate can be revoked and remain installed. Supersedence, template compatibility changes and renewal periods are independent of app binding.

For each pilot record requester, template name/OID, CA, request ID, decision, serial, key context, thumbprint and actual app proof. Renewal is new issuance; determine if new key or reuse is allowed, check validity overlap, verify application picks it up, retain old binding during approved rollback window if valid, then retire it according to policy. Never run automatic delete-all expired certs without dependencies.

| Failure | First check |
|---|---|
| Template not listed | published CA, Read/Enroll, replication, compatibility, identity context |
| 0x80094800 | unsupported certificate template; confirm publication/internal name |
| 0x80094012 | template permission denial; review actual caller and ACL, not broad grants |
| 0x800706BA | RPC server unavailable; verify network/service, not EKU |
| Pending | manager approval or policy; locate precise request ID |
| New certificate but missing private key | correct machine/user store and originating key context |
| No autoenrollment | effective GPO, token membership, existing cert and client logs |

Use certutil -error on the exact HRESULT from the actual command and [12.06](certificate-command-reference.md). Roll back: unlink only the pilot GPO, remove test group membership and publication after checking dependencies, remove only test certificates when no longer needed. A request or issuance record is evidence; do not clear logs/database rows.

## References

- [Template concepts](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/certificate-template-concepts)
- [Manage certificate templates](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/manage-certificate-templates)
- [certreq](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/certreq_1)
- [Certificate template protocol MS-CRTD](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-crtd/)
- [Configure server autoenrollment](https://learn.microsoft.com/en-us/windows-server/networking/core-network-guide/cncg/server-certs/configure-server-certificate-auto-enrollment)

[12.04 — Publication and revocation →](publication-revocation.md)
