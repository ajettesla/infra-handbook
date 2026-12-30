# 11.04 — Service authentication, SSPI, LDAP, SMB, IIS, RDP and delegation

[← 11.03 NTLM and Negotiate](ntlm-negotiate.md) · [Chapter guide](../../11-authentication/README.md) · [11.05 Credential protection →](credential-protection.md)

**Lab:** approved domain services in lab.example; read [09 networking](../../networking/docs/networking.md), [08 SMB](../../storage/docs/smb-file-services.md) and [10 AD](../../active-directory/docs/active-directory-complete.md). Use current ordinary domain account in a private network. Do not enable insecure transports, broad delegation or additional credentials on shared machines. Some roles require later chapters. Live validation pending.

## 1. SSPI: how a program requests authentication

The Security Support Provider Interface (SSPI) is the API used by many Windows applications for authentication and protected communication. Security Support Providers (SSPs) implement security packages; authentication packages participate in LSA logon. A package handle is not a password and its protocol-specific output tokens are opaque to ordinary application callers. Examples include Kerberos, NTLM, Negotiate, Schannel (TLS), CredSSP. An app may use .NET, WinHTTP or service-specific API that hides most SSPI calls.

```mermaid
sequenceDiagram
    participant CA as Client app
    participant CS as Client SSPI
    participant SA as Server app
    participant SS as Server SSPI
    CA->>CS: AcquireCredentialsHandle (approved identity/package)
    SA->>SS: AcquireCredentialsHandle (inbound)
    CA->>CS: InitializeSecurityContext (target/service)
    CS-->>CA: Opaque security token
    CA->>SA: Carry token in app protocol
    SA->>SS: AcceptSecurityContext
    SS-->>SA: Response / continue / success
    SA-->>CA: Response token if required
    CA->>CS: Continue until context established
    SA->>SS: Query security context / impersonate if applicable
    SA->>SA: Resource authorization
```

SSPI returns status such as SEC_I_CONTINUE_NEEDED or success/failure; callers must support multiple exchanges and release credential/context handles. Requested context attributes (mutual authentication, integrity, confidentiality, delegation) are not all necessarily granted; check returned attributes. Application framing carries the tokens. Don't directly manipulate security tokens to study a normal service. See [Microsoft SSPI](https://learn.microsoft.com/en-us/windows/win32/secauthn/sspi).

### 1.1 Security token versus application token

| Artifact | Scope |
|---|---|
| Windows access token | Kernel reference for identity/groups/privileges, local process/thread access |
| SSPI protocol token | Opaque bytes exchanged to establish security context |
| Kerberos ticket | KDC-issued authentication artifact for specific target |
| TLS certificate | Public certificate binding identity/key; not the private key |
| SAML/OIDC/application token | Signed assertion/token accepted by application according to configured trust |
| Application session cookie | App-specific session state; not a Windows access token |

An AD FS token-signing certificate is distinct from an HTTPS certificate. See [12 certificates](../../certificates/docs/certificates-complete.md) and [13 AD FS](../../ad-fs/docs/ad-fs-complete.md) for those protocols.

## 2. Which service uses which authentication layer?

| Service | Transport/application | Common security mechanism | Outcome checked |
|---|---|---|---|
| SMB | TCP 445 | SMB Session Setup, SPNEGO/Kerberos or NTLM | SMB session then share/NTFS |
| LDAP | TCP 389/636 | SASL approved signing/sealing or validated TLS simple bind | LDAP bind then ACL per operation |
| IIS integrated auth | HTTP(S) 80/443 | WWW-Authenticate Negotiate/NTLM where enabled | Identity/context then application authorization |
| WinRM | HTTP(S) 5985/5986 defaults | WS-Man, Kerberos/Negotiate, certificate or approved alternative | Remoting endpoint configuration and execution identity |
| RDP | TCP/UDP 3389 common | TLS + NLA/CredSSP where configured | Remote interactive session, logon right |
| OpenSSH | TCP 22 common | SSH host key; password/public-key auth supported by service | Windows mapped account and shell authorization |
| NPS | RADIUS/EAP, UDP 1812/1813 common | 802.1X / VPN policy | Network access and accounting |

