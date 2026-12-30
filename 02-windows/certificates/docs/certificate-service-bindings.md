# 12.05 — Apply certificates to IIS, LDAPS, RDP, WinRM, smart cards, NPS and enrollment services

[← 12.04 Publication and revocation](publication-revocation.md) · [Chapter guide](../../12-certificates/README.md) · [12.06 Terminal command reference →](certificate-command-reference.md)

**Lab:** use APP01, CL01, CA01 and domain controllers from earlier chapters. A certificate only becomes useful after the actual service selects a key and a relying party accepts it. Do not replace a management listener on a remote-only host without console access. Live Windows validation pending.

## 1. Five checks before a binding

Compare identity represented in SAN, appropriate Key Usage/EKU, validity and trust/status, private-key presence and service account's permitted cryptographic operation. The binding is a sixth decision: which certificate does the application actually select?

```mermaid
flowchart TD
  A["Issued certificate in correct store"] --> B{"Private key accessible to service?"}
  B -->|Yes| C["Service selects cert by binding or rules"]
  B -->|No| X["Key association or ACL fault"]
  C --> D["TLS or certificate-authentication protocol"]
  D --> E{"Relying party accepts chain, name, usage, status?"}
  E -->|Yes| F["Application authentication / authorization"]
  E -->|No| Y["Validation fault"]
```

| Service | Certificate purpose | Selection / verifier |
|---|---|---|
| HTTPS IIS | Server Authentication, DNS SAN | HTTP.sys binding or configured IIS SSL store, TLS client |
| LDAPS | Server Authentication with DC FQDN | NTDS service store preferred, otherwise machine store |
| RDP | Server Authentication or supported Remote Desktop Authentication purpose, matching DNS | RDP listener and client |
| WinRM HTTPS | Server Authentication, matching host | WSMan HTTPS listener; auth separately configured |
| EAP-TLS | Server and client auth certificates | NPS/RADIUS policy and client trust/name checks |
| Smart card Windows logon | Appropriate smart card/client auth and mapping | KDC validates PKINIT certificate and account |
| AD FS | Service communications TLS, token signing, token decrypting | AD FS farm and relying parties; different purposes |
| Code signing | Code Signing | Authenticode verifier and publisher policy |

Never use a CA's signing certificate as a service leaf certificate. Never repurpose a broad client-authentication certificate as a TLS workaround. For services using user accounts, service-specific certificate stores and private key ACLs may be required.

## 2. IIS HTTPS and HTTP.sys

Issue the approved APP01 TLS certificate using [12.03](templates-enrollment.md). In an isolated test site create the binding intentionally and retain existing HTTPS configuration for rollback. IIS bindings identify protocol, IP, port and optionally host; HTTP.sys handles Windows HTTP TLS binding for applicable IIS configurations. SNI (Server Name Indication) can select certs for multiple names on one address/port. A central certificate store is another selection mechanism and is outside this single-binding exercise.

```powershell
Import-Module WebAdministration
Get-Website
Get-WebBinding -Protocol https | Select-Object protocol,bindingInformation,sslFlags
netsh.exe http show sslcert
Get-ChildItem Cert:\LocalMachine\My |
    Select-Object Subject,Thumbprint,NotAfter,HasPrivateKey
```

In IIS Manager choose dedicated lab website → Bindings → Add HTTPS, select IP or All Unassigned, port 443, hostname app01.lab.example, Require Server Name Indication for host-based sharing when appropriate, select exact new TLS cert. Verify no conflict and that the site content is expected. In PowerShell the equivalent on a dedicated pre-created site named PKILabSite, **only if** target binding is unoccupied:

```powershell
Import-Module WebAdministration
$site = 'PKILabSite'
$hostName = 'app01.lab.example'
# Replace with the thumbprint recorded from your issued public certificate.
$thumb = Read-Host 'Exact approved APP01 certificate thumbprint'
$thumb = $thumb -replace '\s',''
$cert = Get-Item -LiteralPath ('Cert:\LocalMachine\My\' + $thumb) -ErrorAction Stop
if (-not $cert.HasPrivateKey -or $cert.NotAfter -le (Get-Date)) { throw 'Certificate unusable' }
$existing = Get-WebBinding -Protocol https | Where-Object bindingInformation -eq "*:443:$hostName"
if ($existing) { throw 'Binding already exists; use reviewed change process' }
# Confirm name, EKU and chain beforehand; use no other conflicting binding on this VM.
New-WebBinding -Name $site -Protocol https -Port 443 -IPAddress '*' -HostHeader $hostName -SslFlags 1
$binding = Get-WebBinding -Name $site -Protocol https -Port 443 -HostHeader $hostName
$binding.AddSslCertificate($cert.Thumbprint,'My')
Get-WebBinding -Name $site -Protocol https
netsh.exe http show sslcert
```

