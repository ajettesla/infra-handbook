# Web, file, RADIUS and infrastructure roles

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Follow the request and identity across IIS, RADIUS, file services and a hybrid directory. Distinguish authentication from authorization and a successful console assignment from an actual installation.

## Prerequisites

- One Windows member server or workstation with access to the relevant role services.
- [Windows lab overview](../../overview/docs/00-index.md) and [Additional server roles and cloud identity](18-server-roles.md).
- [IIS access logs and request tracing](../../logging/docs/README.md#622-iis-access-logs-and-request-tracing).

## Steps

Use the server installation exercises first. Read state on the host running the relevant role. A client can authenticate successfully yet fail at a later application, storage or network decision.

### 1. Application and directory services

| Tool or role | When to use it | Verify |
|---|---|---|
| AD DS, AD Administrative Center, Users and Computers | Domain identities, users, groups, object restore and policy scope | Check the actual DC and object GUID. AD PowerShell and Administrative Center depend on ADWS |
| Sites and Services, Domains and Trusts | Subnets, connections, trusts and UPN suffix routing | Compare locator output, site and trust direction |
| AD LDS [Lightweight Directory Services] | Application LDAP directory with its own instance, ports and naming contexts | Connect `ldp.exe` to the configured port and read RootDSE. An LDS instance cannot join workstations to a domain |
| ADSI Edit | Low-level view of the chosen directory partition | Inspect only. Confirm DN and partition in supported role tools before changing anything |
| AD RMS [Rights Management Services] | Existing deployments that apply usage rights to protected content | Check licensing service, certificate validity and access with an approved document. Distinguish file read permission from document usage rights |
| AD CS and AD FS | Certificate lifecycle or federation | Inspect [issuance](../../certificates/docs/13-issuance-and-mapping.md) or [application trust](../../ad-fs/docs/14-protocols-and-operations.md) on the appropriate server |

### 2. IIS exercises

1. On WEB01 compare the host binding, SNI [TLS server name selection], certificate, virtual directory and physical path. A virtual directory maps a URL to content and may have separate access credentials. An application pool isolates worker processes (w3wp.exe). Check the actual anonymous identity and pool identity before granting folder access.

2. In IIS Manager compare Authentication, Request Filtering and effective configuration for the lab site. Anonymous access, Windows authentication, Basic over protected TLS and client certificate mapping request different credentials. Disable features without a business need. Review inherited applicationHost.config and site web.config, installed URL Rewrite rules and WebDAV authoring rights when applicable.

3. Request one static file, then a missing page. Check HTTPERR for early HTTP.sys rejection, W3C for site response and [failed request traces](../../logging/docs/README.md#622-iis-access-logs-and-request-tracing) for the module. Investigate unexpected worker child processes against application release records, account, path and timestamp. An HTTP status alone says little about process execution.

### 3. NPS and RADIUS exercises

4. On NPS verify **RADIUS Clients** against the source address of the switch, access point or VPN concentrator. Check **Connection Request Policies** first for local handling versus forwarding, then ordered **Network Policies** for conditions, constraints and access decisions. Authentication verifies identity. Authorization evaluates access. Accounting tracks usage.

5. PEAP protects an inner authentication exchange with an outer TLS tunnel. EAP-TLS uses client and server certificates. Validate server name, trusted issuer and client eligibility. Review 6272/6273 and reason codes, then accounting session ID and assigned address. Compare a permitted test user with a nonmember. A RADIUS acceptance followed by no address calls for VLAN and DHCP checks.

### 4. Data access and capacity

A share ending in a dollar sign is hidden from ordinary browsing. It still needs proper access rules. Administrative shares have separate management purposes. Access-Based Enumeration hides objects the user cannot access when browsing. It does not grant or remove the underlying rights.

```powershell
# Inspect share configuration
Get-SmbShare -Name Reports | Select-Object Name, Path, FolderEnumerationMode
Get-SmbShareAccess -Name Reports
Get-Acl -LiteralPath (Get-SmbShare -Name Reports).Path | Format-List Owner, AccessToString

# Check DFS and FSRM features
Get-WindowsFeature FS-DFS-Namespace, FS-DFS-Replication, FS-Resource-Manager
```

In DFS Management create a test domain namespace only with delegated rights. Add a folder target for the existing lab share. Compare opening the namespace path with the direct server share. A namespace supplies referrals [actual target paths]. DFS Replication copies data between separately configured members. Adding a second target alone cannot distribute files. Compare `Get-DfsnFolderTarget`, an approved marker file on each member, DFS Replication events and backlog. Avoid simultaneous edits to a shared test file.

In File Server Resource Manager use a new empty test folder. Create a **soft** quota with a small threshold and event notification. Add a passive screen for a harmless lab file extension. Write a small test file and inspect usage, report and notification. A hard quota denies writes at its limit. An active screen denies matching names. Classification can label files for reporting or management tasks. Remove pilot rules before deleting your test data. Use [file access audits](../../logging/docs/README.md#615-ntfs-files-and-network-shares) and compare the share check with the actual file operation.

| Storage feature | Failure boundary | Verify on a disposable lab |
|---|---|---|
| Storage Spaces | Local disk pool and virtual disks | [Local disk and pool exercise](../../storage/docs/06-storage-and-shares.md), `Get-StoragePool`, `Get-VirtualDisk` |
| Storage Spaces Direct | Clustered storage built from eligible local devices | Check hardware support, cluster health and repair backlog before maintenance |
| Storage Replica | Block replication across volumes, synchronous or asynchronous | Review partnerships, latency, log volumes and last known healthy destination. Replication can carry deletions |
| VSS, EFS and BitLocker | Point-in-time copies, file encryption and volume protection respectively | Verify writers, recovery credentials and an independent restore |

### 5. Deployment and availability

| Role | Selection and check |
|---|---|
| WSUS and Windows Update | WSUS is deprecated [no further feature development] and still exists in supported deployments. Check upstream sync, group approval, client policy, installed result and reboot |
| WDS and ADK | Distinguish PXE network boot from the supported deployment image and setup workflow. Check Windows version limitations on boot.wim. Use supported Windows PE and Deployment Tools |
| Configuration Manager and Intune | Check assignment, enrollment, co-management workload owner, policy result and actual device state. A successful console assignment does not prove installation |
| RDS | Session Host runs desktops, Broker directs sessions, RD Gateway mediates outside access, licensing manages applicable client rights. Ordinary administrative RDP is a separate use |
| Hyper-V, Network Load Balancing, Failover Clustering | VM host, distribution of client traffic, or ownership of a clustered resource. Compare VM state, application transaction and resource owner. Verify guest support before attempting nested virtualization under KVM |
| IPAM, Print Server, Windows Admin Center | Address management inventory, shared queues and management gateway respectively. Confirm real lease owner, print result or managed-node identity |
| Windows containers | Check compatible host/image versions, process or Hyper-V isolation, service account, mounted data and host events. Container lifetime can be shorter than collection delay |
| Windows Server Backup | Check scheduled jobs and recover data to a separate target. See [restore drills](../../recovery/docs/01-restore-drills.md) |
| Exchange and SQL Server | Separate transport and mailbox access from database and OS actions. Follow [product audit paths](../../logging/docs/README.md#61-choose-a-service-and-check-its-channels) |

## Verify

- The host binding, certificate, virtual directory and physical path match for the lab site.
- Anonymous identity and application pool identity are checked before granting folder access.
- A static file request and a missing page produce different HTTPERR and W3C records.
- NPS RADIUS client, connection request policy and network policy are verified in order.
- Share access rules and file ACLs are compared for the same user.
- DFS namespace referrals and replication targets are consistent.
- FSRM quota and screen rules are removed after testing.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| IIS returns 401.1 or 401.3 | Anonymous identity lacks NTFS permission, or authentication method mismatch | Compare application pool identity with folder ACL, check Authentication settings |
| IIS returns 500.19 or 500.21 | web.config error or missing handler | Check HTTPERR, effective configuration, and installed modules |
| RADIUS accepts but no IP assigned | VLAN, DHCP, or policy condition not met | Compare 6272 with accounting session, check VLAN assignment and DHCP scope |
| DFS referral fails | Target offline, replication backlog, or namespace not published | Check `Get-DfsnFolderTarget`, replication state, and namespace publication |
| FSRM quota not enforced | Soft quota vs hard quota, or screen is passive | Compare quota type, screen action, and test with a write that exceeds the limit |
| Console assignment shows success but device not updated | Co-management workload owner, policy delay, or device offline | Check enrollment state, policy result, and device connectivity |

## References

- [Application pool identities](https://learn.microsoft.com/en-us/iis/manage/configuring-security/application-pool-identities) · Microsoft
- [DFS Namespaces](https://learn.microsoft.com/en-us/windows-server/storage/dfs-namespaces/dfs-overview) · Microsoft
- [DFS Replication](https://learn.microsoft.com/en-us/windows-server/storage/dfs-replication/dfs-replication-overview) · Microsoft
- [File Server Resource Manager](https://learn.microsoft.com/en-us/windows-server/storage/fsrm/fsrm-overview) · Microsoft
- [802.1X deployment](https://learn.microsoft.com/en-us/windows-server/networking/core-network-guide/cncg/wireless/a-deploy-8021X-wireless-access) · Microsoft
- [Network policies](https://learn.microsoft.com/en-us/windows-server/networking/technologies/nps/nps-np-overview) · Microsoft
- [Deprecated server features](https://learn.microsoft.com/en-us/windows-server/get-started/removed-deprecated-features-windows-server) · Microsoft
- [WDS boot support](https://learn.microsoft.com/en-us/windows/deployment/wds-boot-support) · Microsoft
- [Storage Spaces Direct](https://learn.microsoft.com/en-us/windows-server/storage/storage-spaces/storage-spaces-direct-overview) · Microsoft
- Continue with [Investigation workbook](../../labs/docs/19-investigation-workbook.md).
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging book](../../logging/docs/README.md)