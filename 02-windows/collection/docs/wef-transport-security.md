# WEF communication: WinRM, WS-Management, Kerberos and HTTPS

**Chapter 18 · Further study 18.02**

[Main book](collection-complete.md) · [← Architecture](collection-architecture.md) · [Next → WEF implementation](wef-subscriptions.md)

> Read [09 networking](../../networking/docs/networking.md), [11 authentication](../../authentication/docs/authentication-complete.md), [12 AD CS](../../certificates/docs/certificates-complete.md), [14 WinRM](../../remote-management/docs/winrm-wsman.md). Dedicated lab machines and console access; live validation pending.

## 1. What travels on the network?

WEF uses web services management (WS-Man) carried over HTTP or HTTPS, including subscription discovery and event delivery messages. WinRM implements WS-Man. Wecsvc manages collector subscriptions. The source local Event Log reader and forwarding plugin act on selected channel records. The payload may include rendered descriptions or structured event data. It is not a bare EVTX file sent over SMB.

```mermaid
sequenceDiagram
    participant S as CL01 forwarding plugin
    participant K as DC/KDC
    participant W as WEC01 WinRM endpoint
    participant C as Wecsvc
    participant E as ForwardedEvents
    S->>K: Resolve service authentication
    K-->>S: Kerberos service ticket where applicable
    S->>W: WS-Man request /SubscriptionManager/WEC
    W->>C: Validate identity and allowed subscriptions
    C-->>S: Subscription query and delivery settings
    S->>S: Read selected local events
    S->>W: Subscription delivery / heartbeat
    W->>C: Received records
    C->>E: Store forwarded events
```

Source-initiated enrollment and push/pull delivery configuration are different concepts. Do not infer connection direction solely from a delivery mode label; inspect topology and actual sockets. For source-initiated enrollments the sources contact the collector URL. Collector-initiated setup needs source inbound listener access.

## 2. Authentication and authorization are different checks

| Boundary | Common identity | What grants permission |
|---|---|---|
| Source local channel | Forwarding service (normally Network Service) | Channel ACL and applicable rights; Security may require Event Log Readers membership |
| Source enrollment | Domain machine account CL01$ (Kerberos) or configured certificate identity | Collector subscription allowed-source descriptor or certificate lists |
| Listener | WinRM service | Transport, authentication method, firewall and endpoint configuration |
| Collector storage | Wecsvc | Writes destination channel |
| SIEM reader on WEC | Separate agent service identity | Read ForwardedEvents, not blanket domain admin |

HTTP on 5985 is not TLS. In a correctly authenticated Kerberos domain session WinRM can provide message-level encryption/integrity; do not equate HTTP with sending the event/password in plain text or assume every HTTP setup is protected. Use approved FQDNs, verify Kerberos and configured security; HTTPS on 5986 adds TLS transport and certificate validation. Do not enable Basic over HTTP, AllowUnencrypted, broad TrustedHosts, or disable certificate validation to fix WEF. WEF is not an instruction to enable PowerShell remoting everywhere.

```powershell
# On CL01, observe only:
Resolve-DnsName WEC01.lab.example
Test-NetConnection WEC01.lab.example -Port 5985
Test-WSMan -ComputerName WEC01.lab.example -Authentication Kerberos
w32tm.exe /query /status
klist.exe
# On WEC01:
winrm.exe enumerate winrm/config/listener
winrm.exe get winrm/config/service
winrm.exe get winrm/config/service/auth
Get-Service WinRM,Wecsvc,EventLog
Get-NetTCPConnection -State Listen -LocalPort 5985,5986 -ErrorAction Continue
```

Test-WSMan with current interactive identity is a listener/authentication probe; it does not run as the WEF machine account. Verify actual forwarding runtime and source plugin events. Use setspn -Q HTTP/WEC01.lab.example as an authorized read-only investigation if SPN ownership is questioned; absence of an explicit HTTP entry does not establish Kerberos failure because service class mappings can apply. Do not create duplicate SPNs. Compare DC ticket evidence and target logon session as in Chapter 11.

## 3. Domain vs non-domain HTTPS

```mermaid
flowchart LR
    A["Source machine certificate: client auth"] --> M["Collector TLS listener"]
    C["Collector server certificate: name + server auth"] --> M
    T["Trusted issuing chain + revocation"] --> M
    M --> I["WinRM certificate mapping"]
    I --> S["Subscription approved issuer and source identities"]
    S --> L["Source local reader ACL and destination"]
```

HTTPS is useful across sites, untrusted domains or workgroup boundaries; certificates do not remove the need for source allowlisting. For a dedicated lab using a supported on-premises CA:

1. Enroll WEC01 server certificate with Server Authentication EKU, correct FQDN in subject/SAN, private key in LocalMachine Personal store. Each source needs Client Authentication EKU, its FQDN, machine private key and trusted chain. Ensure source/collector reach revocation endpoints. See Chapter 12 for issuance, renewal and revocation.
2. Inspect existing HTTPS listener, certificate thumbprint and ownership before change. Use the deployment owner to create the correct HTTPS listener on WEC01 and enable certificate authentication, restricted to lab network. Do not delete a working listener to force an example. On the isolated machine a new listener command is shown below; execute only if no matching listener and approval exists.
3. Microsoft non-domain WEF deployment uses a WinRM certificate mapping to a local collector identity and corresponding approved non-domain issuer and subject list. Follow the referenced procedure for the specific OS; its example maps to a local administrator, which is high privilege. Use a dedicated collector/issuing CA, separate source certificates, explicit source subject restrictions, narrowly scoped endpoint permissions per supported design, and reviewed credential handling; never map arbitrary enterprise certificates to an administrator. Enter credentials through a supported secure administration method, not command history or repository. Do not weaken Schannel trust globally; confirm chain policy with PKI owner.
4. On source enable the target Subscription Manager policy with HTTPS FQDN, port 5986, Refresh and IssuerCA thumbprint of the CA issuing the client cert. Source certificate private key access must permit the forwarding identity as required by the supported procedure. Select non-domain sources on collector and approve only exact intended subject names and issuer(s). Test certificate auth, then actual subscription enrollment.
5. Monitor expiry, revoked certificates, subject/issuer changes and access errors. Rotate under an approved maintenance plan, validate before removing old mappings. Restore only lab-created listener/mapping/certificate/policy via owner, never shared trust roots.

```powershell
# On collector: inspect certificate metadata (no private key export)
Get-ChildItem Cert:\LocalMachine\My |
    Select Subject,Thumbprint,NotBefore,NotAfter,HasPrivateKey,EnhancedKeyUsageList
winrm.exe enumerate winrm/config/listener
winrm.exe enumerate winrm/config/service/certmapping
# Template: only on new dedicated collector with confirmed certificate
# winrm.exe set winrm/config/service/auth '@{Certificate="true"}'
# winrm.exe create 'winrm/config/Listener?Address=*+Transport=HTTPS' '@{Hostname="WEC01.lab.example";CertificateThumbprint="REPLACE_WITH_APPROVED_SERVER_CERT_THUMBPRINT"}'
# From source:
Test-NetConnection WEC01.lab.example -Port 5986
# Test-WSMan -ComputerName WEC01.lab.example -UseSSL -Port 5986
```

Setting format (values are placeholders, not a working thumbprint):

```text
Server=https://WEC01.lab.example:5986/wsman/SubscriptionManager/WEC,Refresh=300,IssuerCA=REPLACE_WITH_CLIENT_ISSUING_CA_THUMBPRINT
```

Do not mistake the collector server certificate's thumbprint for IssuerCA. Test TLS/name/revocation independently of WinRM permissions. HTTPS across trust boundaries is a separate deployment project; the executable core lab in 18.03 uses trusted domain Kerberos instead of insecure shortcuts.

## 4. Ports, logs and failure isolation

| Check | Native command or log | Interpretation |
|---|---|---|
| DNS | Resolve-DnsName | Name and address, not service identity |
| TCP | Test-NetConnection | Listener reachability, not event permission |
| Protocol | Test-WSMan, winrm enumerate | WS-Man response, not source enrollment |
| Auth | WinRM Operational, Security 4624/4625, DC Kerberos records | Examine actual machine/account and package |
| TLS | System Schannel, CAPI2 Operational if appropriately enabled | Chain, expiry, revocation and handshake errors |
| WEF | Microsoft-Windows-Eventlog-ForwardingPlugin/Operational on source | Subscription activation, warnings/errors |
| WEC | wecutil gr; Microsoft-Windows-EventCollector/Operational where present | Source runtime, last error, heartbeat |

If firewall needs change, exact collector address/profile and source subnet only, approved baseline. Domain-authenticated listeners require domain trust and synchronized time. No broad inbound rule or password reuse. Proceed to [18.03](wef-subscriptions.md).

References: [WEF source initiated / HTTPS](https://learn.microsoft.com/en-us/windows/win32/wec/setting-up-a-source-initiated-subscription) · [WinRM HTTPS](https://learn.microsoft.com/en-us/troubleshoot/windows-client/system-management-components/configure-winrm-for-https) · [PowerShell remoting security](https://learn.microsoft.com/en-us/powershell/scripting/security/remoting/winrm-security).
