# Active Directory: Complete Guide

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

This chapter provides a complete guide to Active Directory, from creating a test forest to managing directory operations, objects, replication and trusts. Follow one realistic problem from start to finish: build a test forest, join a client, create users and groups, scope policy and verify changes on a domain controller.

## 1. Directory Setup

### 1.1 Create a Test Forest

```powershell
# On the fresh Server 2022 VM, confirm the final name DC01, static address 10.10.10.10 and preferred DNS 10.10.10.10. Keep one guest adapter.

# Open Server Manager → Add Roles and Features. Install Active Directory Domain Services with management tools. Select Promote this server to a domain controller.

# Select Add a new forest, enter lab.example and keep DNS Server and Global Catalog selected. The catalog helps locate directory objects. Set a private recovery password and record it securely.

# Review prerequisites. A delegation warning can occur in this isolated new forest because there is no managed parent DNS zone. Investigate other failures before installing.

# Complete installation and restart. Sign in using the lab domain administrator.
```

### 1.2 Verify the Directory

```powershell
# Check installed roles and services
Get-WindowsFeature AD-Domain-Services,DNS

# Check services
Get-Service NTDS,DNS,Netlogon,Dnscache

# Check DNS zones
Get-DnsServerZone | Select-Object ZoneName, ZoneType, IsDsIntegrated, DynamicUpdate

# Check forwarder
Get-DnsServerForwarder

# Run diagnostics
dcdiag.exe /test:DNS /DnsBasic /s:DC01
```

Look for installed directory and DNS roles, running services and the `lab.example` zone. Check the forest locator data under `_msdcs.lab.example`. **Netlogon** helps publish and locate domain services. If records are missing, start with the DC's own DNS client, service state and DNS test output.

### 1.3 Join a Client to the Domain

```powershell
# On CL01, join the machine to the lab.example domain
Add-Computer -DomainName lab.example -Credential (Get-Credential) -Restart

# Verify the join
Get-ComputerInfo | Select-Object CsName, DomainRole, CsDomain
```

### 1.4 Verify Trust Relationships

```powershell
# Check forest trust
Get-ForestTrust

# Check domain trust
Get-DomainTrust

# Verify a specific trust
Test-ForestTrust -Name 'lab.example' -TrustType Enterprise
```

## 2. Directory Operations

### 2.1 Directory Operations

```powershell
# Identify naming contexts, database, global catalog and role holders
Get-ADForest | Select-Object Name, RootDomain, ForestMode, DefaultNamingContext
Get-ADDomain | Select-Object Name, DomainMode, InfrastructureMaster, PDCEmulator, RIDMaster, InfrastructureMaster
Get-ADServer -Service 'GlobalCatalog' | Select-Object Name, Site, DNSHostName
```

### 2.2 Directory Objects

```powershell
# Create a disabled test account
New-ADUser -Name 'TestUser' -Enabled $false -Path 'CN=Users,DC=lab,DC=example' -AccountPassword (Read-Host 'Password' -AsSecureString)

# Distinguish its creator, member SID and group SID
$id = $user.ObjectGUID
Write-Host "Created user: $($user.SamAccountName)"
Write-Host "GUID: $($id)"
Write-Host "Primary group ID: $($user.PrimaryGroupId)"
```

### 2.3 Replication and Trusts

```powershell
# Compare a change on two DCs
Repadmin /showreps dc01.lab.example

# Check for pending replication
Repadmin /showobjects dc01.lab.example dc02.lab.example /errorsonly

# Verify which domain accepts an identity
# A write to DC01 replicates to DC02; check which domain's naming context holds the change
```

## 3. Directory Objects

### 3.1 Create and Manage Objects

```powershell
# Create a disabled test account
New-ADUser -Name 'TestUser' -Enabled $false -Path 'CN=Users,DC=lab,DC=example' -AccountPassword (Read-Host 'Password' -AsSecureString)

# Distinguish its creator, member SID and group SID
$id = $user.ObjectGUID
Write-Host "Created user: $($user.SamAccountName)"
Write-Host "GUID: $($id)"
Write-Host "Primary group ID: $($user.PrimaryGroupId)"
```

### 3.2 Replication and Trusts

```powershell
# Compare a change on two DCs
Repadmin /showreps dc01.lab.example

# Check for pending replication
Repadmin /showobjects dc01.lab.example dc02.lab.example /errorsonly

# Verify which domain accepts an identity
# A write to DC01 replicates to DC02; check which domain's naming context holds the change
```

## 4. Replication and Trusts

### 4.1 Replication

```powershell
# Compare a change on two DCs
Repadmin /showreps dc01.lab.example

# Check for pending replication
Repadmin /showobjects dc01.lab.example dc02.lab.example /errorsonly

# Verify which domain accepts an identity
# A write to DC01 replicates to DC02; check which domain's naming context holds the change
```

### 4.2 Trusts

```powershell
# Check forest trust
Get-ForestTrust

# Check domain trust
Get-DomainTrust

# Verify a specific trust
Test-ForestTrust -Name 'lab.example' -TrustType Enterprise
```

## 5. Group Policy

### 5.1 Group Policy Basics

```powershell
# Create a Group Policy Object
New-GPO -Name 'TestPolicy' -Comment 'Lab test policy'

# Link the GPO to an OU
Set-GPLink -Target 'OU=People,DC=lab,DC=example' -LinkName 'TestPolicy'

# Edit GPO settings
Set-GPRegistryValue -GPO 'TestPolicy' -Key 'HKLM\Software\Test' -Value 'LabValue'

# Report on GPO settings
Get-GPReport -GPO 'TestPolicy' -ReportType Html -Path 'C:\LabReports'
```

## 6. Sources and Next Steps

- [Windows course map](../../overview/docs/01-course-map.md] · [Windows logging book](../../logging/docs/README.md]

---

*This chapter provides comprehensive coverage of Active Directory from forest creation through directory operations, object management, replication, trusts and group policy, consolidating all exercise stages into one complete guide for administrators and investigators.*