# 12.04 — AIA, CDP, CRLs, OCSP, trust distribution and revocation

[← 12.03 Templates and enrollment](templates-enrollment.md) · [Chapter guide](../../12-certificates/README.md) · [12.05 Certificate-consuming services →](certificate-service-bindings.md)

**Lab:** CA01 or parent/issuer of topology B, PKIWEB01, APP01 and CL01. Configure before new issuance. Never revoke a production certificate to test logs. Live Windows validation pending.

## 1. Three locations, three different duties

The CA may keep running even if clients cannot retrieve CRLs. A working CRL web server does not mean a CA will issue anything. The signed certificate contains discovery information. The CA writes signed public bytes to a staging path; an authorized publisher copies them to a retrieval endpoint; the relying client downloads and validates them.

```mermaid
flowchart LR
  A["CertSvc signs CA certificate or CRL"] --> P["Local publication/staging"]
  P --> U["Controlled public-only copy"]
  U --> W["PKIWEB01 HTTP, or AD LDAP"]
  C["New leaf with CDP and AIA URLs"] --> R["Relying client"]
  W --> R
  T["Configured trust anchor"] --> R
  R --> V["Chain and status decision"]
```

| Term | Data/system |
|---|---|
| AIA caIssuers | Where relying parties can obtain issuer certificate(s) |
| AIA OCSP | URL of status responder, not a CA certificate file |
| CDP | Where a valid CRL for the certificate can be retrieved |
| Freshest CRL | Location of delta CRL, when configured |
| CRL | Issuer-signed list of revoked serials and metadata |
| Base CRL | Full list for its defined scope and validity interval |
| Delta CRL | Changes since a compatible referenced base |
| Root trust | Trust anchor installation via approved process; AIA is not trust distribution |
| NTAuth | Additional enterprise authorized CA list for relevant authentication flows |

A CRL has issuer, ThisUpdate, NextUpdate, CRLNumber, revoked serials, revocation dates and optional reason/extension data. If using deltas, verify compatible base number/scope. The CA certificate generally has a different lifetime from its CRL. A newly revoked certificate can remain accepted until a client refreshes status according to its policy; some apps soft-fail on retrieval failures, other apps fail closed. Test behavior instead of asserting all clients reject immediately.

## 2. Design stable names and a public-only HTTP distribution site

Use topology's PKIWEB01 at 10.10.10.52; create DNS pki.lab.example pointing to it in the lab. The CA does not need to be a web server. Reserve C:\PKIPublic on PKIWEB01 for **public CA certificates and CRLs only**. In an isolated fresh server, install minimal static IIS features:

```powershell
Install-WindowsFeature Web-Server,Web-Static-Content,Web-Mgmt-Console
New-Item -Path C:\PKIPublic -ItemType Directory -ErrorAction Stop
Import-Module WebAdministration
Get-Website
New-WebVirtualDirectory -Site 'Default Web Site' -Name pki -PhysicalPath 'C:\PKIPublic'
```

Only do this if Default Web Site belongs to the isolated exercise and no pki virtual directory exists. Alternative: equivalent new dedicated site. Set NTFS read for the configured IIS identity, write only for the designated publication operator, no script execution or directory browsing. Under MIME Types check .crl → application/pkix-crl and .crt/.cer appropriate certificate MIME mapping; add missing mappings, not duplicates. Confirm static handler, authentication and access match public retrieval needs. Avoid enabling double escaping just to fix delta CRL filenames; design and validate the name/encoding with IIS request filtering and current documentation if using deltas. Use only authorized HTTP clients within intended network; cryptographic signature verification protects public signed artifacts, not availability or arbitrary unsigned files.

From the client check DNS and the endpoint once files are published:

```powershell
Resolve-DnsName pki.lab.example
Test-NetConnection pki.lab.example -Port 80
```

An HTTP 200 with HTML or wrong bytes is not a valid CRL. Verify correct object and issuer signature.

## 3. Inspect CA settings; add rather than overwrite

Run locally on the correct CA. Record the original registry values and cmdlet flags with the approved change. If using the offline root, perform this under its maintenance procedure, verify output locally then move **public files** through controlled media.

```powershell
Import-Module ADCSAdministration
Get-CACrlDistributionPoint | Format-List *
Get-CAAuthorityInformationAccess | Format-List *
certutil.exe -getreg CA\CRLPublicationURLs
certutil.exe -getreg CA\CACertPublicationURLs
certutil.exe -getreg CA\CRLPeriod
certutil.exe -getreg CA\CRLPeriodUnits
certutil.exe -getreg CA\CRLDeltaPeriod
certutil.exe -getreg CA\CRLDeltaPeriodUnits
certutil.exe -getreg CA\CRLOverlapPeriod
certutil.exe -getreg CA\CRLOverlapUnits
```

