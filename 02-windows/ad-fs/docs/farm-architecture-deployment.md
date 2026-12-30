# 13.02 — AD FS service architecture, WID/SQL, gMSA and first farm

[← 13.01 Federation foundations](federation-fundamentals.md) · [Chapter guide](../../13-ad-fs/README.md) · [13.03 SAML and WS-Federation →](saml-wsfed-trusts.md)

**Lab:** Windows Server 2022/2025, lab.example domain, ADFS01 10.10.10.40, ADFS02 10.10.10.41 optional later, APP01 10.10.10.60, existing DC01/DC02, CA01 and CL01. Disposable internal network with console access, no public exposure. Live Windows validation pending.

## 1. What runs when AD FS is installed?

AD FS is a Windows Server role, not an IIS website to create manually. Modern AD FS uses HTTP.sys for HTTPS listeners; the Windows service adfssrv processes applicable federation endpoints. The configuration database stores farm settings, trusts, endpoints and policy. The service account must access configuration, AD attributes as authorized, and cryptographic resources. WID (Windows Internal Database) is a SQL-based local database service managed with the role. SQL Server is a separate supported configuration store choice.

```mermaid
flowchart TD
  B["Browser HTTPS to fs.lab.example"] --> H["HTTP.sys TLS binding and listener"]
  H --> F["AD FS service: endpoint and request pipeline"]
  F --> A["AD DS / authentication provider"]
  F --> C["Claims engine and policy"]
  C --> K["Token signing / decryption key operations"]
  F --> W["WID local configuration database or SQL"]
  K --> T["Browser/app token response"]
  F --> L["AD FS/Admin and Security audit"]
```

| State | Where to inspect | Do not confuse with |
|---|---|---|
| Role binaries/service | Server Manager; Get-Service adfssrv / CIM | WAP service |
| Listener/SSL | Get-AdfsSslCertificate, netsh http show sslcert, HTTP.sys | token signing certificate |
| WID | service MSSQL$MICROSOFT##WID where applicable; Get-AdfsSyncProperties | CA ESE database or AD NTDS |
| SQL configuration | supported SQL instance, DB owner/security and service identity | per-node replicated WID copy |
| AD service identity | gMSA or supported service account, SPN, group membership | user authenticating to RP |
| DKM | protected AD objects used for managed key material | public certificate metadata |
| Private key provider | certificate and key context, AD FS managed keys | app session cookie |
| Policy | AD FS Management and cmdlets | direct edit of database tables |

DKM (distributed key manager) is part of the protected configuration/key-management boundary. Sensitive data in the configuration store and DKM together warrants privileged access control. Do not enumerate or export DKM secrets to troubleshoot normal federation. Manage through supported AD FS tools.

## 2. WID vs SQL and farm behavior

```mermaid
flowchart TD
  subgraph W["WID topology"]
    P["ADFS01 primary: configuration writes"] --> S["ADFS02 secondary: polled copy"]
    P --> U["Process authentication"]
    S --> V["Process authentication"]
  end
  subgraph Q["SQL topology"]
    X["ADFS node"] --> DB["Shared SQL configuration DB"]
    Y["ADFS node"] --> DB
  end
```

A WID secondary is not passive for user sign-in. The primary controls configuration writes; secondaries poll configuration. If primary fails, existing configured authentication may continue on healthy secondaries, but configuration changes and features needing primary/store coordination may fail. SQL farms use shared database, not WID primary/secondary role semantics. SQL availability/backup, service identity, network and certificate consistency all still matter.

Microsoft documents WID up to 30 federation nodes with at most 100 relying party trusts, with limitations including SAML artifact resolution and certain token replay detection scenarios. Larger or feature-specific designs need SQL. These are design boundaries, not target sizes. Confirm installed version, farm behavior level, supported SQL version and DR design before choosing. A single-node WID farm is sufficient for the first lab. Never run SQL updates directly against AD FS configuration tables.

## 3. Host, DNS, time and TLS preparation

| Name | Address | Purpose |
|---|---|---|
| ADFS01.lab.example | 10.10.10.40 | first node |
| ADFS02.lab.example | 10.10.10.41 | later WID secondary |
| fs.lab.example | initial 10.10.10.40 | shared federation service name |
| app01.lab.example | 10.10.10.60 | isolated application host |
| CL01 | existing lab | test client |
| WAP01 | separate perimeter lab subnet | optional proxy |
| DC01/DC02 | 10.10.10.10/.11 | AD DS, DNS, Kerberos |

On DNS management station inspect whether record exists before creating. Only add this new record in the private lab zone if absent; don't overwrite an existing service.

```powershell
Get-DnsServerResourceRecord -ZoneName 'lab.example' -Name 'fs' -ErrorAction SilentlyContinue
# New lab only after independently confirming absent name and correct IP:
Add-DnsServerResourceRecordA -ZoneName 'lab.example' -Name 'fs' -IPv4Address '10.10.10.40'
```

On ADFS01:

```powershell
hostname.exe
Get-CimInstance Win32_ComputerSystem | Select-Object Name,Domain,PartOfDomain
Get-NetIPConfiguration
Resolve-DnsName fs.lab.example
Resolve-DnsName -Type SRV '_ldap._tcp.dc._msdcs.lab.example'
nltest.exe /dsgetdc:lab.example
Test-ComputerSecureChannel -Verbose
w32tm.exe /query /status
Get-WindowsFeature ADFS-Federation
```

Request suitable TLS certificate via [12.03](../../certificates/docs/templates-enrollment.md) for fs.lab.example, not ADFS01 alone. Use the approved narrow server-authentication template and independent name approval. Install in LocalMachine\My with private key, verify SAN, purpose and chain from CL01. If planning alternate TLS client certificate authentication using certauth.fs.lab.example, evaluate extra SAN and bindings before issuance. For hostname-specific TLS, CN alone is not sufficient when clients require SAN. Farm nodes use same service TLS certificate per supported deployment; plan authorized private key distribution or appropriate supported provider process, never make all keys exportable just to simplify setup.

```powershell
Get-ChildItem Cert:\LocalMachine\My |
    Select-Object Subject,DnsNameList,EnhancedKeyUsageList,Thumbprint,NotAfter,HasPrivateKey
```

## 4. Service account, KDS and SPN

Use a dedicated group-managed service account (gMSA), authorized only for farm nodes. It automatically manages password; computer principals must be allowed to retrieve it. Check [04 accounts](../../accounts/docs/accounts-complete.md) and [10 identity lifecycle](../../active-directory/docs/identity-lifecycle.md).

In approved forest administration session:

```powershell
Import-Module ActiveDirectory
Get-ADDomain | Select-Object DNSRoot,NetBIOSName,DistinguishedName
Get-KdsRootKey
Get-ADComputer ADFS01
setspn.exe -Q HOST/fs.lab.example
```

If no KDS root key exists, the authorized forest administrator creates it once using Add-KdsRootKey -EffectiveImmediately, then allows the documented replication/availability window (normally up to 10 hours). Do not backdate root keys on a real forest or create one per gMSA. Continue only after AD replication and KDS readiness. In the dedicated lab OU create the new security group and gMSA if not present. Example uses pre-existing OU=Groups,OU=Lab:

```powershell
$base = (Get-ADDomain).DistinguishedName
$ou = "OU=Groups,OU=Lab,$base"
Get-ADOrganizationalUnit -Identity $ou -ErrorAction Stop
if (Get-ADGroup -LDAPFilter '(cn=GG-ADFS-Hosts)') { throw 'Existing group; inspect before proceeding' }
if (Get-ADServiceAccount -LDAPFilter '(cn=svcAdfs)') { throw 'Existing gMSA; inspect before proceeding' }
New-ADGroup -Name 'GG-ADFS-Hosts' -GroupScope Global -GroupCategory Security -Path $ou
Add-ADGroupMember -Identity 'GG-ADFS-Hosts' -Members (Get-ADComputer ADFS01)
New-ADServiceAccount -Name 'svcAdfs' -DNSHostName 'fs.lab.example' -PrincipalsAllowedToRetrieveManagedPassword 'GG-ADFS-Hosts'
Get-ADServiceAccount -Identity 'svcAdfs' -Properties PrincipalsAllowedToRetrieveManagedPassword,ServicePrincipalName
```

On ADFS01 refresh computer membership using approved reboot if necessary. With AD PowerShell management tools installed, Test-ADServiceAccount svcAdfs checks gMSA readiness after required supported local configuration. Use documented AD FS installation process for service rights and SPN. The Windows HOST/fs.lab.example service identity must resolve uniquely to designated account, not both host computer and gMSA. Don't register competing SPNs or disable Kerberos when setup fails.

```mermaid
flowchart LR
  C["ADFS01 computer principal"] --> G["GG-ADFS-Hosts membership"]
  G --> M["Authorized retrieval for svcAdfs gMSA"]
  K["KDS root and AD replication"] --> M
  M --> S["AD FS service starts"]
  P["Unique federation service SPN"] --> S
  T["TLS certificate/key"] --> S
```

Normal admin work should not use Domain Admin. First installation needs documented domain preparation/setup permissions, and delegated administration is available. Record operator, service account and group ownership, preserve Generate security audits and Log on as a service rights. Do not disable endpoint protection or widen rights to all servers.

## 5. Install the first WID farm

On new ADFS01 elevated Windows PowerShell 5.1. Install role, inspect actual cmdlet syntax, select exact verified TLS cert.

```powershell
Install-WindowsFeature ADFS-Federation -IncludeManagementTools
Import-Module ADFS
Get-Command Test-AdfsFarmInstallation,Install-AdfsFarm -Syntax
$thumb = (Read-Host 'Approved federation TLS thumbprint') -replace '\s',''
$cert = Get-Item -LiteralPath ('Cert:\LocalMachine\My\' + $thumb) -ErrorAction Stop
if (-not $cert.HasPrivateKey -or $cert.NotAfter -le (Get-Date)) { throw 'Unusable TLS certificate' }
# Confirm intended name/EKU and chain first.
$setup = @{
    CertificateThumbprint = $cert.Thumbprint
    FederationServiceName = 'fs.lab.example'
    FederationServiceDisplayName = 'LAB Lab Federation'
    GroupServiceAccountIdentifier = 'LAB\svcAdfs$'
}
Test-AdfsFarmInstallation @setup
```