Network reachability and successful TLS do not imply application authentication. Authenticated application doesn't necessarily grant operations. [09.04 Firewall, NPS, VPN](../../networking/docs/firewall-vpn-routing.md) covers network attachment.

## 3. SMB: from name to session to file

```mermaid
sequenceDiagram
    participant C as CL01
    participant S as FS01 SMB server
    C->>S: TCP connect, SMB Negotiate dialect
    C->>S: Session Setup (security mechanism tokens)
    S-->>C: Session Setup result / context
    C->>S: Tree Connect to Reports share
    S-->>C: Share connect result
    C->>S: Create/open file request
    S->>S: Share ACL and NTFS access check
    S-->>C: File handle or access denied
```

Read-only on CL01 after the approved read:

```powershell
Get-SmbConnection | Select ServerName,ShareName,UserName,Dialect,NumOpens
Get-SmbClientConfiguration | Select RequireSecuritySignature,EnableSecuritySignature
klist.exe tickets
```

On FS01 in authorized management session:

```powershell
Get-SmbSession | Select ClientComputerName,ClientUserName,Dialect,NumOpens
Get-SmbOpenFile | Select ClientComputerName,ClientUserName,Path
Get-SmbServerConfiguration | Select RequireSecuritySignature,EnableSecuritySignature,EncryptData
```

Verify actual session properties on installed build via Get-Member; default policy alone is not proof session is signed/encrypted. Session Setup is authentication; Tree Connect and Create/Open involve resource access checks. Reused sessions/tickets may not produce fresh 4624 or DC events per file. See [08 SMB](../../storage/docs/smb-file-services.md) for share/NTFS roles. Protect path outputs.

## 4. LDAP: bind, protection and actual query

LDAP is a directory protocol, not a synonym for Kerberos. Bind establishes caller identity; search/modify requests are separately evaluated by ACL and schema. Options:

| Mode | Authentication and protection |
|---|---|
| LDAP SASL Negotiate/Kerberos | Integrated auth, require suitable signing/sealing or validated TLS as designed |
| LDAP StartTLS | Upgrade LDAP connection before protected authentication |
| LDAPS | TLS from connection start (TCP 636; GC 3269) |
| Simple bind | Name/secret supplied to LDAP; require validated TLS, never cleartext |
| Anonymous | Limited server capability/discovery where allowed, not general directory access |

A secure search can succeed without an LDAP interface insecure-bind diagnostic. 2889 is conditional, not a general LDAP query event. 1644 is selected performance diagnostics. Audit 4662 requires DS access policy and appropriate SACL; not every query produces this event. Follow actual [10.01 direct LDAP query](../../active-directory/docs/directory-engine-ldap.md) and [10.04 diagnostics](../../active-directory/docs/directory-audit-operations.md). For LDAPS certificates and renewal see [12 AD CS](../../certificates/docs/certificates-complete.md). Do not bypass certificate checks in sample code.

## 5. IIS and HTTP integrated authentication

In IIS, a request reaches HTTP.sys, then the configured server/application authentication path and worker process. A 401 challenge can be part of normal integrated negotiation. An application may use Anonymous, Windows, Basic (only with suitable TLS and explicit policy), certificate or its own login. SPNEGO data may be carried in HTTP headers; do not log those headers raw. Windows Authentication must be installed/enabled for the intended site and compatible clients. Provider order, kernel-mode authentication, app pool identity and SPN ownership matter. Application identity and caller identity are separate; impersonation is an explicit design decision.

```mermaid
flowchart LR
    A["Browser / HTTP client"] --> B["HTTP(S) site"]
    B --> C["401 challenge as applicable"]
    C --> D["Integrated auth with service SPN or approved mechanism"]
    D --> E["IIS/app identity and caller context"]
    E --> F["Application authorization"]
    F --> G["Response"]
```

