# Additional server roles and cloud identity

[Service roles](19-service-boundaries.md) · [Hybrid identity](../../hybrid-identity/docs/01-signin-and-cloud-logs.md)

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Follow the request and identity across IIS, RADIUS, file services and a hybrid directory.

## Prerequisites

- Only the roles selected for the exercise. Cloud identity tests need an authorized tenant.
- [Windows lab overview](../../overview/docs/00-index.md) and [Host protection and recovery](../../security/docs/17-protection-and-recovery.md).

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

A 401 challenge can be part of a normal integrated exchange. Check subsequent success. For errors before IIS processing inspect `%SystemRoot%\System32\LogFiles\HTTPERR` and System Schannel records. For a slow request add the Tracing role service, enable Failed Request Tracing on the test site and scope a rule to a narrow status or duration. Stop after reproduction. Traces can expose headers. A static IIS page does not automatically implement SAML. The [AD FS](../../ad-fs/docs/13-ad-fs.md) exercise requires an application that actually validates tokens.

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

- Continue with [Investigation workbook](../../labs/docs/19-investigation-workbook.md).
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