Confirm NETBIOS name from Get-ADDomain; substitute correct account. Some versions/parameter sets expose different Test-AdfsFarmInstallation parameters, so check Get-Command syntax and use matching test parameters or deployment wizard prerequisites. Do not run install when prerequisite result reports error. If service already configured, stop. After review and only on fresh authorized first server:

```powershell
Install-AdfsFarm @setup
```

GUI alternative: Server Manager → Notifications → Configure federation service → Create first federation server in a federation server farm → authorized setup credential → service certificate/name → gMSA → WID → review → configure. Choose one installation method. SQL uses a different parameter set with -SQLConnectionString and approved SQL preparation; the wizard supports generating deployment script. Never point a test farm at an existing farm's SQL database or use OverwriteConfiguration to bypass errors.

## 6. Verify control plane and actual request path

```powershell
Get-Service adfssrv
Get-CimInstance Win32_Service -Filter "Name='adfssrv'" |
    Select-Object Name,State,StartName,PathName,ProcessId
Get-AdfsFarmInformation
Get-AdfsSyncProperties
Get-AdfsProperties | Select-Object HostName,Identifier,AuditLevel,AutoCertificateRollover,SsoLifetime
Get-AdfsSslCertificate
Get-AdfsCertificate | Select-Object CertificateType,IsPrimary,@{n='Thumbprint';e={$_.Certificate.Thumbprint}},@{n='NotAfter';e={$_.Certificate.NotAfter}}
Get-AdfsEndpoint | Select-Object Protocol,AddressPath,Enabled,Proxy
netsh.exe http show sslcert
setspn.exe -Q HOST/fs.lab.example
```

From CL01 use validated HTTPS, no skipping cert checks:

```powershell
Resolve-DnsName fs.lab.example
Test-NetConnection fs.lab.example -Port 443
Invoke-WebRequest 'https://fs.lab.example/FederationMetadata/2007-06/FederationMetadata.xml' -UseBasicParsing |
    Select-Object StatusCode
Invoke-RestMethod 'https://fs.lab.example/adfs/.well-known/openid-configuration' |
    Select-Object issuer,authorization_endpoint,token_endpoint,jwks_uri
```

Inspect actual issuer and signing keys in metadata. This proves protocol discovery, not issuance. Enable [13.07 auditing](federation-audit-security.md) before the sign-in experiment. Configure a real SAML SP or run OIDC lab in later lessons. Don't enable IdP-initiated sign-on solely for testing; application-initiated flow is more useful.

## 7. Network and endpoint map

| Path | Protocol/port | Notes |
|---|---|---|
| Client / WAP → AD FS | HTTPS TCP 443 | secure token service |
| AD FS → AD DS | DNS, Kerberos, LDAP, RPC etc. as required | use AD networking chapter |
| Federation nodes → WID primary | HTTP TCP 80 default (config sync) | internal restricted farm path, not client web app |
| AD FS → SQL | configured SQL port (often TCP 1433) | only SQL design |
| AD FS node coordination | applicable AD FS internal ports (e.g. 1501 for modern configurations) | review actual feature/firewall requirements |
| Client → WAP alternate cert auth | feature-specific TCP 49443 or alternate certauth hostname/443 | not required for ordinary forms/WIA |
| Clients/server → PKI endpoints | configured AIA/CDP/OCSP | verify chain/status |

Get-AdfsEndpoint shows enabled federation endpoint and whether exposed through proxy. Endpoint exposure is not the same as an app trust or an OS listener. Review default endpoints against application requirements; don't blanket enable legacy WS-Trust endpoints. See [13.06 WAP and scale](wap-scale-network.md).

## 8. Troubleshooting by layer

| Symptom | Check |
|---|---|
| Role installation succeeds, config fails | prerequisites, existing farm, service identity, TLS/key, AD permissions, setup log |
| DNS points to wrong node | service vs computer name, split DNS, LB |
| adfssrv fails to start | service account readiness, config DB, Admin events, TLS/key/DKM permissions under vendor support |
| 443 connects but metadata fails | HTTP.sys binding, federation service name, chain, service health |
| WIA repeatedly prompts | HOST SPN ownership, browser zone/agent eligibility, Kerberos and current auth policy |
| WID secondary config stale | primary sync status and internal path, version/FBL; not AD replication |
| Metadata valid but RP login fails | separate trust, claim, policy and app validation |

No farm overwrite, TLS bypass, arbitrary private-key ACL change or broad authentication policy change. Record status and selected node.

## References

- [AD FS requirements](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/design/ad-fs-requirements)
- [Install-AdfsFarm](https://learn.microsoft.com/en-us/powershell/module/adfs/install-adfsfarm)
- [Configuration database](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/technical-reference/the-role-of-the-ad-fs-configuration-database)
- [Secure AD FS/WAP](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/deployment/best-practices-securing-ad-fs)

[13.03 SAML and WS-Federation →](saml-wsfed-trusts.md)
