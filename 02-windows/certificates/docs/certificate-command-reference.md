# 12.06 — certutil, certreq, PKI cmdlets, stores and CA database queries

[← 12.05 Certificate-consuming services](certificate-service-bindings.md) · [Chapter guide](../../12-certificates/README.md) · [12.07 CA auditing and security →](certificate-audit-security.md)

**Scope:** Windows PowerShell 5.1, Windows 11 / Server 2022/2025. Features and verbs vary with installed role and OS build. Lab examples use approved public certificates and lab CA. Live Windows validation pending.

## 1. Think in command families

```mermaid
flowchart TD
  A["PKI operator"] --> B["certutil: inspect and CA admin"]
  A --> C["certreq: enrollment transaction"]
  A --> D["PKI PowerShell: local certificate object/store"]
  A --> E["ADCSAdministration: issuing CA configuration"]
  A --> F["AD + ADCSDeployment: directory and role setup"]
  B --> G["Registry, public files, stores, database, CA RPC"]
  C --> H["Request, issuance response, key association"]
  D --> I["Cert provider and crypto APIs"]
  E --> G
  F --> J["Forest policy / role installation"]
```

certutil.exe and certreq.exe are shipped Windows executables. Run native programs from PowerShell like any executable; PowerShell's error handling differs from cmdlet ErrorAction. Validate exit code immediately after native command and record diagnostic output. A zero exit code alone may not establish application success. In Windows PowerShell 5.1 native command failure does not automatically throw even when ErrorActionPreference is Stop.

```powershell
Get-Command certutil.exe,certreq.exe
certutil.exe -?
certutil.exe -v -?
certutil.exe -store -?
certreq.exe -v -?
certreq.exe -new -?
Get-Module -ListAvailable PKI,ADCSAdministration,ADCSDeployment
Get-Command -Module PKI
Get-Help Get-Certificate -Full
```

Use local help for exact options. This is the major operational syntax map, not a promise to reproduce all unsupported or historical switches. Tools with the same argument name can have different semantics.

## 2. certutil command grammar and options

Typical grammar: certutil [options] -verb [verb arguments]. Some verbs default to local CA; local CA vs selected CA and user vs machine context are separate selectors.

| Option | Use | Important consequence |
|---|---|---|
| -? / verb -? | help | inspect before unfamiliar verb |
| -v | more detail | may expose identity/config metadata |
| -user | user certificate store or context for applicable verbs | not equivalent to selecting CA identity |
| -enterprise | enterprise store for supported commands | directory-backed scope; not all stores/verbs |
| -config Machine\CAName | target CA by actual configured name | machine name alone may not select intended CA |
| -silent | suppress interaction where supported | can turn prompting into failure; not security bypass |
| -urlfetch | retrieve applicable chain/status URLs | network activity; inspect and authorize destinations |
| -restrict | restrict CA database selection | quote operators and filter, not a PowerShell filter |
| -out | choose CA database columns | minimize sensitive data |
| -f | force for supported verbs | high impact; not routine |

### 2.1 Read-only investigation verbs

| Verb | Input | Output |
|---|---|---|
| -dump | file | decoded certificate/CSR/CRL structure where recognized |
| -asn | file | ASN.1 structure |
| -hashfile | file + hash algorithm | checksum of exact file bytes |
| -error | error code | decode supported HRESULT/Win32 code |
| -store | store [matching ID] | certificates and related store info |
| -verify | public certificate file | verification diagnostics for that context |
| -URL | public certificate file | URL retrieval inspection UI |
| -urlcache | type or URL | cached URL data info; deletion switch is not read-only |
| -ping | selected CA | enrollment interface availability, not authorization |
| -pingadmin | selected CA | CA admin interface availability |
| -cainfo | selected CA | CA properties |
| -ADCA | AD CA discovery | directory publication context |
| -CATemplates | selected CA | templates offered |
| -Template | template details | directory template context |
| -getreg | CA or Policy path | actual configuration |
| -view | CA database view | bounded request/certificate columns |
| -schema | CA database schema | available column names/types |
| -getcrl | file destination | retrieves public CRL, writes specified file |
| -CAcert | file destination | retrieves public CA certificate to file |
| -csplist | provider list | installed providers, not key exposure |

On CL01 or APP01:

```powershell
certutil.exe -dump C:\PKILab\app01.cer
certutil.exe -asn C:\PKILab\app01.cer
certutil.exe -hashfile C:\PKILab\app01.cer SHA256
certutil.exe -store My
certutil.exe -user -store My
certutil.exe -store Root
certutil.exe -enterprise -viewstore NTAuth
certutil.exe -error 0x80094800
```

For selecting one known cert in a store pass the exact thumbprint as the matching ID (no spaces). Avoid copying full output to a public report. A certificate thumbprint digest usually differs from a hash of PEM-formatted text containing that cert.

### 2.2 CA and registry inspection

Run on CA01 or with authorized RPC access as applicable:

