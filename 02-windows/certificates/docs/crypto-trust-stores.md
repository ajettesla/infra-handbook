# 12.01 — Cryptography, X.509, certificate chains and Windows key stores

[← 12.00 PKI foundation](certificates-complete.md) · [Chapter guide](../../12-certificates/README.md) · [12.02 CA architecture and deployment →](ca-architecture-deployment.md)

**Lab:** Windows PowerShell 5.1 on CL01 or APP01, isolated VM. The first exercise does not require AD CS. Live Windows validation pending.

## 1. Start with a message, not a certificate

Priya connects to APP01. DNS returns an address; that alone cannot show who controls the destination. A certificate lets a service associate a public key with an approved identity. The client still has to check the certificate and the service still has to demonstrate control of the private key.

| Primitive | Input and output | Example | Does not prove |
|---|---|---|---|
| Hash | Bytes → fixed-length digest | SHA-256 | Identity or secrecy |
| HMAC | Shared secret + message → authentication code | HMAC-SHA256 | Which holder of the shared secret sent it |
| Symmetric encryption | Shared secret + nonce/IV + plaintext → ciphertext, normally with integrity protection | AES-GCM | Identity without authenticated key setup |
| Public-key signature | Private key + message → signature; public key verifies | RSA-PSS, ECDSA | Whether the signer is entitled to the name |
| Key exchange | Participants derive session key material | ECDHE | Identity unless authenticated |
| Certificate | Public key + subject/constraints + issuer signature | X.509 | Present holder controls the private key |

A nonce is a value intended for one use; an IV is an initialization value. Do not design custom encryption protocols. Hashing a public certificate for identification is different from hashing a password; passwords require a suitable password hashing scheme and protection against guessing.

```mermaid
flowchart LR
  K["Private signing key"] --> S["Sign message digest"]
  M["Message bytes"] --> H["Hash"]
  H --> S
  S --> V["Verify signature"]
  M --> V
  P["Public key"] --> V
  V --> R["Valid or invalid signature"]
  C["Trusted certificate and policy"] --> P
```

### 1.1 Try transparent, synthetic inputs

```powershell
$lab = Join-Path $env:TEMP ('PKIHash-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $lab -ErrorAction Stop | Out-Null
$p = Join-Path $lab 'message.txt'
Set-Content -LiteralPath $p -Value 'hello' -Encoding ASCII -NoNewline
Get-FileHash -LiteralPath $p -Algorithm SHA256
Set-Content -LiteralPath $p -Value 'Hello' -Encoding ASCII -NoNewline
Get-FileHash -LiteralPath $p -Algorithm SHA256
Remove-Item -LiteralPath $p
Remove-Item -LiteralPath $lab
```

Only one byte changed; the digest changes. If an attacker can replace both the bytes and digest, a bare hash is not an authenticity check.

### 1.2 TLS at the boundaries

TLS 1.2 and 1.3 have different handshake structures and supported algorithms. In typical TLS 1.3 with certificate authentication, ClientHello offers supported versions, algorithms and key shares (and usually SNI, the requested server name). ServerHello selects parameters and key share. The parties derive handshake keys; the server then provides its chain, CertificateVerify (signature over handshake context) and Finished (integrity of the handshake). The client validates the chain and name and sends its Finished. Optional client certificate authentication follows the configured protocol. Application data uses derived symmetric keys, not the certificate's public key as a bulk encryption key.

```mermaid
sequenceDiagram
  participant C as CL01 client
  participant S as APP01 TLS server
  participant T as Trust and status sources
  C->>S: ClientHello, name, algorithms, key share
  S-->>C: ServerHello and key share
  Note over C,S: Derive handshake keys
  S-->>C: Certificate chain, CertificateVerify, Finished
  C->>T: Build chain, obtain status if required
  T-->>C: Trust path and status evidence
  C->>C: Verify name, time, purpose and handshake
  C->>S: Finished
  C->>S: Protected application request
  S-->>C: Protected response
```

A successful TLS connection does not establish application authorization. Compare [11.04 SSPI and service authentication](../../authentication/docs/service-authentication-delegation.md). CA signatures and CRLs are independently signed; an HTTP distribution endpoint is commonly used for public CRLs to avoid circular dependence on the very PKI being validated.

## 2. X.509 data structure

X.509 certificates have a signed data section (TBSCertificate, the to-be-signed certificate), signature algorithm and signature value. ASN.1 defines structured data types; DER defines a deterministic binary representation used to encode those structures. An OID (object identifier) is a dotted numeric identifier for an algorithm, extension or policy. A critical extension must be understood and processed for the applicable validation; unsupported critical extensions can invalidate a chain.