Select exact cert by thumbprint never by first subject match. On CL01:

```powershell
Resolve-DnsName app01.lab.example
Test-NetConnection app01.lab.example -Port 443
Invoke-WebRequest -Uri 'https://app01.lab.example/' -UseBasicParsing
```

Inspect actual peer certificate via browser or approved TLS diagnostic utility (subject/SAN, serial, issuer, validity, chain). HTTP 401/403 after successful TLS is an app-layer issue. An HTTP redirect can change the endpoint; verify the intended site, not just returned status. Remove only the newly created binding after recording its unique identity if retiring the exercise. Do not delete cert until dependencies are confirmed. Continue with [15 IIS application pools](../../server-roles/docs/iis-implementation.md).

## 3. LDAPS: secure directory access is not just port 636

LDAP binds authenticate the client; TLS protects the communication and authenticates the DC's service identity. LDAPS negotiates TLS before LDAP on 636 (GC 3269); StartTLS upgrades 389 using LDAP extended operation. The CA certificate is not the DC leaf.

Use approved Domain Controller/Kerberos Authentication or purpose-built appropriate certificate template through the AD CS process. DC requires DC FQDN in suitable certificate, Server Authentication EKU, chain trusted by the client and usable private key. Consider PKINIT KDC requirements separately. In certlm.msc inspect Personal; for AD DS-specific selection use MMC Certificates snap-in → Service account → NTDS. Windows AD DS prefers suitable NTDS store certs, otherwise computer store; multiple qualifying certs can cause selection surprises.

```powershell
# On DC01 inspect local certificates and listener
Get-ChildItem Cert:\LocalMachine\My |
    Select-Object Subject,DnsNameList,EnhancedKeyUsageList,HasPrivateKey,NotAfter,Thumbprint
Get-NetTCPConnection -LocalPort 636 -State Listen -ErrorAction SilentlyContinue
# On CL01
Test-NetConnection dc01.lab.example -Port 636
```

Open ldp.exe on CL01 → Connection → Connect → dc01.lab.example / 636 / SSL; successful TLS may return RootDSE. Then Connection → Bind → integrated authorized user; perform a scoped directory search in the lab OU. See [10.01 directory engine](../../active-directory/docs/directory-engine-ldap.md) and [11.04](../../authentication/docs/service-authentication-delegation.md). Do not use plain simple bind as the comparison.

For renewal, inspect service store choice and actual negotiated peer certificate. AD DS detects new certs in NTDS service store; documented renewServerCertificate RootDSE operation can trigger refresh in planned conditions. Do not restart an entire domain controller merely to test logs; arrange service owner approval and recovery access if required. Do not remove a qualifying old DC cert before verifying all DC functions including Kerberos.

## 4. RDP and WinRM management listeners

RDP uses TLS and (when configured) Network Level Authentication, with other authorization checks such as Remote Desktop Users rights. Inspect the RDP listener before planning change:

```powershell
Get-CimInstance -Namespace root\cimv2\TerminalServices -ClassName Win32_TSGeneralSetting -Filter "TerminalName='RDP-tcp'" |
    Select-Object TerminalName,SSLCertificateSHA1Hash,SecurityLayer,UserAuthenticationRequired
Get-ChildItem Cert:\LocalMachine\My |
    Select-Object Subject,Thumbprint,HasPrivateKey,NotAfter
```

For an isolated RDP lab with console access and dedicated authorized RDP cert, use supported listener certificate configuration (WMI Win32_TSGeneralSetting SSLCertificateSHA1Hash or approved RDS/GPO certificate mechanism appropriate to deployment). Record old thumbprint and policy source, make sure the appropriate RDP service identity can use the private key, test a second connection by exact FQDN and retain rollback. A domain policy can overwrite a local listener change. Do not turn off NLA or accept untrusted certificates to continue.

WinRM HTTPS listener is a separate WSMan configuration, not an IIS site. On authorized member server:

```powershell
winrm.exe enumerate winrm/config/listener
Get-ChildItem WSMan:\localhost\Listener
Get-Service WinRM
Get-NetTCPConnection -LocalPort 5986 -State Listen -ErrorAction SilentlyContinue
```

For fresh APP01 lab, use cert with APP01 DNS name and Server Authentication, exact trusted thumbprint. After checking existing listener and approved remote-management firewall rules, create **only** the separate HTTPS listener (do not delete existing HTTP/management listener):

