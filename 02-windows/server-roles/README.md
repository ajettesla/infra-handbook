# Windows Server Roles

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Choose a directory or rights service and identify its account store and evidence. Follow the request and identity across IIS, RADIUS, file services and a hybrid directory.

## Contents

| Part | Question | Practice |
|---|---|---|
| [1 · Service boundaries](#part-1-service-boundaries) | Choose a directory or rights service | Identify account store and evidence for each role |
| [2 · IIS](#part-2-iis) | Connect a site binding, worker identity, HTTP result and access log | Configure a web site and test access |
| [3 · File servers and DFS](#part-3-file-servers-and-dfs) | Resolve a namespace to its target and compare share access with actual file use | Publish a share and verify access |
| [4 · Network Policy Server](#part-4-network-policy-server) | Explain a RADIUS decision using its policy, client and reason code | Configure NPS and test authentication |
| [5 · Other Windows roles](#part-5-other-windows-roles) | Choose one role and record its dependencies, health check, log and recovery owner | Pilot one role and record its behavior |

## Part 1 Service boundaries

### 1.1 Choose a directory or rights service

| Role | Account store | Evidence to collect |
|---|---|---|
| AD DS | AD database (NTDS.dit) | DNS, SYSVOL, role holders, replication metadata |
| AD FS | AD FS configuration database | Trust endpoints, certificates, token events |
| NPS | Local database (NPS radboks) | Policy, client, reason code, RADIUS events |
| IIS | IIS configuration database (Metadata.xml) | Site bindings, worker identity, logs |
| File server | File system (NTFS) + AD if domain-joined | Share permissions, folder permissions, access logs |

### 1.2 Identify the account store for each role

```powershell
# AD DS: Check database location and role holders
Get-ADForest | Select-Object Name, RootDomain, InfrastructureMaster
Get-ADDomainController | Select-Object Name, Site, DNSHostName, IsGlobalCatalog

# AD FS: Check configuration database
Get-Item 'C:\AD FS\FS\Microsoft\Azure\Device\Authentication\Configuration'

# NPS: Check NPS database
Get-Item 'C:\Program Data\NPS\RadiusServer\RADIUS'

# IIS: Check IIS metadata
Get-Item 'C:\Windows\System32\inetsrv\Metadata.xml'

# File server: Check share and folder permissions
Get-SmbShare | Select-Object Name, Path, FullAccess, ReadAccess
Get-Acl -LiteralPath 'C:\SharedFolder'
```

## Part 2 IIS

### 2.1 Connect a site binding, worker identity, HTTP result and access log

```powershell
# Create a web site
New-Website -Name 'TestSite' -Port 80 -PhysicalPath 'C:\WebSite' -HostHeader 'www.example.com'

# Configure worker identity
$appPool = Get-Website -Name 'TestSite' | Select-Object -ExpandProperty ApplicationPool
Set-ItemProperty -Path "IIS:\AppPools\$appPool" -Name processModel.identityName -Value 'LAB\WebUser'

# View site bindings
Get-WebsiteBinding -Name 'TestSite'

# View access logs
Get-ChildItem -Path 'C:\WebSite\Logs' -Filter '*.log' | Select-Object -First 5
```

### 2.2 Test access

```powershell
# Test the web site
Visit 'http://localhost'

# Check the event log for access events
Get-WinEvent -LogName 'Application' -FilterHashtable @{ProviderName='Microsoft-IIS/1'} -MaxEvents 5 | Select-Object TimeCreated, Id, Message
```

## Part 3 File servers and DFS

### 3.1 Resolve a namespace to its target

```powershell
# Create a DFS namespace
New-DfsnRoot -TargetPath '\\DC01\DfsRoots\Corporate' -DfsnName 'Corporate'

# Add a DFS namespace namespace
New-DfsnFolder -DfsnRoot '\Corporate' -TargetPath '\\FS01\Reports'

# Resolve a namespace path
Get-DfsnFolderTarget -DfsnRoot '\Corporate' -DfsnFolder 'Reports'
```

### 3.2 Compare share access with actual file use

```powershell
# Check share permissions
Get-SmbSharePermission -ShareName 'Reports'

# Check NTFS permissions
Get-Acl -LiteralPath 'C:\Reports'

# Test access from a client
net use Z: \\FS01.lab.example\Reports /persistent:no
Get-ChildItem -Path 'Z:\'
```

## Part 4 Network Policy Server

### 4.1 Explain a RADIUS decision using its policy, client and reason code

```powershell
# Configure NPS
# This typically involves:
# 1. Installing the NPS role
# 2. Creating a NAS (Network Access Server)
# 3. Creating a policy
# 4. Testing authentication

# Check NPS policies
Get-NpsPolicy | Select-Object Name, Enabled, Priority

# Check RADIUS clients
Get-NpsRadiusClient | Select-Object Name, IPAddress, SharedSecret

# Check RADIUS statistics
Get-NpsRadiusStatistics | Select-Object Timestamp, Requests, Rejections, Acceptances
```

### 4.2 Test RADIUS authentication

```powershell
# This typically involves using the NPS UI or RADIUS test tool
# to send an authentication request and check the decision
```

## Part 5 Other Windows roles

### 5.1 Pilot one role and record its behavior

```powershell
# Choose one role to pilot (e.g., Web Server / IIS)
# Record:
# - Dependencies (what other roles/features are required)
# - Health check (how to verify the role is running)
# - Log location (where events are written)
# - Recovery owner (who is responsible for recovery)
# - Recovery procedure (steps to restore if the role fails)

# Example: Check IIS health
Write-Host "IIS State: $(Get-Website | Where-Object { $_.Name -eq 'Default Web Site' } | Select-Object -ExpandProperty State)"

# Example: Check DHCP health
Write-Host "DHCP State: $(Get-Service DhcpServer | Select-Object -ExpandProperty State)"

# Example: Check DNS health
Write-Host "DNS State: $(Get-Service DNSCache | Select-Object -ExpandProperty State)"
```

## Sources and next steps

- [Windows course map](../../overview/docs/01-course-map.md] · [Windows logging book](../../logging/docs/README.md]