| Field or extension | OID when relevant | How to read |
|---|---|---|
| Version | — | X.509 v3 supports extensions |
| Serial number | — | Unique in issuer's scope; not globally unique |
| Issuer and subject | — | Distinguished names; equality alone does not establish trust |
| Validity | — | NotBefore and NotAfter, evaluate at validation time |
| SubjectPublicKeyInfo | — | Algorithm, parameters, public key |
| SAN | 2.5.29.17 | DNS/IP/email/otherName etc.; verify appropriate name type |
| Basic Constraints | 2.5.29.19 | CA flag and optional maximum subordinate CA depth |
| Key Usage | 2.5.29.15 | Digital signature, key encipherment, certificate/CRL signing etc. |
| Extended Key Usage | 2.5.29.37 | Application purpose: TLS server/client, code signing etc. |
| Subject Key Identifier | 2.5.29.14 | Identifier for subject key |
| Authority Key Identifier | 2.5.29.35 | Helps link issuer key |
| Name Constraints | 2.5.29.30 | Limits names subordinate CAs may certify |
| Certificate Policies | 2.5.29.32 | Policy identifiers, potentially CPS links |
| CDP | 2.5.29.31 | CRL discovery locations |
| AIA | 1.3.6.1.5.5.7.1.1 | Issuer access and/or responder locations |
| Signature algorithm & value | — | Issuer's signature over signed fields |

Key Usage and EKU can both restrict use. Compare OIDs, not just localized friendly names. For example Server Authentication = 1.3.6.1.5.5.7.3.1, Client Authentication = 1.3.6.1.5.5.7.3.2, Code Signing = 1.3.6.1.5.5.7.3.3, Smart Card Logon = 1.3.6.1.4.1.311.20.2.2. The absence of EKU does not mean a certificate is automatically harmless; CA constraints and application policy still apply.

Serial numbers may be displayed as hex in different byte ordering by APIs. Thumbprints typically identify the complete cert (Windows commonly shows SHA-1 thumbprints; this does not imply the certificate uses SHA-1 signatures). A renewed certificate with the same key can have a different serial and thumbprint.

## 3. File formats are not purposes

| File appearance | Actual object | Handling |
|---|---|---|
| .cer, .crt | X.509 certificate, DER or PEM | Public key only when confirmed certificate |
| .pem | ASCII text with BEGIN/END markers; can represent several object types | Inspect object, never assume public |
| .der | Binary ASN.1 encoding | Can encode certificate, CSR or other object |
| .req, .csr | PKCS#10 request or other request format | Public key and signed requested attributes; protect identity metadata |
| .p7b, .p7c | PKCS#7/CMS certificate collection or signed data | Generally used for public chains here |
| .pfx, .p12 | PKCS#12 container, potentially keys and chain | Credential-sensitive; never email or attach to audit reports |
| .crl | Signed Certificate Revocation List | Public status material |
| .key | Often private key material | Treat as secret |

Base64/PEM encoding is not encryption. A CSR signature demonstrates possession of a corresponding key for the request format; the CA must still independently authorize the claimed name. A .cer file by itself cannot recreate a lost private key.

## 4. Which Windows component actually owns the key?

CryptoAPI is the traditional cryptographic API; CNG (Cryptography Next Generation) supplies modern APIs. A CSP is a legacy cryptographic service provider; a KSP is a key storage provider for CNG. The Windows certificate store is an object collection and references to associated keys, not a directory of plaintext key files. The provider holds or accesses key material. A TPM or HSM may implement private key operations without exporting the secret. Software providers store protected keys under user/machine context. Never change permissions on whole provider directories to solve an application error.

```mermaid
flowchart TD
  A["Application: IIS, LDAP, PowerShell"] --> B["Schannel / CryptoAPI / CNG"]
  B --> C["Certificate store and key reference"]
  C --> D["Software CSP or KSP"]
  C --> E["TPM / smart card / HSM provider"]
  D --> F["Protected key operations"]
  E --> F
  B --> G["Chain engine and status retrieval"]
```

| Store path (logical) | Use |
|---|---|
| Cert:\CurrentUser\My | Signed-in user's Personal identities |
| Cert:\LocalMachine\My | Computer Personal identities |
| Cert:\LocalMachine\Root | Trusted root authorities |
| Cert:\LocalMachine\CA | Intermediate authorities |
| Cert:\LocalMachine\TrustedPublisher | Trusted publishers |
| Cert:\LocalMachine\Disallowed | Explicitly distrusted certificate entries |
| Cert:\CurrentUser\Request | Pending user request associations (where present) |
| Logical service store | Service-specific certificates, e.g. NTDS; choose service account in MMC |