Read-only inspection on the approved IIS APP01 (role installed):

```powershell
Import-Module WebAdministration
Get-Website | Select Name,State,Bindings
Get-WebApplication | Select Path,ApplicationPool,PhysicalPath
Get-WebConfigurationProperty -PSPath 'IIS:\Sites\Default Web Site' -Filter 'system.webServer/security/authentication/windowsAuthentication' -Name enabled
Get-WebConfigurationProperty -PSPath 'IIS:\Sites\Default Web Site' -Filter 'system.webServer/security/authentication/windowsAuthentication' -Name useKernelMode
Get-WebConfigurationProperty -PSPath 'IIS:\Sites\Default Web Site' -Filter 'system.webServer/security/authentication/anonymousAuthentication' -Name enabled
```

Substitute actual approved site/app path, not always Default Web Site. Inspect providers and advanced settings in IIS Manager → site/Application → Authentication → Windows Authentication. Do not change provider order or kernel-mode setting without understanding service account. For a normal authorized test on an **already configured private Windows-authentication site**, use browser signed-in test and verify the application result. A simple HTTP test can deliberately send current identity only to the verified lab host using authorized TLS:

```powershell
# Use the actual trusted private HTTPS site configured by the IIS lab:
# Invoke-WebRequest -Uri 'https://app01.lab.example/' -UseDefaultCredentials -UseBasicParsing
setspn.exe -Q HTTP/app01.lab.example
```

Inspect IIS W3C status/substatus and authentication logs. 401.1 commonly relates to logon/auth failure, 401.2 config, 401.3 resource ACL; application-specific handling can differ. A final 200 doesn't prove the server used Kerberos; anonymous/different auth or application-level denial possible. Read [15 IIS implementation](../../server-roles/docs/iis-implementation.md).

## 6. RDP, WinRM and SSH distinctions

RDP NLA establishes authentication before a full desktop session, using CredSSP in supported configurations, layered on TLS. A preceding type 3 may be observed; type 10 represents RemoteInteractive. RDP reconnect/disconnect does not equal logoff; examine session and TerminalServices operational logs as well as Security. Remote Credential Guard can reduce credential exposure in supported Kerberos/RDP configurations; Restricted Admin mode has different identity and network behavior. See [remote management](../../remote-management/docs/remote-management.md) for safe configured sessions, not simply opening a port.

WinRM provides WS-Management; it is not RDP. PowerShell remoting endpoints can authorize commands via session configuration, JEA and RunAs design. Kerberos/Negotiate commonly protects messages even over HTTP in supported configurations, but transport/client policy still matters. HTTPS certificates must be trusted. Do not enable AllowUnencrypted, broad TrustedHosts or Basic merely to fix login. An SSH public key is not an AD Kerberos ticket.

Read-only on appropriate remote-management server:

```powershell
Get-Service WinRM,TermService,sshd -ErrorAction SilentlyContinue
Get-ChildItem WSMan:\localhost\Listener -ErrorAction SilentlyContinue
Get-ChildItem WSMan:\localhost\Service\Auth -ErrorAction SilentlyContinue
Get-ChildItem WSMan:\localhost\Client\Auth -ErrorAction SilentlyContinue
Get-WinEvent -ListLog '*TerminalServices*','*WinRM*','*OpenSSH*' -ErrorAction SilentlyContinue |
    Select LogName,IsEnabled,RecordCount
```

Test connection with `Test-WSMan APP01.lab.example` using expected approved configuration; this isn't proof that the caller is allowed to run commands. Check endpoint permissions and actual session identity separately (see [JEA](../../powershell/docs/jea.md)).

## 7. Delegation and the double hop

A service authenticating Priya to APP01 may need to access FS01. If APP01 uses its own service identity, FS01 evaluates that identity. If the business design requires Priya's identity, a supported delegation method must be explicitly planned. An impersonation token sufficient for local access isn't automatically reusable for another remote hop.