```powershell
$ca = 'CA01\LAB-Lab-Root-CA'
certutil.exe -config $ca -ping
certutil.exe -config $ca -pingadmin
certutil.exe -config $ca -cainfo
certutil.exe -config $ca -catemplates
certutil.exe -getreg CA\AuditFilter
certutil.exe -getreg Policy\EditFlags
certutil.exe -getreg CA\CRLPublicationURLs
```

CA configuration registry on the intended CA is the effective starting point; some updates require service restart and published certificates cannot be retroactively changed. A CA admin interface ping can require different authorization than enrollment ping. Query actual target, not automatically all domain CAs.

### 2.3 Query the CA database for one recorded request

The CA console's Pending, Failed, Issued, Revoked views are views of CA data. Use schema to confirm field names. Select the precise row and narrow columns using an actual request ID recorded during enrollment, not a guessed matching serial. -restrict and -out are native options; quote comma-separated expressions to pass as one argument.

```powershell
$ca = 'CA01\LAB-Lab-Root-CA'
certutil.exe -config $ca -schema
$id = 42 # substitute actual approved lab request ID
$filter = 'RequestID=' + $id
certutil.exe -config $ca -view -restrict $filter -out 'RequestID,RequesterName,Disposition,SerialNumber,CertificateTemplate'
if ($LASTEXITCODE -ne 0) { throw 'CA database query failed; inspect access and syntax' }
```

To inspect a small known ID window, use -restrict 'RequestID>=42,RequestID<45' -out 'RequestID,Disposition' and append Log or other intended view if required. Queue = pending, Log includes issued/revoked/failed, LogFail = failed, Revoked = revoked; Ext/Attrib/CRL access specialized tables. csv changes output representation. Column values can be absent depending on disposition, version and view; don't equate blanks with denied. Request ID belongs to CA database not the EventRecordID. Serial belongs to issuer (consider CA renewal). Request attributes may be supplied by requester and are not inherently verified identities.

## 3. certreq: request transaction syntax

| Verb | Inputs | Output / effect |
|---|---|---|
| -new | INF and request path | creates private key/request unless reuse configured |
| -submit | request file + optional response destinations | sends to selected CA, returns disposition/request ID |
| -retrieve | numeric request ID and output file | retrieve response already issued by same CA, not a new request |
| -accept | issued cert/response | installs certificate and associates existing request key |
| -enroll | template internal name | enrollment using policy |
| -enroll -cert certId renew | selected existing cert | initiate renewal, optionally supported reusekeys |
| -policy / -sign | specialized policy/signing operations | not routine enrollment; require separate CA policy design |
| -machine / -user | supported context selector for verb | verify key and cert store scope |
| -config | selected CA | avoid accidental wrong issuer |

Use [12.03](templates-enrollment.md) full INF and pending request flow. In an approved user context a user template can enroll using certreq -enroll -user TemplateName, only if appropriate policy and template permit. Do not change template permissions simply to make an example run. Use -accept -machine for the machine-key example; same context/original key must remain. If acceptance fails, inspect pending requests in appropriate store, certificate and provider; not a reason to export or copy private key files.

## 4. PowerShell certificate provider

Cert: is a PowerShell provider drive, not a disk volume. Commands work with certificate objects whose properties and provider dynamic parameters differ from file items. Read first, narrow to exact store and item.

```powershell
Get-PSDrive Cert
Get-ChildItem Cert:\
Get-ChildItem Cert:\LocalMachine
Get-ChildItem Cert:\LocalMachine\My -ExpiringInDays 30 |
    Select-Object Subject,Thumbprint,NotAfter,HasPrivateKey
$items = Get-ChildItem Cert:\LocalMachine\My
$items | Where-Object { $_.NotAfter -lt (Get-Date).AddDays(30) } |
    Sort-Object NotAfter | Format-Table Subject,Issuer,NotAfter,HasPrivateKey
$items | ForEach-Object {
    [pscustomobject]@{
        Thumbprint = $_.Thumbprint
        DnsNames = ($_.DnsNameList | ForEach-Object { $_.Unicode }) -join ';'
        EKUs = ($_.EnhancedKeyUsageList | ForEach-Object { $_.ObjectId }) -join ';'
    }
}
```

Some dynamic properties are provider/version dependent. Enumerate Get-Member and actual extensions if absent. -ExpiringInDays includes relevant certificates according to provider rules; explicit NotAfter comparisons allow your own time window and expired/not-yet-valid states.

