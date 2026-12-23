# Windows Certificates

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Check a certificate chain, purpose, host name, private key location and expiry. Configure an isolated certification authority, issue a machine certificate and follow the request into the audit log.

## Certificate Chain Fundamentals

### 1. Check a certificate chain

```powershell
# List certificates in the local machine store
Get-Cert -CurrentUser 'My' | Select-Object Subject, Thumb, NotBefore, NotAfter

# List certificates in the trusted root store
Get-Cert -LocalMachine 'Root' | Select-Object Subject, Thumb, NotBefore, NotAfter

# Verify a certificate chain
$cert = Get-Cert -CurrentUser 'My' -Thumbprint '<thumbprint>'
$chain = New-Object System.Security.Cryptography.X509Certificates.X509Chain
$chain.ChainPolicy.TrustMode = 'Custom'
$chain.ChainPolicy.CustomTrustStore.Add('<root-thumbprint>')
$chain.Build($cert)
$chain.ChainStatus | ForEach-Object { Write-Host "Error: $_" }
```

### 2. Certificate purpose and expiry

| Property | Description |
|---|---|
| Subject | The entity the certificate was issued to |
| Issuer | The entity that issued the certificate |
| NotBefore | The date the certificate becomes valid |
| NotAfter | The date the certificate expires |
| Thumbprint | Unique identifier for the certificate |
| Subject Alternative Name (SAN) | Additional host names the certificate is valid for |
| Private Key Location | Machine store or user store, with or without exportable key |

### 3. Host name validation

```powershell
# Check if a certificate is valid for a host name
$cert = Get-Cert -LocalMachine 'My' -Thumbprint '<thumbprint>'
$san = $cert.SubjectName.Name
Write-Host "Certificate CN: $san"

# Validate against a host name
try {
    $result = $cert.VerifyRevocation()
    Write-Host "Certificate validation result: $result"
} catch {
    Write-Host "Certificate validation failed: $_"
}
```

## Certification Authority

### 4. Configure an isolated certification authority

```powershell
# Install the AD CS role
Add-WindowsFeature AD-Certificate-Dervices -IncludeManagementTools

# Create a standalone root CA
$config = New-CAConfiguration -RootCA -KeySize 2048 -HashAlgorithm SHA256
Install-CA -Configuration $config -CAName 'Lab-Root-CA' -OverwriteExisting

# Create a certificate template
$template = New-CATemplate -Name 'Lab-ServerAuth' -TemplateType 'Server Authentication'
```

### 5. Issue a machine certificate

```powershell
# Request a machine certificate
$request = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2Request
$request subject = 'CN=FS01.lab.example'
$request NotAfter = (Get-Date).AddYears(1)
$request | Export-Cert -Type Csp -Force

# Submit the request to the CA
$ca = Get-Cert -LocalMachine 'CA'
$response = $ca.SubmitRequest($request)
$cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($response.RawData)

# Verify the certificate
Write-Host "Certificate subject: $($cert.Subject)"
Write-Host "Certificate valid from: $($cert.NotBefore)"
Write-Host "Certificate valid until: $($cert.NotAfter)"
```

### 6. Follow the request into the audit log

```powershell
# Check the CA audit log for certificate requests
Get-WinEvent -LogName 'CA' -FilterHashtable @{Id=1001} -MaxEvents 10 | Select-Object TimeCreated, Id, Message

# Check for certificate issuance events
Get-WinEvent -LogName 'CA' -FilterHashtable @{Id=1002} -MaxEvents 10 | Select-Object TimeCreated, Id, Message
```

## Certificate Services Auditing

### 7. CA audit filter

```powershell
# Enable CA audit filtering
Set-CAAudit -Filter 'Request' -Enabled $true

# Check audit events
Get-WinEvent -LogName 'CA' -FilterHashtable @{Id=1001} -MaxEvents 10 | Select-Object TimeCreated, Id, Message
```

### 8. Template auditing

```powershell
# Check template usage events
Get-WinEvent -LogName 'CA' -FilterHashtable @{Id=1003} -MaxEvents 10 | Select-Object TimeCreated, Id, Message
```

## Sources and next steps

- [Certificates](../../certificates/docs/12-certificate-services.md] · [Windows course map](../../overview/docs/01-course-map.md] · [Windows logging book](../../logging/docs/README.md]