Effective stores may combine physical policy, enterprise and local sources. AD stores and Group Policy can distribute trust. Removing one local copy does not necessarily remove policy-based trust. NTAuth is an enterprise authorization store relevant to certain AD certificate-authentication paths; it is not the same as the Trusted Root store.

```powershell
Get-PSProvider Certificate
Get-ChildItem Cert:\LocalMachine
Get-ChildItem Cert:\LocalMachine\My |
    Select-Object Subject,Issuer,SerialNumber,Thumbprint,NotBefore,NotAfter,HasPrivateKey
Get-ChildItem Cert:\CurrentUser\My |
    Select-Object Subject,HasPrivateKey,NotAfter
certutil.exe -store My
certutil.exe -user -store My
```

Use certlm.msc for machine, certmgr.msc for current user, mmc.exe + Certificates snap-in for the specific service account. The same displayed subject may appear in several stores. HasPrivateKey is association, not evidence that a service account can successfully perform a signature. Compare the binding, provider, access ACL, and the service's own test.

## 5. Practice with a self-signed certificate without changing trust

Use an isolated user session on CL01. The following creates a single nonexportable self-signed TLS certificate in that user's Personal store, inspects it and removes exactly that item. It deliberately does not install a trust anchor or serve TLS.

```powershell
$cert = New-SelfSignedCertificate -DnsName 'pki-learning.invalid' -Type SSLServerAuthentication -CertStoreLocation 'Cert:\CurrentUser\My' -KeyAlgorithm RSA -KeyLength 2048 -HashAlgorithm SHA256 -KeyExportPolicy NonExportable -NotAfter (Get-Date).AddDays(7) -ErrorAction Stop
$path = 'Cert:\CurrentUser\My\' + $cert.Thumbprint
$dir = Join-Path $env:TEMP ('PKILab-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $dir -ErrorAction Stop | Out-Null
try {
    $public = Join-Path $dir 'test.cer'
    Export-Certificate -Cert $cert -FilePath $public -ErrorAction Stop
    certutil.exe -dump $public
    $cert.Extensions | ForEach-Object {
        [pscustomobject]@{ Oid=$_.Oid.Value; Critical=$_.Critical; Text=$_.Format($true) }
    }
    Get-Item -LiteralPath $path | Select-Object Subject,HasPrivateKey,NotAfter
    certutil.exe -verify $public
} finally {
    Remove-Item -LiteralPath $path -DeleteKey -ErrorAction Stop
    Remove-Item -LiteralPath $dir -Recurse
}
```

The verification is expected to report an untrusted path unless an independent policy already trusts this certificate. Do not install it under Root to turn the negative result green. The deletion applies exclusively to the key created by this block, not a pre-existing service identity. The certificate is nonexportable, not necessarily hardware protected.

## 6. Chain evaluation from the relying party

```mermaid
flowchart TD
  A["Leaf: app01.lab.example"] --> B["Issuer CA cert from supplied chain, store or AIA"]
  B --> C["Root in configured trust anchors"]
  C --> D["Signatures, time, constraints and policy"]
  D --> E["Revocation evidence"]
  E --> F["Application checks DNS name, EKU and private-key proof"]
  F --> G["Accept or reject"]
```

A trust anchor is selected by the relying party, not by the server presenting it. Self-signed is a property, trusted is a decision. Intermediates delivered by the server help build a chain but cannot force trust. AIA can assist with missing issuers, CDP/OCSP can supply status. A locally cached chain may succeed where an uncached client fails. A chain engine and an application may apply different additional policies; even successful certutil verification is not a hostname check for a specific TLS endpoint. See [12.04 publication and revocation](publication-revocation.md).

Inspect a public end-entity cert copied from the lab:

```powershell
certutil.exe -dump C:\PKILab\app01.cer
certutil.exe -verify C:\PKILab\app01.cer
# Only after inspecting URLs and authorizing network retrieval
certutil.exe -verify -urlfetch C:\PKILab\app01.cer
```

**Checkpoint:** identify whether a failure is a wrong subject, untrusted root, missing intermediate, expired item, unsupported purpose, failed revocation check or inaccessible key. Never interpret every chain failure as a missing root.

## References

- [X.509 PKI certificate and CRL profile, RFC 5280](https://www.rfc-editor.org/rfc/rfc5280)
- [TLS 1.3, RFC 8446](https://www.rfc-editor.org/rfc/rfc8446)
- [Certificate provider](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.security/about/about_certificate_provider)
- [certutil](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/certutil)
- [New-SelfSignedCertificate](https://learn.microsoft.com/en-us/powershell/module/pki/new-selfsignedcertificate)

[12.02 — CA architecture and deployment →](ca-architecture-deployment.md)
