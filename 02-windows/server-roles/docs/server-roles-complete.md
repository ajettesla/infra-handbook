# Windows Server roles — from a request to a working service

**Chapter 15 — Windows Server roles**

[← 14 Remote management](../../remote-management/docs/remote-management.md) · [Numbered lessons](../../15-server-roles/README.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [16 Diagnostic tools →](../../tools/docs/system-and-performance.md)

> Draft implementation labs · Windows Server 2022/2025 · isolated VMs · live validation pending. Do not install every role on the same server.

## Goal

Priya needs a private web application and remote access to it. The infrastructure team must provide name resolution, authentication, network access, application execution, storage, updates and recovery. Installing an operating system does not provide all of these services. A Windows Server **role** is a supported workload installed into the operating system; a role service is a part of that workload; a feature supports workloads. A running service is a process or service registration, not the same thing as an installed role.

## Prerequisites

Read [services](../../services/docs/services-complete.md), [networking](../../networking/docs/networking.md), [AD DS](../../active-directory/docs/active-directory-complete.md), [authentication](../../authentication/docs/authentication-complete.md), [certificates](../../certificates/docs/certificates-complete.md) and [remote administration](../../remote-management/docs/remote-management.md). Keep DNS and time working. Use unique lab addresses and names, separate administrative and test accounts, console access, backups, and a known rollback plan. A dedicated member VM for each role is preferable.

## Steps

### 1. IIS and the web request path

```mermaid
flowchart LR
    U["Priya's browser"] --> D["DNS"]
    U --> V["VPN gateway / RRAS"]
    V --> N["NPS access decision"]
    N --> A["AD DS / certificate trust"]
    V --> H["IIS HTTP.sys queue"]
    H --> W["Application pool worker"]
    W --> F["SMB or application datastore"]
    H --> L["HTTP and application evidence"]
    N --> S["NPS audit and accounting"]
```

The arrows represent different requests, not a single forwarded authentication message: VPN authorization establishes network access; application authentication and authorization still take place separately. TLS can succeed while HTTP fails. IIS receives HTTP through HTTP.sys and executes application code in a worker process, under an application pool identity. Read [15.02 IIS](iis-implementation.md).

### 2. Network Policy Server and RADIUS

A switch, access point or VPN gateway asks NPS for a network access decision; the end user is not usually the RADIUS client. The gateway implements the decision and may send accounting records. See [15.05 NPS](nps-radius.md) and [15.06 RRAS VPN](rras-vpn.md). Both depend on the earlier networking and certificate lessons.

### 3. Shared data, printing and application workloads

Use [SMB and file services](../../storage/docs/smb-file-services.md), [DFS replication and snapshots](../../storage/docs/vss-dfsr.md) and [iSCSI and deduplication](../../storage/docs/iscsi-dedup.md). DFS Namespaces maps a logical path to targets; DFS Replication synchronizes supported folders. Neither grants access by itself or replaces backup. FSRM manages quotas, screening and reporting. [15.07 Print Services](print-services.md) covers queues, spooler, drivers and network ports.

SQL Server and Exchange are separate server products, not Windows Server roles. Their database and mail authorization and audit systems need their own books; Security 4624 is not proof of a database query or mailbox read.

### 4. Virtualization, availability and deployment

[Hyper-V](hyper-v.md) hosts guest operating systems. [Failover Clustering](failover-clustering.md) transfers ownership of supported workloads. [Network Load Balancing](network-load-balancing.md) distributes network connections but does not move their application state. [WSUS](wsus-update-management.md) manages approval and reporting of updates; [WDS](wds-pxe-deployment.md) supplies supported network bootstrap workflows. [Windows deployment](../../basics/docs/windows-deployment.md) already teaches images, DISM, Sysprep and unattended setup. [RDS deployment](rds-deployment.md) provides managed remote desktop/application sessions, beyond ordinary administrator RDP.

### 5. Hybrid identity

Outside this on-premises course. The separately maintained [optional hybrid identity appendix](../../hybrid-identity/docs/hybrid-identity-complete.md) is not a prerequisite. On-premises federation is covered in [AD FS](../../ad-fs/docs/ad-fs-complete.md).

## Web, file, RADIUS and infrastructure roles

Use the following as a selection guide, not an instruction to install every role.

### 1. Application and directory services

AD DS stores domain accounts, computer identities and policy information; AD LDS stores application directory data in independent instances; AD RMS enforces supported document usage rights. AD CS issues certificates; AD FS issues federation tokens. Read their respective lessons before mixing identities.

### 2. IIS exercises

Follow [site creation, authentication, HTTPS and log tests](iis-implementation.md).

### 3. NPS and RADIUS exercises

Follow [policy matching, EAP-TLS and accounting](nps-radius.md).

### 4. Data access and capacity

Follow [storage files, permissions and quotas](../../storage/docs/storage-complete.md).

### 5. Deployment and availability

Follow the dedicated role projects and [recovery](../../recovery/docs/recovery-complete.md). Test from a separate client; service status is only one layer.

## On-premises role architecture and selection

| Requirement | Role / feature | Native management | Read |
|---|---|---|---|
| Domain logon and LDAP | AD DS | ActiveDirectory, NTDS | [10 AD DS](../../active-directory/docs/active-directory-complete.md) |
| Name and address allocation | DNS, DHCP | DnsServer, DhcpServer | [09 DNS/DHCP](../../networking/docs/dns-dhcp-implementation.md) |
| Certificates, trust | AD CS | certutil, MMC | [12 AD CS](../../certificates/docs/certificates-complete.md) |
| Claims/token issuance | AD FS | ADFS module | [13 AD FS](../../ad-fs/docs/ad-fs-complete.md) |
| Application directory / protected content | AD LDS, AD RMS | instance tools, AD RMS console | [AD LDS](../../active-directory/docs/ad-lds.md), [AD RMS](../../active-directory/docs/ad-rms.md) |
| HTTP requests | IIS | IIS Manager, WebAdministration, appcmd | [15.02](iis-implementation.md) |
| Access decision and routing | NPS, RRAS | NPS, RemoteAccess | [15.05](nps-radius.md), [15.06](rras-vpn.md) |
| Shared files and disks | File Services, DFS, FSRM, iSCSI | SmbShare, DFSN/DFSR, FileServerResourceManager | [08 Storage](../../storage/docs/storage-complete.md) |
| Print queues | Print Services | PrintManagement | [15.07](print-services.md) |
| Update management | WSUS | UpdateServices | [15.08](wsus-update-management.md) |
| Network boot | WDS | WDSUTIL, WDS console | [15.09](wds-pxe-deployment.md) |
| Remote user sessions | RDS | RemoteDesktop | [15.10](rds-deployment.md) |
| Virtual guests | Hyper-V | Hyper-V module | [15.03](hyper-v.md) |
| Resource availability | Failover Clustering | FailoverClusters | [15.04](failover-clustering.md) |
| Connection distribution | NLB | NetworkLoadBalancingClusters | [15.11](network-load-balancing.md) |
| Backup and restore | Windows Server Backup | wbadmin | [22 Recovery](../../recovery/docs/recovery-complete.md) |

## Verify

For each role identify: installed feature → running service → listening endpoint (if applicable) → correct policy and identity → actual client result → logs at source → collected evidence → recovery test. A role can be installed and running yet not usable.

## Troubleshooting

| Symptom | First boundary to inspect |
|---|---|
| Client cannot resolve service name | DNS record, suffix, resolver |
| Port cannot be reached | Listener, route, firewall, TLS if connection succeeds |
| Authenticated but denied | Role policy, token, ACL and application authorization |
| Service healthy but client fails | End-to-end request; dependencies and application-level result |
| Missing event | Role channel/setting, audit subcategory, retention, collection checkpoint |

Read [15.01 role operations](roles-operations.md) next, and finish with [15.12 role auditing](role-audit-operations.md).

## References

[Server Manager](https://learn.microsoft.com/en-us/windows-server/administration/server-manager/server-manager) · [Microsoft Windows Server documentation](https://learn.microsoft.com/en-us/windows-server/)