```powershell
$thumb = (Read-Host 'Thumbprint of approved WinRM certificate') -replace '\s',''
$cert = Get-Item -LiteralPath ('Cert:\LocalMachine\My\' + $thumb) -ErrorAction Stop
if (-not $cert.HasPrivateKey -or $cert.NotAfter -le (Get-Date)) { throw 'Unusable certificate' }
$https = Get-ChildItem WSMan:\localhost\Listener | Where-Object { $_.Keys -contains 'Transport=HTTPS' }
if ($https) { throw 'Existing HTTPS listener; use a reviewed change' }
New-Item -Path WSMan:\localhost\Listener -Address '*' -Transport HTTPS -HostName 'app01.lab.example' -CertificateThumbPrint $cert.Thumbprint
winrm.exe enumerate winrm/config/listener
```

Confirm provider syntax and service state on the installed OS before running. Scope inbound TCP 5986 to intended management hosts via existing approved firewall policy. From CL01, use Test-WSMan -ComputerName app01.lab.example -UseSSL; then an authorized Invoke-Command -ComputerName app01.lab.example -UseSSL -ScriptBlock { hostname.exe }. Do not use SkipCACheck/SkipCNCheck or wildcard TrustedHosts as fixes. Restore/remove only the new test listener after verifying another management path. See [14 remote management](../../remote-management/docs/remote-management.md).

## 5. Smart cards, PKINIT and AD identity mapping

During certificate-based Kerberos, the KDC checks the client's certificate policy and public-key proof and maps the certificate to an AD principal. The client also needs to trust/validate the KDC's suitable certificate. The card PIN authorizes a key operation locally; it is not a domain password sent to the KDC.

```mermaid
sequenceDiagram
  participant U as User and smart card
  participant C as Windows client
  participant K as DC KDC
  participant D as AD identity and issuer policy
  U->>C: Select certificate, unlock key
  C->>K: PKINIT authentication request and proof
  K->>D: Trust and strong account mapping
  D-->>K: Authorized mapped account or failure
  K-->>C: TGT if checks succeed
  C->>C: Continue logon and token creation
```

An enterprise certificate may contain an AD SID extension, or an explicitly administered strong mapping may be required. Subject or UPN alone does not meet current strong mapping requirements. On DCs with applicable September 2025 or later enforcement updates the old compatibility setting is no longer supported. Do not weaken mapping. Verify KB5014754 for installed patch level; inspect KDC System events 39/40/41 where applicable, and 4768 certificate-related fields where populated. An approved explicit strong mapping can use issuer+serial, subject key identifier or SHA1 public key mapping according to Microsoft guidance; mapping is an authorization-sensitive operation, not merely a text field.

Read only using authorized AD management context:

```powershell
Get-ADUser -Identity priya -Properties altSecurityIdentities,userCertificate |
    Select-Object SamAccountName,SID,altSecurityIdentities,@{n='PublishedCertificates';e={@($_.userCertificate).Count}}
certutil.exe -enterprise -viewstore NTAuth
```

A userCertificate attribute does not prove possession or successful logon. Actual smart card issuance, reader and PIN management depend on hardware/middleware; use supported device and template per organization. Study [11.05 credential protection](../../authentication/docs/credential-protection.md).

## 6. EAP-TLS, NPS and VPN

EAP-TLS is mutual TLS within an EAP exchange. Client supplicant connects via switch/access point or VPN gateway, which uses RADIUS to talk to NPS. NPS evaluates policy, validates client cert and relevant mapping; client verifies NPS certificate/server names and issuer. RADIUS requests/responses are separate from CA enrollment.

```mermaid
flowchart LR
  C["CL01 supplicant with client cert"] --> A["802.1X switch/AP or VPN gateway"]
  A -->|RADIUS| N["NPS: EAP-TLS and network policy"]
  N --> D["AD account/group decision"]
  N --> P["Chain and revocation sources"]
  N -->|Access accept or reject| A
```

In a dedicated physical/virtual lab with suitable authenticator, install NPS role on authorized member using Get-WindowsFeature NPAS and Install-WindowsFeature NPAS -IncludeManagementTools if appropriate. Use nps.msc to register NPS in AD via approved action, configure RADIUS client by specific IP/shared secret (enter securely), connection request policy, scoped network policy with Windows groups and EAP-TLS certificate method. Install NPS service certificate via approved template. Configure client trusted CA and expected NPS name, provision correct client cert via template/autoenrollment, test from agreed network. Preserve fallback console or approved recovery; do not apply port security to a live remote-only link. Inspect Security 6272 granted / 6273 denied when NPS auditing enabled and corresponding reason/network policy. [17 Audit policy](../../logging/docs/audit-policy-reference.md) and [15 roles](../../server-roles/docs/roles-operations.md) cover NPS further.