```mermaid
flowchart TD
    A["Priya at CL01"] -->|"First hop"| B["APP01 front end"]
    B --> C{"Which backend identity is intended?"}
    C -->|Service identity| D["Backend grants narrow service account access"]
    C -->|Priya identity| E["Approved delegation policy, user restrictions, SPN"]
    E --> F["Backend authenticates supported delegated context"]
    D --> G["FS01 authorization"]
    F --> G
```

| Mode | Meaning and risk |
|---|---|
| No delegation | Backend uses app/service identity or access fails |
| Unconstrained delegation | Broad ability to act on behalf of users in supported flows; avoid |
| Traditional constrained delegation (KCD) | Caller account allows designated backend SPNs |
| Resource-based constrained delegation (RBCD) | Target resource account controls permitted caller identity |
| Protocol transition | Service requests Kerberos identity for an already authenticated user through S4U workflows, when allowed |
| CredSSP | Delegates credentials to trusted remote host; increased exposure, not default fix |
| JEA/RunAs/gMSA | Predefined least-privilege endpoint/service identity; not the same as delegation of end user |

S4U2Self obtains service context to itself for a user (subject to rules), S4U2Proxy requests a backend service ticket on behalf of user using the appropriate evidence and delegation policy. Constraints and user protection (sensitive accounts, Protected Users, authentication policies) matter. Not all protocols support every delegation mode; notably WinRM second-hop support varies and KCD/RBCD are not generic solutions for another WinRM hop. Plan using supported documented application configuration, not broad trust.

### 7.1 Read-only current configuration

From authorized AD management host for the known lab app/resource accounts, with no secret retrieval:

```powershell
Get-ADComputer APP01 -Properties servicePrincipalName,TrustedForDelegation,TrustedToAuthForDelegation,msDS-AllowedToDelegateTo |
    Select Name,servicePrincipalName,TrustedForDelegation,TrustedToAuthForDelegation,msDS-AllowedToDelegateTo
Get-ADComputer FS01 -Properties PrincipalsAllowedToDelegateToAccount |
    Select Name,PrincipalsAllowedToDelegateToAccount
Get-ADUser priya -Properties AccountNotDelegated |
    Select SamAccountName,AccountNotDelegated
```

If app runs as gMSA or domain service user, inspect that account identity instead. AD raw RBCD attribute is a security descriptor; do not export or modify it indiscriminately. Review intended frontend/backend target, exact SPNs, account permissions and user constraints. Investigate modifications with 5136 appropriate attribute SACL. Delegation is different from OU administrative delegation [10.02](../../active-directory/docs/identity-lifecycle.md).

**Benign double-hop practice:** existing approved WinRM endpoint on APP01; sign in with ordinary lab user permitted locally and on FS01. Compare a direct Reports read from CL01 with same read requested inside the authorized remote session. Record actual session identity, result and endpoint controls. Do not configure delegation or forward credentials just to force success. If denied, distinguish missing second-hop authentication from backend authorization. Have app owners select a supported least-privilege service or endpoint design. No changes needed to undo the read-only exercise.

**Check yourself:** why does HTTP 401 not always indicate wrong password? Why can the same domain user access an SMB share directly but not through APP01? Why is a site TLS certificate unrelated to the caller's token?

**References:** [SSPI functions](https://learn.microsoft.com/en-us/windows/win32/secauthn/sspi-functions) · [InitializeSecurityContext](https://learn.microsoft.com/en-us/windows/win32/secauthn/initializesecuritycontext--negotiate) · [Windows authentication in IIS](https://learn.microsoft.com/en-us/iis/configuration/system.webserver/security/authentication/windowsauthentication/) · [Kerberos constrained delegation](https://learn.microsoft.com/en-us/windows-server/security/kerberos/kerberos-constrained-delegation-overview) · [PowerShell second hop](https://learn.microsoft.com/en-us/powershell/scripting/security/remoting/ps-remoting-second-hop)

[← 11.03 NTLM](ntlm-negotiate.md) · [11.05 Credential protection →](credential-protection.md)