certsrv.msc → CA Properties → Extensions. For every location the check boxes determine whether it writes a file or only includes a URL in a newly signed object. Do not delete default entries before understanding their consumers.

| CDP cmdlet flag | Effect |
|---|---|
| PublishToServer | Publish base CRL at a local/UNC/LDAP location |
| PublishDeltaToServer | Publish delta at supported write location |
| AddToCertificateCdp | Embed URL into new certs |
| AddToFreshestCrl | Advertise delta CRL location in CRLs |
| AddToCrlCdp / AddToCrlIdp | Specialized directory/distribution point scope; preserve approved defaults |
| AddToCertificateAia | Include issuer-certificate retrieval URI |
| AddToCertificateOcsp | Include OCSP responder URI; not an issuer-file URI |

For **new lab CA with base CRLs**, after comparing each existing entry and confirming local staging works, add only missing approved HTTP URLs:

```powershell
Add-CACrlDistributionPoint -Uri 'http://pki.lab.example/pki/<CAName><CRLNameSuffix><DeltaCRLAllowed>.crl' -AddToCertificateCdp
Add-CAAuthorityInformationAccess -Uri 'http://pki.lab.example/pki/<ServerDNSName>_<CAName><CertificateName>.crt' -AddToCertificateAia
```

AD CS substitution tokens in angle brackets expand to filenames (including renewal suffixes); they are not PowerShell variables. Verify local publication filenames match the retrieval URI expansion exactly. If existing default local paths are absent, add the intended local path separately, e.g.:

```powershell
Add-CACrlDistributionPoint -Uri "$env:windir\System32\CertSrv\CertEnroll\<CAName><CRLNameSuffix><DeltaCRLAllowed>.crl" -PublishToServer
```

AIA publication to a local path can be configured using the Extensions tab; verify the actual CA certificate is in staging. Do not select an HTTP URI for direct file publication. For topology B repeat on parent and child separately, verifying each CA's own suffix and names. Where delta CRLs are actually required, coordinate base/delta schedules and use PublishDeltaToServer and AddToFreshestCrl in the matching approved entries. Check exact cmdlet output for Restart; in the planned lab window restart CertSvc after making changes.

### 3.1 Set a base-only publication schedule in the new lab

Example issuing CA (not offline root): weekly base, 1-day overlap, delta disabled. Record baseline first, verify installed server syntax and align schedule with availability monitoring. The root schedule is a separate decision with offline renewal intervals.

```powershell
certutil.exe -setreg CA\CRLPeriod Weeks
certutil.exe -setreg CA\CRLPeriodUnits 1
certutil.exe -setreg CA\CRLOverlapPeriod Days
certutil.exe -setreg CA\CRLOverlapUnits 1
certutil.exe -setreg CA\CRLDeltaPeriodUnits 0
Restart-Service CertSvc
certutil.exe -crl
Get-ChildItem "$env:windir\System32\CertSrv\CertEnroll" |
    Select-Object Name,Length,LastWriteTime
```

Do not disable deltas on an operating CA whose consumers rely on them. Exact publication and overlap behavior should be verified in actual signed CRLs. Set offline root schedule separately per approved policy and confirm currently published NextUpdate; a registry value is not the signed CRL.

## 4. Publish and test returned bytes

From the CA staging directory identify **only** its public CA certificate and current CRL(s), record SHA-256 hashes, transfer the listed files through the approved constrained publishing path into C:\PKIPublic on PKIWEB01. Never copy private key, backup, request or database directory recursively. If filename collision or stale copy is possible, stop. Confirm web server bytes and hash. Do not change existing root URLs while valid old certs depend on them.

```powershell
# Inspect exactly public files on CA or approved analysis workstation
Get-ChildItem "$env:windir\System32\CertSrv\CertEnroll" -File |
    Where-Object Extension -in '.crt','.cer','.crl' |
    Select-Object Name,Length,LastWriteTime
```

On CL01, fill exact URL from the new test certificate (not a guessed filename). Verify using certutil, with authorized network retrieval:

```powershell
certutil.exe -dump C:\PKILab\app01.cer
certutil.exe -verify -urlfetch C:\PKILab\app01.cer
certutil.exe -URL C:\PKILab\app01.cer
```

The URL tool displays retrieval options. Choose approved URLs and compare issuer, signature status, time and expected filenames. On CA administration station open pkiview.msc to see the enterprise hierarchy and publication status. Check from CL01 and other relevant client networks; cached issuer/CRL entries can conceal inaccessible endpoints. certutil -urlcache CRL is an inspection command; do not routinely delete the machine's entire URL cache. Use a fresh disposable client to observe first retrieval.