## 7. Additional AD CS role services and their enrollment boundaries

| Service | Windows feature (check installed version) | Protocol and responsibility |
|---|---|---|
| CA Web Enrollment | ADCS-Web-Enrollment | IIS browser request/retrieval workflow, not autoenrollment |
| Enrollment Policy Web Service (CEP) | ADCS-Enroll-Web-Pol | HTTPS enrollment policy |
| Enrollment Web Service (CES) | ADCS-Enroll-Web-Svc | HTTPS request/renewal service to enterprise CA |
| NDES | ADCS-Device-Enrollment | Registration authority for SCEP device enrollment |
| Online Responder | ADCS-Online-Cert | Signed OCSP status, not issuance |

```powershell
Get-WindowsFeature ADCS-* | Select-Object Name,DisplayName,InstallState
Get-Command -Module ADCSDeployment
```

Web enrollment consumes authorized CA policy but adds IIS and authentication exposure. If required in a dedicated design, configure secure HTTPS, supported Extended Protection for Authentication (EPA), correct client authentication and service account, restricted network, supported patches and removal of unnecessary HTTP endpoints according to KB5005413. Validate with a legitimate approved request and IIS + CA evidence. A simple TLS URL by itself does not establish EPA or prevent authentication relay.

CEP tells supported clients what to enroll, CES processes enrollment/renewal and calls the CA. Configure roles on appropriate dedicated server, valid TLS service identity, approved CA configuration, service identities/SPNs/delegation only as supported and necessary, client enrollment policy HTTPS URI and authentication type. Renewal-only mode may reduce delegation requirements for particular designs. Run one authorized supported enrollment from a pilot computer, track web service event and CA ID. Do not expose enterprise CA RPC publicly.

NDES uses a registration authority service and enrollment policy to authenticate eligible device submissions. Requires appropriate RA certificates and templates, restricted operator/admin access, supported protected device bootstrap/enrollment, TLS configuration and independent issuance review. Confirm endpoint role health, challenge handling via approved device workflow, request template and resulting subject/EKU. Do not publish enrollment secrets in scripts or inventory. The exact configuration depends on network device platform and RA policy; do not install extra roles simply to list them.

## 8. AD FS, Authenticode and other uses

AD FS service TLS certificate authenticates HTTPS; token signing cert verifies issued tokens; token decrypting cert is used for protected received token material where applicable. They have separate rollover paths. Continue to [13 AD FS](../../ad-fs/docs/ad-fs-complete.md) and [13.08 certificate rollover](../../ad-fs/docs/federation-operations-recovery.md). Authenticode: use Get-AuthenticodeSignature on an approved file to inspect signer and status; a valid signature does not establish that a program is safe. Code-signing keys require separate tightly controlled policies. IPsec, VPN, S/MIME, RDS and WSUS may have specialized certificate rules; use their product-specific supported workflow.

**Checkpoint:** for every service show which machine stores the private key, how it selects the cert, what peer validates and how the later application log proves use. None of the checks alone demonstrates all four.

For complete listener configuration and authorization after issuing certificates, see [14.03 WinRM HTTPS](../../remote-management/docs/winrm-wsman.md) and [14.05 RDP TLS](../../remote-management/docs/rdp-rds.md).

## References

- [IIS SSL setup](https://learn.microsoft.com/en-us/iis/manage/configuring-security/how-to-set-up-ssl-on-iis)
- [LDAPS certificate requirements and selection](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/enable-ldap-over-ssl-3rd-certification-authority)
- [WinRM HTTPS configuration](https://learn.microsoft.com/en-us/troubleshoot/windows-client/system-management-components/configure-winrm-for-https)
- [KB5014754 strong identity mapping](https://support.microsoft.com/en-us/topic/kb5014754-certificate-based-authentication-changes-on-windows-domain-controllers-ad2c23b0-15d8-4340-a468-4d4f3b188f16)
- [NPS certificate requirements](https://learn.microsoft.com/en-us/windows-server/networking/technologies/nps/nps-manage-cert-requirements)
- [Configure CES](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/configure-certificate-enrollment-web-service)
- [NDES overview](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/network-device-enrollment-service-overview)
- [KB5005413 AD CS NTLM relay mitigations](https://support.microsoft.com/en-us/topic/kb5005413-mitigating-ntlm-relay-attacks-on-active-directory-certificate-services-ad-cs-3612b773-4044-4aa9-b23d-b87910cd3429)

[12.06 Terminal command reference →](certificate-command-reference.md)