| Cmdlet | Usual use | Important options |
|---|---|---|
| Get-Certificate | enroll with supported certificate policy | -Template, -CertStoreLocation, -DnsName where authorized, -Url enrolled policy |
| New-SelfSignedCertificate | controlled isolated self-signed labs | -DnsName, -Type, -KeyAlgorithm, -KeyLength, -KeyExportPolicy, -NotAfter, -CertStoreLocation |
| Export-Certificate | public certificate or public chain where supported | -Cert, -FilePath, -Type |
| Import-Certificate | import public cert into selected store | -FilePath, -CertStoreLocation |
| Export-PfxCertificate / Import-PfxCertificate | controlled private-key backup or migration | protected secret input, authorized target, export policy; never routine report |
| Get-PfxData | inspect authorized protected PKCS#12 content metadata | controlled password handling |
| Remove-Item on Cert: | remove chosen store entry | -DeleteKey may delete associated key; do not use for arbitrary expired entries |
| Get-AuthenticodeSignature | verify signed file metadata | -FilePath / -LiteralPath |
| Set-AuthenticodeSignature | approved code signing | selected purpose-specific signer and approved timestamp policy |
| Test-Certificate | supported certificate chain and purpose test | -Policy, -DNSName where applicable |

For example, export one **public** cert from a known store using exact recorded thumbprint and new output path:

```powershell
$thumb = (Read-Host 'Exact lab certificate thumbprint') -replace '\s',''
$cert = Get-Item -LiteralPath ('Cert:\LocalMachine\My\' + $thumb) -ErrorAction Stop
$out = Join-Path $env:TEMP ('lab-public-' + [guid]::NewGuid() + '.cer')
Export-Certificate -Cert $cert -FilePath $out -ErrorAction Stop
certutil.exe -dump $out
```

Remove only this exported public file when finished. Importing public issuer cert to CA intermediate store can help a valid chain; importing a root into Root creates trust and requires explicit approval and independently verified fingerprint, preferably through controlled GPO. Never import a root because a web request failed. Managed certificate import/export of private keys is a separate authorized operation; secrets never appear in command-line arguments or source control.

## 5. CA-side PowerShell families and change verbs

Run Get-Command -Module ADCSAdministration and Get-Help for exact version syntax.

| Family | Read | Authorized mutation only |
|---|---|---|
| Template publication | Get-CATemplate | Add-CATemplate / Remove-CATemplate |
| AIA | Get-CAAuthorityInformationAccess | Add-CAAuthorityInformationAccess / Remove-CAAuthorityInformationAccess |
| CDP | Get-CACrlDistributionPoint | Add-CACrlDistributionPoint / Remove-CACrlDistributionPoint |
| Backup | inspect existing backup metadata | Backup-CARoleService / Restore-CARoleService |
| Role setup | Get-WindowsFeature; Get-Command ADCSDeployment module | Install-AdcsCertificationAuthority and other role-specific setup/uninstall cmdlets |
| AD template attributes | Get-ADObject; Get-Acl AD: | approved template console changes; do not edit numeric flags casually |

certutil -setreg, -delreg, -crl, -revoke, -resubmit, -deny, -dspublish, -addstore, -delstore, -installcert, -renewCert, backup/restore and database maintenance verbs have state effects. Do not treat certutil as a read-only diagnostics program as a whole. certutil -pulse triggers autoenrollment evaluation. certutil -repairstore can modify key association or security properties; diagnose exact mismatch and use supported repair only. Database deletion can remove required historical evidence. Use approval and documented rollback, never indiscriminate -f.

## 6. Small terminal investigations

### 6.1 Time and service scope

```powershell
Get-Date
w32tm.exe /query /status
Get-Service CertSvc -ErrorAction SilentlyContinue
Get-NetTCPConnection -LocalPort 443,636,5986 -State Listen -ErrorAction SilentlyContinue
Get-WinEvent -ListLog '*Certificate*','*CAPI2*' -ErrorAction SilentlyContinue |
    Select-Object LogName,IsEnabled,RecordCount
```

These check local state and availability, not the TLS peer. Correlate with the actual certificate-retrieval/handshake test and [12.07 event evidence](certificate-audit-security.md). Missing service on CL01 is expected: it is not CA01.

### 6.2 Bounded certificate-expiry inventory

Use [Get-PkiHealthSnapshot.ps1](../scripts/Get-PkiHealthSnapshot.ps1) for report sections that explicitly distinguish read failure from empty results. It reports store scope and dates, optional local CA status and selected local audit records; no key export, CA setting change or network endpoint fetch.

For individual native calls check the native exit code, or in scripts record error and continue only when that is intended. Use JSON output for selected metadata with ConvertTo-Json; use Export-Csv for flat rows; don't pipe Format-Table into Export-Csv. Inspect reports before sharing because CN/SAN, issuer, account and network information can be sensitive. See [03 PowerShell](../../powershell/docs/powershell-complete.md).

## References

- [certutil command reference](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/certutil)
- [certreq command reference](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/certreq_1)
- [PKI module](https://learn.microsoft.com/en-us/powershell/module/pki/)
- [Certificate provider](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.security/about/about_certificate_provider)
- [ADCSAdministration](https://learn.microsoft.com/en-us/powershell/module/adcsadministration/)
- [ADCSDeployment](https://learn.microsoft.com/en-us/powershell/module/adcsdeployment/)

[12.07 CA auditing and security →](certificate-audit-security.md)
