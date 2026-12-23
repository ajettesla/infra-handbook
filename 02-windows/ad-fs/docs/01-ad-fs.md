# AD FS: Complete Guide

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

This chapter provides a complete guide to AD FS [Active Directory Federation Services], from fundamentals through federation protocols, settings and protection to logging. Learn how to trace federation from an application request through credential validation and token issuance.

## 1. AD FS Fundamentals

### 1.1 AD FS Setup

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

### 1.2 Federation

```powershell
# Verify the federation endpoints
Test-AdfsEndpoint -Group 'http://schemas.microsoft.com/Federation/2009/02/'

# Check federation metadata
Get-AdfsEndpoint -Name 'fs.lab.example' | Select-Object URL, Target, Protocol

# Configure multi-factor authentication
Set-AdfsGlobalAuthentication -SignInPageDefinitionFile 'C:\Adfs\Mfa.html'
```

## 2. Protocols and Operations

### 2.1 Federation Protocols

```powershell
# Compare SAML assertions, ID tokens and access tokens
# This is typically verified through the AD FS event log or Wireshark capture

# Check the issued tokens
Get-EventLog -LogName 'AD FS/Admin' -After (Get-Date).AddHours(-1) | Where-Object { $_.EventId -ge 1200 -and $_.EventId -le 1203 } | Select-Object TimeGenerated, EventID, Message
```

### 2.2 AD FS Settings and Protection

```powershell
# Check trust endpoints
Get-AdfsEndpoint -Name 'fs.lab.example' | Select-Object URL, Target, Protocol, Certificate

# Check proxy path
Get-WebApplicationProxy -Name 'fs-proxy' | Select-Object *

# Certificate rollover
$cert = Get-Item cert:\LocalMachine\My\<thumbprint>
Set-AdfsEndpoint -TargetService -Identity 'fs.lab.example' -Certificate $cert
```

### 2.3 AD FS Logging

```powershell
# Check AD FS sign-in events
Get-EventLog -LogName 'AD FS/Admin' -After (Get-Date).AddHours(-1) | Select-Object TimeGenerated, EventId, Message

# Check audit controls
Get-WinEvent -LogName 'AD FS/Audit' -MaxEvents 10 | Select-Object TimeCreated, Id, Message
```

## 3. Federation Checks

### 3.1 Prove Delivery from Source to Detection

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

## Sources and Next Steps

- [AD FS and application sign-in](../../ad-fs/docs/13-ad-fs.md) · [Windows course map](../../overview/docs/01-course-map.md] · [Windows logging book](../../logging/docs/00-index.md]

---

*This chapter provides comprehensive coverage of AD FS fundamentals, federation protocols, settings and protection, and logging, consolidating all exercise stages into one complete guide for administrators and investigators.*