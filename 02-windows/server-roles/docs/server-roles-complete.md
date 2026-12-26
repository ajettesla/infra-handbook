# Additional server roles and cloud identity

**Chapter 15 — Windows Server roles**

[← 14 Remote management](../../remote-management/docs/remote-management.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [16 Diagnostic tools →](../../tools/docs/system-and-performance.md)

**Further study:** [Role operations](roles-operations.md) · [IIS application pools and authentication](iis-implementation.md) · [Hyper-V virtual machine implementation](hyper-v.md) · [Failover Clustering and quorum](failover-clustering.md). See the course map for prerequisites; complete the main path first if these labs require later chapters.

[Service roles](#web-file-radius-and-infrastructure-roles) · [Hybrid identity](../../hybrid-identity/docs/hybrid-identity-complete.md)

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Follow the request and identity across IIS, RADIUS, file services and a hybrid directory.

## Prerequisites

- Only the roles selected for the exercise. Cloud identity tests need an authorized tenant.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Host protection and recovery](../../security/docs/security-complete.md).

## Steps

These extensions use additional machines, applications or subscriptions. The basic directory lab works without them. For each extension identify the service receiving the request, the identity it uses downstream and the evidence that proves an outcome.

### 1. IIS and the web request path

DNS resolves a name. TCP reaches the listener. HTTPS negotiates TLS before a normal HTTP request. HTTP.sys [Windows kernel HTTP service] accepts and queues requests. IIS bindings select the site by address, port and host name, with SNI [TLS server name indication] useful when sites share an HTTPS address. Windows Process Activation Service manages application pools. A worker process `w3wp.exe` handles the application's work. Two pools can run different identities even on the same site.

**Private static site exercise on APP01**

1. Install `Install-WindowsFeature Web-Server -IncludeManagementTools` on a member. In IIS Manager create a separate application pool LabWeb using ApplicationPoolIdentity. A virtual account `IIS AppPool\LabWeb` can receive file permissions.
2. Create `C:\LabWeb` with a text-only `index.html` containing LAB-WEB-042. Grant Read & execute to the pool identity. In Sites → Add Website choose the new pool, folder and a private binding such as APP01's lab IP on port 8080. Restrict the firewall to CL01 for this port. Assign anonymous access to the application pool identity for this public-in-lab static test. An anonymous site can otherwise read using IUSR.
3. In site Logging select W3C → Select Fields. Include date, time, client IP, username, server host, method, URI stem, status, substatus, Win32 status, user agent and time taken. Query strings can contain secrets. Avoid collecting them without a need. Apply and note site ID and log path.
4. From CL01 request `http://APP01.lab.example:8080/index.html` and one nonexistent file. Compare 200 and 404 after log buffering. Read the `#Fields` line under `%SystemDrive%\inetpub\logs\LogFiles\W3SVC<id>`. W3C log times normally use UTC. A dash can mean no authenticated username.
5. For HTTPS install a suitable server certificate, create the HTTPS binding, verify the exact host name on CL01 and retire the unneeded test binding. Install Windows Authentication as a role service only for an intended access-controlled exercise. Enable it and disable Anonymous for that test path only after configuring permissions and TLS. Compare negotiated Windows identity with the worker account and the identity reaching a downstream share.

A 401 challenge can be part of a normal integrated exchange. Check subsequent success. For errors before IIS processing inspect `%SystemRoot%\System32\LogFiles\HTTPERR` and System Schannel records. For a slow request add the Tracing role service, enable Failed Request Tracing on the test site and scope a rule to a narrow status or duration. Stop after reproduction. Traces can expose headers. A static IIS page does not automatically implement SAML. The [AD FS](../../ad-fs/docs/ad-fs-complete.md) exercise requires an application that actually validates tokens.

### 2. Network Policy Server and RADIUS

An access point, switch or VPN gateway is the **RADIUS client**. The user device is the supplicant [endpoint asking for network access]. NPS receives the gateway's RADIUS request. A connection request policy decides whether to process locally or forward it. A network policy matches conditions and evaluates constraints before granting access. Separate accounting can report session start, stop and duration.

1. On a domain member install Network Policy and Access Services → Network Policy Server, open `nps.msc` and register in AD when directory authorization is required.
2. Under RADIUS Clients add the **gateway's** correct source address. Configure a unique protected shared secret at both ends. Limit typical UDP 1812 authentication and 1813 accounting to authorized peers.
3. Create a dedicated AD test group. Add a narrowly matched connection request policy and a network policy for the test gateway and group. Review rule order. In EAP-TLS [certificate-based network authentication] configure trusted server names, issuer trust, server and client certificate purposes and revocation access. Never turn off client validation of the server certificate.
4. Enable Logon/Logoff → Audit Network Policy Server, Success and Failure. Verify `auditpol /get /subcategory:"Network Policy Server"`. In NPS → Accounting configure a protected file or supported database, fields and rollover. Check what happens if accounting storage fills.
5. Using an authorized lab router or access point, compare a permitted user with a separate nonmember. Inspect Security 6272 accepted and 6273 denied. Compare Reason Code, Network Policy Name, Authentication Type, Calling Station Identifier and Client Friendly Name. Absence on NPS can mean a routing, shared-secret or upstream issue. A successful NPS decision alone cannot prove the client received an IP address.

RRAS [Routing and Remote Access Service] provides routing and VPN options such as IKEv2 and SSTP. A VPN involves an outer tunnel, identity policy, assigned address, internal routes and DNS. Check each separately through client RasClient, server RemoteAccess, NPS and DHCP or static address pool evidence. A successful tunnel with a failed private DNS lookup is a different problem from denied authentication.

### 3. Shared data, printing and application workloads

**DFS Namespaces** publishes paths such as `\\lab.example\Shared\Reports` that refer clients to a real share. Install DFS Namespaces management tools, create a domain-based namespace in DFS Management, then add a folder target pointing at `\\FS01\Reports`. Compare the logical path and actual SMB connection. A second target must contain the expected data and permissions. **DFS Replication** synchronizes supported folder data on a schedule. It is a separate service with staging space, conflict handling and backlog. It cannot provide transactional database replication or a backup against propagated deletion.

**FSRM** [File Server Resource Manager] can set folder quotas, screen file types and report usage. On a test share create a small soft quota and inspect notifications before imposing a hard limit. A file-screen extension rule does not inspect all file contents. Compare FSRM reports with actual 4663 and share events.

**Printing** uses a queue, spooler, driver and device port. A client can submit successfully while output is blocked at a server or device. On the host managing the queue enable PrintService/Operational, print a harmless test page and compare queue, owner and document in 307 where available. Keep spooler services off sensitive roles where unused through approved policy. Restrict driver installation and protect document names.

**SQL Server** separates server logins from database users and roles. A Windows service identity running the engine is different from a user connecting through integrated authentication. SQL Server Audit needs an audit target and an enabled server or database audit specification. Use a test database and a permitted SELECT to verify coverage. Windows 4624 alone cannot identify a table read. **Exchange** likewise requires mailbox and administrative audit sources to reconstruct mail activity. Distinguish a transport log proving delivery from a mailbox audit indicating a user operation. These products require their own supported installations.

### 4. Virtualization, availability and deployment

Hyper-V is Microsoft's hypervisor [software running isolated virtual machines]. A virtual switch connects guest network adapters. External switches reach a physical network, internal connects host and guests, private connects guests on that host. Generation 2 uses UEFI. VHDX holds a virtual disk. Checkpoints can depend on a chain of differencing disks. Never manually delete one to reclaim capacity. On an Ubuntu KVM laptop, existing KVM guests are enough. A Hyper-V lab inside a VM needs nested virtualization support and separate capacity.

Failover Clustering coordinates resources across nodes. Quorum [votes required to keep the cluster operating] reduces the risk of two disconnected sides claiming the same service. A witness can add a deciding vote. Validate supported hardware and run cluster validation before creating a lab cluster. Inspect FailoverClustering events and the owner node after a planned move. Load balancing distributes requests. Replication copies data. Backup retains recoverable history. None automatically supplies the other guarantees.

For repeatable provisioning, keep a patched, generalized pre-domain image, deploy a new guest with unique identity, then join and apply role configuration. Windows ADK provides deployment tools. Windows PE is a lightweight installation or recovery environment. DISM manages offline images and optional features. PXE [booting from network] relies on DHCP and a deployment server. WDS support depends on installation workflow and target version. Verify the supported deployment path for current Windows releases. For printer, update and software deployment, compare Configuration Manager and Intune reporting with actual client installation logs. A successful assignment is earlier than an installed application.

### 5. Hybrid identity

An Entra tenant is a cloud identity boundary. Synchronization copies selected identity data. Authentication can still occur through a different system. A synchronized user may have a cloud sign-in during a local outage depending on the chosen architecture.

| Design | Where the password decision occurs | Evidence |
|---|---|---|
| Password hash synchronization | Cloud identity service validates using a derived synchronized representation | Entra sign-in, sync health and last password synchronization |
| Pass-through authentication | On-premises agents validate against AD for applicable sign-ins | Entra sign-in, agent availability and DC validation records |
| Federation | AD FS or another identity provider validates and issues a token | Federation service, proxy, AD and application's own acceptance |
| Cloud-only account | Cloud identity system | Entra sign-in, authentication methods and access policies |

Entra Connect Sync and Cloud Sync have different prerequisites and feature support. Start with a test tenant and scoped OU. Review matching identifiers, duplicate UPNs, attribute flow, accidental deletion protection and a staging or pilot plan before synchronization. Check provisioning logs independently of sign-in logs. An existing on-premises password event cannot establish that cloud synchronization succeeded.

Registration associates a device with a work account. Entra join establishes cloud organization membership. Hybrid join involves traditional domain membership plus cloud device identity. On a client run `dsregcmd.exe /status` in the relevant user context. Compare DomainJoined, AzureAdJoined and user state. Redact tenant, device and user identifiers before sharing output.

An app registration defines an application. A service principal is its local representation within a tenant. A managed identity supports cloud workloads with platform-managed credentials. Delegated permissions involve a user. Application permissions allow the application to act in its own identity. Check consent and role assignments separately from authentication. Compare interactive user, noninteractive user, service principal and managed identity sign-ins. Entra audit events describe directory changes. Azure Activity describes management operations on cloud resources. Microsoft 365 workload auditing addresses actions such as mailbox and file use.

AD LDS provides application directory instances without a full domain. AD RMS protects supported content through usage rights. Neither replaces AD DS for joining computers. For broad hybrid monitoring also distinguish Defender for Identity's directory evidence from Defender for Endpoint's process and device evidence. Availability, retention, licensing and exact fields depend on the tenant.

## Verify

Compare an application result with the corresponding service event, request identifier and user context.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| HTTP failure has no IIS access row | Failure occurred before the worker handled it | Inspect HTTPERR and Schannel with the same timestamp. |
| No NPS decision | The request never reached the selected server | Check RADIUS client address, shared secret and route. |

## References

- Related lesson: [Investigation workbook](../../labs/docs/labs-complete.md).
- [Configure Logging in IIS](https://learn.microsoft.com/en-us/iis/manage/provisioning-and-managing-iis/configure-logging-in-iis) · Microsoft
- [DFS Namespaces overview in Windows Server](https://learn.microsoft.com/en-us/windows-server/storage/dfs-namespaces/dfs-overview) · Microsoft
- [Failover Clustering](https://learn.microsoft.com/en-us/windows-server/failover-clustering/failover-clustering-overview) · Microsoft
- [Build more resilient hybrid authentication in Microsoft Entra ID - Microsoft Entra](https://learn.microsoft.com/en-us/entra/architecture/resilience-in-hybrid) · Microsoft
- [Sign-in logs in Microsoft Entra ID - Microsoft Entra ID](https://learn.microsoft.com/en-us/azure/active-directory/reports-monitoring/concept-sign-ins) · Microsoft
- [Guidance for troubleshooting Network Policy Server - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/troubleshoot-network-policy-server) · Microsoft
- [Step 1. Determine your cloud identity model - Microsoft 365 Enterprise](https://learn.microsoft.com/en-us/microsoft-365/enterprise/deploy-identity-solution-identity-model) · Microsoft
- [Guidance for troubleshooting printing issues - Windows Server](https://learn.microsoft.com/en-us/troubleshoot/windows-server/printing/troubleshoot-printer-guidance) · Microsoft
- [Tracing tracing](https://learn.microsoft.com/en-us/iis/configuration/system.webserver/tracing/) · Microsoft
- [File Server Resource Manager (FSRM) overview](https://learn.microsoft.com/en-us/windows-server/storage/fsrm/fsrm-overview) · Microsoft
- [Create a server audit & database audit specification - SQL Server](https://learn.microsoft.com/en-us/sql/relational-databases/security/auditing/create-a-server-audit-and-database-audit-specification?view=sql-server-ver17) · Microsoft
- [Distributed File System (DFS) Replication](https://learn.microsoft.com/en-us/windows-server/storage/dfs-replication/dfs-replication-overview) · Microsoft
- [Remote Access](https://learn.microsoft.com/en-us/windows-server/remote/remote-access/remote-access) · Microsoft
- [Plan for Hyper-V networking in Windows Server](https://learn.microsoft.com/en-us/windows-server/virtualization/hyper-v/plan/plan-hyper-v-networking-in-windows-server) · Microsoft
- [What Is Active Directory Lightweight Directory Services](https://learn.microsoft.com/en-us/previous-versions/windows/desktop/adam/what-is-active-directory-lightweight-directory-services) · Microsoft archive
- [Troubleshoot devices by using the dsregcmd command - Microsoft Entra ID](https://learn.microsoft.com/en-us/entra/identity/devices/troubleshoot-device-dsregcmd) · Microsoft
- [Windows Deployment Services (WDS) boot.wim support](https://learn.microsoft.com/en-us/windows/deployment/wds-boot-support) · Microsoft
- [Configure RADIUS Clients](https://learn.microsoft.com/en-us/windows-server/networking/technologies/nps/nps-radius-clients-configure) · Microsoft
- [Apps & service principals in Microsoft Entra ID - Microsoft identity platform](https://learn.microsoft.com/en-us/entra/identity-platform/app-objects-and-service-principals) · Microsoft
# Web, file, RADIUS and infrastructure roles

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Follow the request and identity across IIS, RADIUS, file services and a hybrid directory. Distinguish authentication from authorization and a successful console assignment from an actual installation.

## Prerequisites

- One Windows member server or workstation with access to the relevant role services.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Additional server roles and cloud identity](#additional-server-roles-and-cloud-identity).
- [IIS access logs and request tracing](../../logging/docs/logging.md#622-iis-access-logs-and-request-tracing).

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
| AD CS and AD FS | Certificate lifecycle or federation | Inspect [issuance](../../certificates/docs/certificates-complete.md#follow-one-certificate-from-request-to-authentication) or [application trust](../../ad-fs/docs/ad-fs-complete.md) on the appropriate server |

### 2. IIS exercises

1. On WEB01 compare the host binding, SNI [TLS server name selection], certificate, virtual directory and physical path. A virtual directory maps a URL to content and may have separate access credentials. An application pool isolates worker processes (w3wp.exe). Check the actual anonymous identity and pool identity before granting folder access.

2. In IIS Manager compare Authentication, Request Filtering and effective configuration for the lab site. Anonymous access, Windows authentication, Basic over protected TLS and client certificate mapping request different credentials. Disable features without a business need. Review inherited applicationHost.config and site web.config, installed URL Rewrite rules and WebDAV authoring rights when applicable.

3. Request one static file, then a missing page. Check HTTPERR for early HTTP.sys rejection, W3C for site response and [failed request traces](../../logging/docs/logging.md#622-iis-access-logs-and-request-tracing) for the module. Investigate unexpected worker child processes against application release records, account, path and timestamp. An HTTP status alone says little about process execution.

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

In File Server Resource Manager use a new empty test folder. Create a **soft** quota with a small threshold and event notification. Add a passive screen for a harmless lab file extension. Write a small test file and inspect usage, report and notification. A hard quota denies writes at its limit. An active screen denies matching names. Classification can label files for reporting or management tasks. Remove pilot rules before deleting your test data. Use [file access audits](../../logging/docs/logging.md#615-ntfs-files-and-network-shares) and compare the share check with the actual file operation.

| Storage feature | Failure boundary | Verify on a disposable lab |
|---|---|---|
| Storage Spaces | Local disk pool and virtual disks | [Local disk and pool exercise](../../storage/docs/storage-complete.md), `Get-StoragePool`, `Get-VirtualDisk` |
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
| Windows Server Backup | Check scheduled jobs and recover data to a separate target. See [restore drills](../../recovery/docs/recovery-complete.md) |
| Exchange and SQL Server | Separate transport and mailbox access from database and OS actions. Follow [product audit paths](../../logging/docs/logging.md#61-choose-a-service-and-check-its-channels) |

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
- Related lesson: [Investigation workbook](../../labs/docs/labs-complete.md).
- [Windows course map](../../overview/docs/overview-complete.md#windows-course-map) · [Windows logging book](../../logging/docs/logging.md)

---

## On-premises role architecture and selection

**Choose a role by workload responsibility.**

```mermaid
flowchart TD
    A{"What must the server provide?"}
    A -->|Directory or policy| B["AD DS and DNS"]
    A -->|Certificates| C["AD CS"]
    A -->|Web application| D["IIS"]
    A -->|Network access decisions| E["NPS"]
    A -->|File and storage services| F["SMB, DFS or iSCSI"]
    A -->|Guest compute| G["Hyper-V"]
    A -->|Workload availability| H["Failover Clustering"]
    B --> I["Validate dependencies, permissions and workload"]
    C --> I
    D --> I
    E --> I
    F --> I
    G --> I
    H --> I
```

Use this role map before installing anything. Cloud topics earlier are optional and out of scope for the on-premises path. A role is a Windows Server capability installed with features and dependencies; a management tool can be installed remotely without hosting the workload. Role installation is not proof of correct configuration.

| Role | Owner and runtime | Data and configuration | Native management |
|---|---|---|---|
| IIS | WAS, W3SVC, worker processes w3wp.exe | applicationHost.config, site web.config, content, W3C logs | inetmgr, WebAdministration, appcmd |
| NPS | IAS service, RADIUS policy | policies, client shared-secret configuration, accounting | nps.msc, NPS tools |
| File/DFS/FSRM | LanmanServer and role services | share and file permissions, namespaces, quotas | Server Manager, dfsconsole, fsrm |
| AD LDS | Named directory instance | separate directory database, configurable LDAP ports | ldp.exe, ADSI Edit with explicit naming context |
| Hyper-V | Hypervisor, VMMS and VM workers | VM config, VHDX, switches, checkpoints | Hyper-V Manager, Hyper-V module |
| Failover Clustering | Cluster service and resource groups | cluster database, nodes, quorum, shared/replicated storage | Failover Cluster Manager, FailoverClusters |
| Print | Spooler | queue, driver packages, port and job data | printmanagement.msc, PrintManagement |
| WSUS | WSUS services/IIS/database | update metadata, content, approvals, client reporting | WSUS console, UpdateServices |
| WDS | deployment service/PXE | boot images and deployment data | WDS console, WDS utilities |

Choose the dedicated [role operations chapters](roles-operations.md) for IIS, NPS, AD LDS, Hyper-V, clustering, printing and update/deployment procedures. When a role is not needed, leave it absent. For each installed role record host, service, network path, data directory, configured identity, audit settings and backup unit.

```powershell
Get-WindowsFeature | Where-Object Installed | Select-Object Name,DisplayName
Get-Command -Module ServerManager
Get-Service | Where-Object Status -eq Running | Sort-Object Name
```
