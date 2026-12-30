# 13.06 Web Application Proxy, DNS, firewall and farm availability

[13.05 Claims and policies](claims-authentication-policy.md) · [Chapter 13](ad-fs-complete.md) · [13.07 Federation logging](federation-audit-security.md)

**Lab:** existing AD FS farm, private simulated perimeter network and separate WAP01. Do not publish this lab to the public Internet. Live validation pending.

## 1. Why the proxy is a separate role

Web Application Proxy (WAP) is part of the Remote Access role. It accepts eligible external federation requests on HTTPS and forwards them to AD FS. It can also publish specific backend web applications, either with supported AD FS preauthentication or pass-through. A federation proxy endpoint and an application publishing rule are not the same thing. AD FS remains the token issuer; WAP does not replace AD DS or issue the application's federation token itself.

```mermaid
flowchart LR
    E["External lab client"] --> D["External DNS: fs.lab.example points to WAP"]
    D --> W["WAP01 TLS and proxy trust"]
    W --> I["Internal DNS: fs.lab.example points to internal VIP"]
    I --> A["ADFS01"]
    I --> B["ADFS02"]
    A --> C["AD DS / certificate services"]
    B --> C
    L["Internal client"] --> I
    W --> P["Published app backend if explicitly configured"]
```

Use split DNS (same public service name resolves to different addresses internally and externally). WAP itself must resolve the federation name to internal AD FS/load balancer, not to its own external address, or requests loop.

| Connection | Typical requirement |
|---|---|
| External lab client → WAP | TCP 443 |
| WAP → federation farm | TCP 443; resolve internal federation service name and validate TLS chain |
| WAP → published application | Configured HTTPS backend port, only authorized destinations |
| AD FS → DC/DNS | Supported AD DS, DNS, time and authentication dependencies from Chapter 10 |
| AD FS → SQL | Configured SQL port only if using SQL; not exposed externally |
| Internal WID secondary → primary | TCP 80 for default configuration synchronization |
| Internal load balancer → individual node | Supported HTTP probe, commonly /adfs/probe on TCP 80; internal only |
| AD FS/WAP admin | Restricted approved admin path; never public management ports |
| Certificate verification | Reach appropriate CRL/AIA/OCSP locations defined by certificates |

Alternate certificate authentication may need distinct host/port configurations (certauth federation name or 49443 in applicable binding modes). Verify installed role and application requirements before opening ports. Avoid blanket inbound access. Never expose WID synchronization or administrative ports to perimeter clients.

## 2. Install WAP and establish the trust

Prepare WAP01: fixed IP, correct DNS, supported Windows Server, time sync, trusted root/intermediates, federation TLS certificate and private key per supported topology. WAP does not universally require domain join; follow the selected deployment and preauthentication requirements.

```powershell
Resolve-DnsName fs.lab.example
Test-NetConnection fs.lab.example -Port 443
w32tm /query /status
Get-ChildItem Cert:\LocalMachine\My |
    Select-Object Subject,DnsNameList,Thumbprint,NotAfter,HasPrivateKey
Install-WindowsFeature Web-Application-Proxy -IncludeManagementTools
Get-Command -Module WebApplicationProxy
Get-Help Install-WebApplicationProxy -Full
```

In Server Manager open the Web Application Proxy Configuration Wizard, supply the federation service name fs.lab.example and an authorized federation trust establishment credential. Select the approved federation TLS certificate. Equivalent PowerShell, after verifying the selected thumbprint:

```powershell
$cred = Get-Credential
$thumb = Read-Host 'Approved federation TLS certificate thumbprint'
Install-WebApplicationProxy -FederationServiceName 'fs.lab.example' -CertificateThumbprint $thumb -FederationServiceTrustCredential $cred
Remove-Variable cred
Get-WebApplicationProxyConfiguration
Get-WebApplicationProxyHealth
Get-WebApplicationProxySslCertificate
Get-Service appproxysvc
```

The trust credential is used to establish the proxy trust, not to authenticate all users. The proxy maintains trust with AD FS, including renewal of its trust certificate. Verify health, connectivity and proxy-enabled endpoint availability rather than resetting trust as the first action.

On the federation server:

```powershell
Get-AdfsEndpoint | Select-Object FullUrl,Enabled,Proxy
Get-AdfsProperties | Select-Object HostName,ProxyTrustTokenLifetime
Get-WinEvent -ListLog '*AD FS*'
```

On WAP inspect channel names with Get-WinEvent -ListLog '*WebApplicationProxy*'. Test the external path from a separate client whose DNS really points to WAP. Compare with the internal path using the same federation hostname and appropriate authentication policies.

## 3. Publish an application (optional)

Choose a separate disposable application with HTTPS backend. Configure the required AD FS relying party when using preauthentication. From **Remote Access Management → Web Application Proxy → Publish**, give a unique app name, the appropriate preauthentication method, external HTTPS URL and certificate, and backend HTTPS URL. Review the displayed PowerShell equivalent before applying.

