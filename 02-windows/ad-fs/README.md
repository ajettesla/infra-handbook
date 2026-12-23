# AD FS

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Trace federation from an application request through credential validation and token issuance.

## AD FS Fundamentals

### 1. AD FS setup

```powershell
# Install the AD FS role
Add-WindowsFeature FS-AD-FS -IncludeManagementTools

# Create the AD FS farm
$fs = New-AdfsFarm -FederalizerName 'fs.lab.example' -AllowUnencryptedSupport $true

# Add a relying party trust
$trust = New-AdfsRelyingPartyTrust -Name 'Test Application' -Identifier 'https://sp.example.com/federation/metadata/xml'

# Configure claim rules
$claimRule = 'c:[Type == "http://schemas.microsoft.com/ws/2008/06/identity/claims/windowsaccountname"] => issue(type = "http://schemas.microsoft.com/claims/identity", value = c.Value)'
Add-AdfsClaimRule -Name 'Windows Account Name' -ClaimRule $claimRule
```

### 2. Federation

```powershell
# Verify the federation endpoints
Test-AdfsEndpoint -Group 'http://schemas.microsoft.com/Federation/2009/02/'

# Check federation metadata
Get-AdfsEndpoint -Name 'fs.lab.example' | Select-Object URL, Target, Protocol

# Configure multi-factor authentication
Set-AdfsGlobalAuthentication -SignInPageDefinitionFile 'C:\Adfs\Mfa.html'
```

## Protocols and Operations

### 3. Federation protocols

```powershell
# Compare SAML assertions, ID tokens and access tokens
# This is typically verified through the AD FS event log or Wireshark capture

# Check the issued tokens
Get-EventLog -LogName 'AD FS/Admin' -After (Get-Date).AddHours(-1) | Where-Object { $_.EventId -ge 1200 -and $_.EventId -le 1203 } | Select-Object TimeGenerated, EventId, Message
```

### 4. AD FS settings and protection

```powershell
# Check trust endpoints
Get-AdfsEndpoint -Name 'fs.lab.example' | Select-Object URL, Target, Protocol, Certificate

# Check proxy path
Get-WebApplicationProxy -Name 'fs-proxy' | Select-Object *

# Certificate rollover
$cert = Get-Item cert:\LocalMachine\My\<thumbprint>
Set-AdfsEndpoint -TargetService -Identity 'fs.lab.example' -Certificate $cert
```

### 5. AD FS logging

```powershell
# Check AD FS sign-in events
Get-EventLog -LogName 'AD FS/Admin' -After (Get-Date).AddHours(-1) | Select-Object TimeGenerated, EventId, Message

# Check audit controls
Get-WinEvent -LogName 'AD FS/Audit' -MaxEvents 10 | Select-Object TimeCreated, Id, Message
```

## Federation checks

### 6. Prove delivery from source to detection

```powershell
# Source: Enable AD FS sign-in auditing and verify event 1200 appears
Import-Module Adfs -Force
Set-ADFSProxy -Enable $true

# Collector: Verify event 1200 appears in forwarded events
Get-WinEvent -LogName 'ForwardedEvents' -FilterHashtable @{Id=1200} -MaxEvents 1

# Parse the event
$event = Get-WinEvent -LogName 'ForwardedEvents' -MaxEvents 1 | ForEach-Object { ConvertFrom-AuditXml -Document $_.ToXml() }
Write-Host "Actor: $($event.Actor)"
Write-Host "Target: $($event.Target)"
Write-Host "Session: $($event.Session)"
```

## Sources and next steps

- [AD FS and application sign-in](../../ad-fs/docs/13-ad-fs.md] · [Windows course map](../../overview/docs/01-course-map.md] · [Windows logging book](../../logging/docs/README.md]
