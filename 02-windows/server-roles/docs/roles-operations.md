# Windows Server roles — application, infrastructure and availability operations

**Chapter 15 · Further study 15.01 — Windows Server roles**

[Main lesson](server-roles-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [Next further study →](iis-implementation.md)

> Draft; Windows Server 2022/2025 on isolated VMs. These are separate role labs, not instructions to install every role together. Live Windows lab pending. Existing domain lab lab.example, DC01, FS01, CA01, ADFS01, APP01. Use additional role VMs and distinct addresses when required. Read [server roles overview](server-roles-complete.md).

## 1. Server Manager, role dependencies and remote tools

Windows Server has roles (workloads), role services (subcomponents) and features (supporting capabilities). Server Manager and Install-WindowsFeature manage Server capabilities; Windows client optional features and RSAT use separate DISM/Capability mechanisms. Install only required role, review dependencies and reboot state. Avoid co-hosting sensitive roles with unrelated workloads.

```powershell
Get-WindowsFeature | Where-Object Installed
Get-WindowsFeature Web-Server,NPAS,ADLDS,Hyper-V,Failover-Clustering,Print-Services,UpdateServices,WDS,ADRMS
Get-Help Install-WindowsFeature -Full
```

Feature availability varies by build/edition; check current role docs and Server Core compatibility. Server Manager > Add Roles and Features > Role-based installation > correct local/remote server > required role services > confirmation. PowerShell equivalent Install-WindowsFeature -Name exact-feature -IncludeManagementTools only on designated lab VM; check result Success/RestartNeeded and role-specific configuration. Installation does not start all workloads or secure them. To undo, remove only the lab role after data/backup/dependency review and confirm no needed service exists.

## 2. IIS — web request, application process and authentication

**Web request, process identity and separate evidence.**

```mermaid
flowchart TD
    A["HTTP client"] --> B["DNS, TCP and TLS"]
    B --> C["HTTP.sys listener and site binding"]
    C --> Q["Request queue for application pool"]
    W["WAS manages worker lifetime"] -.-> P["w3wp process"]
    Q --> P
    P --> T["Authentication module and security context"]
    T --> R["Application, file or database authorization"]
    R --> H["HTTP response"]
    P --> L["W3C and provider/application logs"]
```

IIS uses Windows Process Activation Service (WAS) and World Wide Web Publishing Service (W3SVC). Sites map host name/IP/port/protocol bindings to applications and virtual directories; app pool provides process isolation and identity. Configuration hierarchy includes server applicationHost.config under %windir%\System32\inetsrv\config and web.config in eligible content/config directories. Delegation determines which settings can be overridden. An app pool virtual identity IIS AppPool\PoolName can be ACLed locally; network identity often computer account for application pool identity. Windows authentication uses Negotiate/Kerberos/NTLM as configured, Anonymous may use IUSR or app pool identity depending on setting, Basic sends credentials protected only with TLS and approved policy, certificate and app-level auth are separate. Do not enable all auth providers.

### Dedicated static-site lab

On APP01 (member server, no existing site conflict), Server Manager > Add Roles > Web Server (IIS) > selected static content, HTTP logging, management tools. In PowerShell, inspect feature before optionally installing Web-Server -IncludeManagementTools. Use IIS Manager > Application Pools > Add Application Pool with unique name, no managed code for static content; Sites > Add Website unique site name and new private content folder, non-conflicting TCP port (e.g. 8081), bind loopback for local test. Create simple index.html without sensitive content; grant read to intended app pool identity, maintain admin/system access. No external firewall opening required for loopback. Review authentication (Anonymous for this isolated static sample only), start site, open localhost using binding. Then check access log, worker process and HTTP response. Remove only created site/pool/content and no default sites. For remote domain example follow approved TLS certificate and scoped firewall plan; don't use HTTP basic auth.

```powershell
Import-Module WebAdministration
Get-Website | Select Name,State,PhysicalPath,Bindings
Get-WebAppPoolState -Name 'DefaultAppPool' # if present
Get-WebBinding
Get-Service W3SVC,WAS
Get-Process w3wp -ErrorAction SilentlyContinue
& "$env:windir\System32\inetsrv\appcmd.exe" list wp
```

Inspect selected site > Logging: W3C format, fields, rollover time/size and actual directory. W3C sc-status, sc-substatus, sc-win32-status and time-taken answer different layers. HTTP.sys errors may appear in HTTPERR logs, before IIS application handling; Failed Request Tracing (FREB) requires installed role service/config and can contain sensitive data. Test expected 200, known nonexistent path 404, and separate allowed Windows auth experiment on designated app. 401 is authentication challenge/failure, 403 access denied by policy, 500 server/application failure; inspect substatus rather than assuming exact cause. Do not overwrite another site's binding or certificate. See [AD FS](../../ad-fs/docs/ad-fs-complete.md) for federation and [log lifecycle](../../logging/docs/log-lifecycle.md) for W3C rotation.

## 3. NPS / RADIUS — network access decisions

**Network access decision through a RADIUS policy server.**

```mermaid
sequenceDiagram
    participant C as Network supplicant
    participant N as Network access device
    participant P as NPS RADIUS server
    participant D as AD DS or configured identity source
    C->>N: Request network authentication
    N->>P: RADIUS Access-Request
    P->>D: Validate identity and group as applicable
    D-->>P: Result
    P->>P: Evaluate connection and network policy
    alt Authorized
        P-->>N: Access-Accept with applicable attributes
        N-->>C: Permit configured network access
    else Not authorized
        P-->>N: Access-Reject
        N-->>C: Deny access
    end
    N->>P: Accounting records if configured
```

802.1X client/supplicant connects to authenticator (switch, access point or VPN server). Authenticator sends RADIUS Access-Request to NPS acting as authentication/authorization/accounting server. NPS checks configured RADIUS client/shared secret, connection request policy, network policy (order, conditions, constraints, auth methods), AD group/user state and possibly certificates/EAP. Access-Accept/Reject/Challenge is returned to the authenticator, which enforces access; accounting records describe usage separately. Common ports UDP 1812 auth and 1813 accounting, old 1645/1646 only if agreed. Do not expose RADIUS broadly or send real shared secrets in command lines.

### Lab preparation

Use separate NPS member and compatible authorized lab authenticator (not a production switch/AP). Install NPAS only there and open nps.msc. Register NPS in AD only as required and with approval, add the lab RADIUS client using exact source IP and distinct strong protected shared secret, configure connection request policy and narrowly scoped network policy for lab group. Use supported secure EAP methods, validate CA and server name; do not lower TLS or EAP validation for a quick test. Keep separate accept and denied lab identities. Enable accounting according to documented policy; check actual file path/format and Security Audit Network Policy Server (6272 grant, 6273 deny where configured). Test via the authenticator, not TCP port check alone.

```powershell
Get-WindowsFeature NPAS
Get-Service IAS -ErrorAction SilentlyContinue
Get-Command -Module NPS -ErrorAction SilentlyContinue
Get-WinEvent -FilterHashtable @{LogName='Security';Id=6272,6273;StartTime=(Get-Date).AddHours(-1)} -MaxEvents 10 |
    Select TimeCreated,Id,MachineName
```

Inspect reason code, matching policy, identity, client and TLS/EAP layer. No response may mean shared secret/client mismatch, transport or NPS unavailable; a reject means network server received a decision. Export NPS configuration through supported tooling only in protected storage; some export options include shared secrets. Remove only lab policy/client, restore audit/accounting settings if changed; test production policy remains untouched.

## 4. AD LDS, AD RMS and other directory/application roles

AD LDS (Lightweight Directory Services) provides a separate LDAP application directory instance without creating a traditional domain, DC, KDC, domain join or GPO. Each instance has its own database, naming contexts, ports, service identity and configuration. It can use AD-integrated Windows security or configured application identities/binds; protect simple bind with TLS as applicable. It is not a DNS/Kerberos replacement.

**AD LDS lab:** separate APP test server, install ADLDS role (review role availability), use Active Directory Lightweight Directory Services Setup Wizard → unique instance → nonconflicting LDAP/SSL ports (example 50000/50001, confirm unused) → create test application partition such as DC=applab,DC=example → protected service and data paths → approved administrator. Verify service instance and port. Use ldp.exe Connect exact host/port, Bind securely, read RootDSE namingContexts, browse application partition. For TLS enroll correct cert before testing; do not submit passwords over unprotected network. ADSI Edit must connect to explicit instance and DN, not default AD DS. Tear down only isolated instance via supported uninstall after backup/dependency review.

AD RMS (Rights Management Services) is an on-premises information protection role for supported clients and documents. It uses certification/licensing services, trust and policies, certificates and database; content permissions such as read/edit/print depend on participating applications and identities. It is not NTFS ACL, transport TLS or BitLocker. Check version/role availability, supported client and database prerequisites before design; don't deploy without dedicated RMS dependency and recovery plan. For design-only lab diagram protected document author → license/certification service → recipient application → access policy and log; document what happens when service unavailable and protect server keys. Read [AD RMS documentation](https://learn.microsoft.com/windows-server/identity/ad-rms/active-directory-rights-management-services-overview).

## 5. Hyper-V — virtualization architecture

Hyper-V hypervisor isolates partitions. Parent/root partition hosts management and physical drivers; child VMs use virtual devices via VMBus and synthetic drivers. VMMS manages lifecycle; vmwp.exe represents running VM worker processes. Generation 2 uses UEFI; generation 1 legacy BIOS. VHDX stores virtual disk blocks; production checkpoints are workload-aware where supported but not backup. Switch external connects physical network, internal connects host/VMs, private connects VMs only. VM networking, host firewall and guest firewall are independent.

### Disposable VM lab on compatible dedicated host

Confirm hardware/firmware requirements, virtualization support, host capacity, nested virtualization limitations, console access and backup. Current lab uses KVM, so Hyper-V can be design-only unless nested virtualization is explicitly available. Choose separate isolated host; role installation and reboot require approval. Hyper-V Manager → Virtual Switch Manager → Private switch, create Generation 2 VM with new VHDX, approved ISO and adequate memory, network only isolated switch. Boot, check VMMS, guest OS and VM state. No external switch on sole management NIC without console and network design. Remove only own VM and separately approved VHDX files after test.

```powershell
Get-WindowsFeature Hyper-V
Get-Command -Module Hyper-V -ErrorAction SilentlyContinue
# On an existing Hyper-V host:
# Get-VMHost
# Get-VM | Select Name,State,Generation,CPUUsage,MemoryAssigned
# Get-VMSwitch | Select Name,SwitchType
# Get-VMNetworkAdapter -VMName 'approved-lab-vm'
# Get-VMSnapshot -VMName 'approved-lab-vm'
```

Compare guest and host CPU and memory. Resource contention can be external to guest. Use Hyper-V event channels and actual VM behavior, not one PID. Protect backup/checkpoint chain and never manually delete active AVHDX differencing disk.

## 6. Failover Clustering — high availability

A cluster coordinates nodes, resource groups, dependencies, storage and network to keep a supported workload available. Quorum [voting system used to decide cluster membership] prevents split-brain. A witness assists votes; witness choice depends on architecture. Cluster shared volume, storage replication, Live Migration and backup each have independent requirements. A successful role move is not proof of application consistency or disaster recovery.

Design isolated two-node compatible Server edition lab, dedicated addressing and supported storage/workload, AD/DNS configuration where required, quorum/witness, patch/driver compatibility. Install Failover-Clustering management tools on designated nodes only, use Validate Configuration in Failover Cluster Manager; validation can be disruptive, especially storage tests on live systems, so never select all tests on production without plan. Review reports before Create Cluster; add only supported clustered workload and test controlled move from one node to another. Use exact group and preserve client connections/availability measurements. Do not force quorum, evict nodes or change witness as ordinary practice.

```powershell
Get-WindowsFeature Failover-Clustering
# On existing authorized lab cluster:
# Get-Cluster
# Get-ClusterNode
# Get-ClusterGroup
# Get-ClusterResource
# Get-ClusterQuorum
# Get-ClusterNetwork
```

Compare Cluster service, FailoverClustering Operational/System, role-specific logs, resource dependency graph and current owner. Capture cluster log only into restricted approved directory. Cluster redundancy isn't a backup; see [recovery](../../recovery/docs/recovery-complete.md).

## 7. Print, update and deployment infrastructure

**Print:** Print Spooler receives jobs, queues them, talks to port/driver and printer. Print Management lists drivers, ports, queues and jobs. Keep Spooler disabled where not required (policy owner decision). In dedicated isolated printer lab, install approved driver and queue to controlled device or supported virtual printer; verify test page, user/queue rights, status and PrintService Operational logging where enabled. Remove exact test queue, never print sensitive data for a test.

**WSUS:** server syncs update metadata/content from approved source, clients use configured update policy, scan/applicability and report status, administrators approve per group. It has database/content/IIS dependencies and cleanup/capacity management; check Microsoft support status and compatibility before deploying. Install appropriate WSUS role services on dedicated test VM only, configure agreed content path/source and product/classification scope, pilot client group via GPO, inspect scan/report and approved update status. Avoid broadly approving updates or resetting client databases. For new designs review current support lifecycle. WSUS is not the same as Windows Update client service.

**WDS:** PXE offers network boot to eligible clients; DHCP/PXE, TFTP and image deployment infrastructure differ. Review current supported deployment workflows and version limits; isolate DHCP/PXE scope, prevent accidental production imaging and require approval for boot images. WDS installation does not make all Windows setup images supported. Design-only if not enough VMs; prove authorized test VM network boots intended boot image, not destructive installation on a real endpoint. Use supported modern deployment tooling where required.

```powershell
Get-WindowsFeature Print-Services,UpdateServices,WDS
Get-Command -Module PrintManagement,UpdateServices -ErrorAction SilentlyContinue
Get-Service Spooler,Wuauserv -ErrorAction SilentlyContinue
# On print server:
# Get-Printer
# Get-PrinterPort
# Get-PrinterDriver
```

## 8. Role-by-role operations checklist

For every workload: determine owner/required edition, account/token, ports and firewall source, configuration location and supported GUI/CLI, data location, audit and role log, rotation/capacity, dependencies, backup and recovery unit, expected test and negative test, monitoring and rollback. Make read-only reports via [PowerShell](../../powershell/docs/powershell-complete.md#111-find-every-command-available-to-your-windows-installation) and [Task Scheduler](../../scheduled-tasks/docs/task-scheduler-reference.md); verify on authorized lab role.

References: [IIS configuration](https://learn.microsoft.com/iis/configuration/), [NPS](https://learn.microsoft.com/windows-server/networking/technologies/nps/nps-top), [Hyper-V](https://learn.microsoft.com/windows-server/virtualization/hyper-v/hyper-v-overview), [Failover clustering](https://learn.microsoft.com/windows-server/failover-clustering/failover-clustering-overview), [WSUS](https://learn.microsoft.com/windows-server/administration/windows-server-update-services/get-started/windows-server-update-services-wsus), [Windows deployment](https://learn.microsoft.com/windows/deployment/).

## Dedicated implementation projects

- [IIS](iis-implementation.md): HTTP.sys, worker process, separate application pool, lifecycle, authentication, logs.
- [Hyper-V](hyper-v.md): host architecture, private switch, VM installation, checkpoints and migration design.
- [Failover Clustering](failover-clustering.md): validated nodes, quorum, shared disk, client-facing role and controlled move.
- [AD LDS](../../active-directory/docs/ad-lds.md) and [AD RMS](../../active-directory/docs/ad-rms.md): directory and rights management on premises.
- [Storage and DFSR](../../storage/docs/vss-dfsr.md).