```powershell
Get-WebApplicationProxyApplication | Select-Object Name,ExternalUrl,BackendServerUrl,ExternalPreauthentication
Get-Help Add-WebApplicationProxyApplication -Full
Get-Help Set-WebApplicationProxyApplication -Full
```

For a supported ADFS preauthentication publication, Add-WebApplicationProxyApplication uses the external URL, backend server URL, external certificate thumbprint, ExternalPreauthentication ADFS and the configured ADFSRelyingPartyName. The precise settings depend on the app and authentication method; do not blindly set pass-through to fix a denial. Windows-integrated backend authentication may require carefully scoped Kerberos constrained delegation (Chapter 11).

Prove that the backend accepts the proxy path, direct perimeter access to the backend is blocked, and the intended user can reach only authorized resources. Remove only the dedicated test publication after confirming the target ID.

## 4. Add an AD FS node

Prepare ADFS02 as in [13.02](farm-architecture-deployment.md): domain join, service TLS cert with private key, DNS/time, role, existing gMSA permission, supported OS/farm versions and network access. The directory administrator must authorize ADFS02 to retrieve the gMSA password; verify Test-ADServiceAccount. Then, on ADFS02 only:

```powershell
Install-WindowsFeature ADFS-Federation -IncludeManagementTools
Get-Help Add-AdfsFarmNode -Full
$thumb = Read-Host 'Approved federation TLS certificate thumbprint'
Add-AdfsFarmNode -GroupServiceAccountIdentifier 'LAB\svcAdfs$' -PrimaryComputerName 'ADFS01.lab.example' -PrimaryComputerPort 80 -CertificateThumbprint $thumb
Get-AdfsFarmInformation
Get-AdfsSyncProperties
Get-Service adfssrv
```

This example is for WID and the lab's gMSA; SQL farms use their documented shared-database join procedure. On the primary make a controlled non-disruptive lab configuration change and wait for replication; verify the actual value on both servers. A running service does not prove the secondary has current configuration.

## 5. Load balancing, health and failure model

Configure a private layer-4 TLS-passthrough load balancer following the AD FS/WAP supported design; preserve TLS end to end. The federation name must remain fs.lab.example. Do not use TLS offload as a shortcut. Use a supported node-level probe (HTTP /adfs/probe on port 80 where applicable); verify each directly first.

```powershell
Test-NetConnection ADFS01.lab.example -Port 443
Test-NetConnection ADFS02.lab.example -Port 443
Invoke-WebRequest 'http://ADFS01.lab.example/adfs/probe' -UseBasicParsing
Invoke-WebRequest 'http://ADFS02.lab.example/adfs/probe' -UseBasicParsing
Resolve-DnsName fs.lab.example
```

```mermaid
flowchart TD
    H["Load balancer probe success"] --> P["Node reachable at probe endpoint"]
    P --> Q["Real HTTPS metadata / discovery test"]
    Q --> S["Actual app sign-in test"]
    S --> T["Token accepted by application and authorized user"]
    H -.-> R["Probe alone does not prove AD or token issuance"]
```

For a WID primary outage, existing authentication on healthy secondary nodes may continue while configuration changes are unavailable. Emergency primary promotion is a deliberate recovery operation, not automatic load balancer failover. Isolate the old primary, verify backup and synchronization state, choose exactly one healthy replacement, and follow supported Set-AdfsSyncProperties promotion and secondary reconfiguration. Do not create two writable primaries. SQL farm recovery requires SQL-supported HA and database recovery, not WID role promotion.

## 6. Trace a failed external login

| Symptom | First boundary |
|---|---|
| External DNS returns internal inaccessible IP | Split DNS |
| WAP can't connect to AD FS | Internal DNS, route, TCP 443, trusted TLS chain |
| WAP reports trust failure | Time, certificate validity, WAP health and AD FS Admin |
| Internal works, external fails | Proxy endpoint setting, external TLS/certificate, external policy |
| One node fails, others work | Node cert, health, service, WID sync, DC access |
| Probe works, app fails | Actual request, token, application logs and policy |

Maintain per-node and synthetic app checks. Do not stop services in production to test failover. In a disposable lab drain one node using the load balancer, run normal test requests, re-add it and verify health; record observed outcomes.

## References

- [AD FS requirements](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/overview/ad-fs-requirements)
- [AD FS and WAP deployment](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/deployment/windows-server-2016-ad-fs-deployment)
- [Install-WebApplicationProxy](https://learn.microsoft.com/en-us/powershell/module/webapplicationproxy/install-webapplicationproxy)
- [Add-AdfsFarmNode](https://learn.microsoft.com/en-us/powershell/module/adfs/add-adfsfarmnode)
- [Set-AdfsSyncProperties](https://learn.microsoft.com/en-us/powershell/module/adfs/set-adfssyncproperties)

[13.07 Federation audit and monitoring →](federation-audit-security.md)