## 5. Controlled revocation experiment

Issue a dedicated unused certificate during [12.03](templates-enrollment.md); it must not be APP01's active bound certificate or a real user credential. Verify issuer, request ID, serial, expiry, and no dependent service. Keep public certificate copy. Before revoking, test chain.

```mermaid
sequenceDiagram
  participant M as Certificate manager
  participant A as CA01
  participant P as PKIWEB01
  participant C as CL01
  M->>A: Revoke specifically approved unused serial
  A->>A: Record revocation and sign CRL
  A->>P: Publish approved public CRL via controlled path
  C->>P: Retrieve updated status when required
  C->>C: Validate signature, freshness and serial
  Note over C,A: Existing cached CRL can delay a visible result
```

Use certsrv.msc → Issued Certificates → select correct request → All Tasks → Revoke Certificate. Choose accurate reason. Reasons include key compromise, CA compromise, affiliation changed, superseded, cessation of operation, certificate hold and unspecified (where applicable). Certificate hold is a special reversible state under policy; other revocation is normally permanent. Do not use hold as a routine workaround. Verify Revoked Certificates view, publish a new CRL with certutil -crl, transfer it and inspect updated CRL number/ThisUpdate/NextUpdate/serial.

```powershell
# On CA01 after the authorized GUI action
certutil.exe -crl
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4870,4871,4872;StartTime=(Get-Date).AddMinutes(-30)} -MaxEvents 30
# On CL01 after verified publication (save unused cert as revoked-lab.cer)
certutil.exe -verify -urlfetch C:\PKILab\revoked-lab.cer
```

Test on a fresh disposable relying client if caching obscures effect. 4870 records revocation; 4872 records CRL publication; neither proves that HTTP clients have retrieved it. Revocation does not erase the key, remove it from the store or immediately invalidate application sessions.

## 6. OCSP and Online Responder

OCSP sends a status request for a particular certificate identifier (issuer key/name hashes and serial). A responder returns a signed status response such as good, revoked or unknown together with freshness evidence. Good is status for that serial according to response scope; it is not proof of TLS hostname, intended use or all enrollment history. Responder signing certificate and response validation are essential. The Online Responder consumes authoritative status data (typically configured CRLs), not simply the CA's private database over the public endpoint.

```mermaid
flowchart LR
  A["CA signs CRLs"] --> R["Online Responder revocation configuration"]
  K["Authorized OCSP signing certificate/key"] --> R
  C["Client with OCSP URI"] -->|Certificate identifier| R
  R -->|Signed status and freshness| C
  C --> V["Validate response and other certificate checks"]
```

For a **separate** approved role lab on dedicated responder host: install ADCS-Online-Cert (check Get-WindowsFeature), configure role service in Server Manager, publish tightly scoped OCSP Response Signing template for responder computer only, enroll signing cert with proper OCSP signing purpose and key controls; in ocsp.msc add a revocation configuration for the specific issuing CA, select signing certificate/automatic assignment and compatible CRL revocation provider. Ensure current CRL data, test responder health before adding AIA entry. Add the intended OCSP URL in CA properties (AIA → OCSP only) or Add-CAAuthorityInformationAccess -AddToCertificateOcsp with approved URI. Restart during planned change if needed, issue a new test cert and verify from a relying client with certutil -URL/actual application. Troubleshoot responder signer, reachable CRLs, permissions and IIS role health. This is a configuration sequence rather than universal turnkey code; responder template and signing settings vary by topology.

## 7. Safely move a distribution URL

1. Inventory original URLs from still-valid issued certs, not only current CA registry.
2. Add new stable path, publish public files to **both** old and new endpoints.
3. Issue a test cert, confirm the new URL is present and validates from representative networks.
4. Migrate/renew existing consumers according to owner plan; continue old URL until no remaining certificate relies on it.
5. Remove obsolete configuration only after dependency proof. Do not remove root trust to solve a CRL error.

Point-in-time validation should report time, issuer, serial, retrieved URL, CRL/OCSP freshness, application policy and observed outcome. See [12.08 operations](pki-operations-recovery.md).

## References

- [Operate certificate revocation and CDP changes](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/operate-certificate-revocation-crl-cdp)
- [Configure AIA and revocation policy](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/configure-certificate-path-validation-revocation-policy)
- [Add-CACrlDistributionPoint](https://learn.microsoft.com/en-us/powershell/module/adcsadministration/add-cacrldistributionpoint)
- [OCSP, RFC 6960](https://www.rfc-editor.org/rfc/rfc6960)

[12.05 Certificate-consuming services →](certificate-service-bindings.md)
