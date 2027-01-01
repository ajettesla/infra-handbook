# Windows Overview and Course Map

**Chapter 00 — Start here and course map**

[Course map](overview-complete.md#reading-order) · [01 Installation and Windows basics →](../../basics/docs/01-server-basics.md)

**Further study:** [Reverse-order coverage review](windows-coverage-review.md) · [Depth review and implementation queue](windows-depth-review.md). See the course map for prerequisites; complete the main path first if these labs require later chapters.

> **Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

[67-module Windows course map](#windows-course-map) · [KVM and GNS3](../../labs/docs/labs-complete.md) · [Detection cases](../../detections/docs/detections-complete.md) · [Investigation guide](../../forensics/docs/forensics-complete.md)

**[PowerShell book](../../powershell/docs/powershell-complete.md)** · [First command](../../powershell/docs/powershell-complete.md#11-ask-one-question) · [Services](../../services/docs/services-complete.md) · [Scheduled reports](../../scheduled-tasks/docs/scheduled-tasks-complete.md) · [Shell logging](../../powershell/docs/powershell-complete.md#142-find-the-right-powershell-log)

**[Windows networking book](../../networking/docs/networking.md)** · [First connection](../../networking/docs/networking.md#13-make-one-connection-and-watch-it-close) · [Ports](../../networking/docs/networking.md#65-map-requests-to-the-right-destination) · [Network evidence](../../networking/docs/networking.md#part-9-network-evidence)

**[Windows logging book](../../logging/docs/logging.md)** · [Settings by event ID](../../logging/docs/logging.md#72-windows-logging-settings-by-event-id) · [AD DS](../../logging/docs/logging.md#62-ad-accounts-computers-and-groups) · [AD FS](../../logging/docs/logging.md#66-ad-fs-sign-in-and-token-auditing) · [Test delivery](../../logging/docs/logging.md#56-prove-delivery-from-source-to-detection)

Build a Windows Server 2022 and Windows 11 lab in stages. Start with a local sign-in and a process event. Then trace one user's request across a domain controller, a file server and a log collector.

## On-premises identity and system learning path

The numbered reading folders (00–23) show the study order in GitHub; 99 is optional existing material outside the on-premises course. Each numbered folder contains a short README linking to the actual lesson and further study. The unnumbered source folders retain their original paths to preserve existing documentation URLs and automated checks. Inside the source folder, `docs/` holds lessons, `scripts/` holds helpers and `config/` holds example settings and fixtures. Start with the main lesson and use its Previous / Course map / Next links. Further-study lessons have their own links and may be revisited after completing prerequisites.

```mermaid
flowchart TD
    A["00–03 Start, installation, internals, PowerShell"] --> B["04–08 Accounts, services, tasks, Registry, storage"]
    B --> C["09–11 Network, AD DS and authentication"]
    C --> D["12–15 AD CS, AD FS, remote management, server roles"]
    D --> E["16–19 Tools, logging, collection and protection"]
    E --> F["20–23 Detections, investigation, recovery and labs"]
    C -.->|Revisit domain exercises| B
    E -.->|Revisit evidence exercises| A
```

The existing 67-module lab worksheet below keeps its **original module IDs**; they are practice checkpoints, not the physical folder numbers. Use the chapter sequence as the reading order, and the worksheet when you are ready to prove an operation.

## Reading order

### First pass and prerequisites

- **00–03:** Set up the lab; learn the OS and PowerShell. Reading an existing log is safe before learning the full audit system. Use [the first Windows event](../../logging/docs/logging.md#21-find-your-first-windows-event) only as a short introduction if needed.
- **04–08:** Work locally. Domain account and SMB projects wait until after AD DS. Read the general concepts of service and task logging, then revisit the audit details in 17.
- **09–11:** Complete Networking Parts 1–3, then use its DNS and domain steps with chapter 10 (AD DS); return to the DHCP, domain-join, SMB and traffic exercises. Once the forest exists, complete the domain groups and managed account exercises in 04 and domain share in 08. Then trace the authentication paths in 11.
- **12–15:** Learn PKI before AD FS. Complete certificates and DNS prerequisites before installing federation. For optional AD RMS, finish AD CS first; revisit DSC/JEA and remote runspace projects after remote management.
- **16–19:** Use diagnostic tools at any earlier stage as a reference. Learn logging and auditing thoroughly here, then forwarding, collection and host protection. Revisit role-specific logging after installing each role.
- **20–23:** Investigate, restore and complete the workbook. Use the recovery chapter before any destructive or large configuration change; always keep a protected independent backup and console access.

## Guides

<a id="windows-system-reference-by-subsection"></a>

| Folder | Main lesson | What to learn | Further study |
|---|---|---|---|
| `00-overview` | [00 Start here and course map](overview-complete.md) | How to read this handbook and use the shared lab. | [00.01 Reverse-order coverage review](windows-coverage-review.md) · [00.02 Depth review and implementation queue](windows-depth-review.md) |
| `01-basics` | [01 Installation and Windows basics](../../basics/docs/01-server-basics.md) | Prepare the VM, install Windows and learn the operating environment. | [01.01 OS installation, imaging, Sysprep and deployment](../../basics/docs/windows-deployment.md) · [01.02 Servicing, MSI and MSIX](../../basics/docs/windows-packaging-servicing.md) |
| `02-internals` | [02 Windows internals](../../internals/docs/internals-complete.md) | Boot, processes, kernel, memory, handles and I/O. | [02.01 Drivers, kernel diagnostics and memory](../../internals/docs/kernel-drivers-memory.md) |
| `03-powershell` | [03 PowerShell and terminal administration](../../powershell/docs/powershell-complete.md) | Study the single 16-part book: shell, engine, commands, objects, daily administration, scripting, logging, remoting and automation. | [03.01 DSC](../../powershell/docs/dsc.md) · [03.02 JEA](../../powershell/docs/jea.md) · [03.03 Runspaces](../../powershell/docs/runspaces.md) |
| `04-accounts` | [04 Accounts and permissions](../../accounts/docs/accounts-complete.md) | Local user/group lifecycle, tokens, rights, ACL/ACE access checks and practical permission lab; later domain identities and auditing. | — |
| `05-services` | [05 Windows services](../../services/docs/services-complete.md) | Trace SCM, startup, host process and token; build a synthetic service, configure controls, recovery and logging. | — |
| `06-scheduled-tasks` | [06 Task Scheduler](../../scheduled-tasks/docs/scheduled-tasks-complete.md) | Understand the engine, identity, triggers, actions, terminals, execution evidence and automation. | [06.01 XML, COM and event-driven implementation](../../scheduled-tasks/docs/task-scheduler-reference.md) |
| `07-registry` | [07 Registry](../../registry/docs/registry-complete.md) | Understand the kernel database, hives, views, terminal commands, ACLs, application reload, audits and rollback. | [07.01 Native APIs, explicit views and binary hive recovery](../../registry/docs/registry-implementation.md) |
| `08-storage` | [08 Storage, file systems and SMB](../../storage/docs/storage-complete.md) | Learn local disks, partitions, pools, NTFS and ReFS; defer domain share until 10. | [08.03 Disks and pools](../../storage/docs/disks-volumes-and-spaces.md) · [08.04 NTFS and file tools](../../storage/docs/ntfs-and-file-tools.md) · [08.05 SMB and FSRM](../../storage/docs/smb-file-services.md) · Second pass: [08.01 iSCSI/dedup](../../storage/docs/iscsi-dedup.md) · [08.02 VSS/DFSR](../../storage/docs/vss-dfsr.md) |
| `09-networking` | [09 Networking](../../networking/docs/networking.md) | Follow a connection, then study interface/routing, transport/capture, DNS/DHCP, firewall/VPN. | [09.01–09.04](../../09-networking/README.md) |
| `10-active-directory` | [10 Active Directory and Group Policy](../../active-directory/docs/active-directory-complete.md) | Build the forest; study directory engine, LDAP, managed identity, replication, audit, Group Policy and optional LDS/RMS. | [10.01–10.09 reading order](../../10-active-directory/README.md) |
| `11-authentication` | [11 Windows authentication](../../authentication/docs/authentication-complete.md) | Trace local and domain sign-in, Kerberos, NTLM, LDAP and access checks. | [11.01 Local sign-in and logon sessions](../../authentication/docs/local-logon-sessions.md) · [11.02 Kerberos and ticket lifecycle](../../authentication/docs/kerberos-ticket-lifecycle.md) · [11.03 NTLM, Negotiate and trust](../../authentication/docs/ntlm-negotiate.md) · [11.04 Service authentication and delegation](../../authentication/docs/service-authentication-delegation.md) · [11.05 Credential protection](../../authentication/docs/credential-protection.md) · [11.06 Authentication auditing and investigation](../../authentication/docs/authentication-evidence.md) |
| `12-certificates` | [12 Active Directory Certificate Services](../../certificates/docs/certificates-complete.md) | Establish certificate trust, issue certificates and study PKI. | [12.01 Cryptography, X.509 and stores](../../certificates/docs/crypto-trust-stores.md) · [12.02 CA architecture and deployment](../../certificates/docs/ca-architecture-deployment.md) · [12.03 Templates and enrollment](../../certificates/docs/templates-enrollment.md) · [12.04 Publication and revocation](../../certificates/docs/publication-revocation.md) · [12.05 Certificate-consuming services](../../certificates/docs/certificate-service-bindings.md) · [12.06 Terminal command reference](../../certificates/docs/certificate-command-reference.md) · [12.07 Audit and security](../../certificates/docs/certificate-audit-security.md) · [12.08 Operations and recovery](../../certificates/docs/pki-operations-recovery.md) |
| `13-ad-fs` | [13 Active Directory Federation Services](../../ad-fs/docs/ad-fs-complete.md) | Nine linked lessons on on-premises federation, farm architecture, claims, trusts, WAP, logging and recovery. | — |
| `14-remote-management` | [14 Remote management](../../remote-management/docs/remote-management.md) | Nine linked lessons: RPC/DCOM/SMB, WMI/CIM, WinRM, PSSessions, RDP, SSH, JEA and auditing. | — |
| `15-server-roles` | [15 Windows Server roles](../../server-roles/docs/server-roles-complete.md) | Install, configure, verify and audit on-premises roles. | [15.01 Role operations](../../server-roles/docs/roles-operations.md) · [15.02 IIS application pools and authentication](../../server-roles/docs/iis-implementation.md) · [15.03 Hyper-V virtual machine implementation](../../server-roles/docs/hyper-v.md) · [15.04 Failover Clustering and quorum](../../server-roles/docs/failover-clustering.md) · [15.05 NPS and RADIUS](../../server-roles/docs/nps-radius.md) · [15.06 RRAS VPN and routing](../../server-roles/docs/rras-vpn.md) · [15.07 Print Services](../../server-roles/docs/print-services.md) · [15.08 WSUS update management](../../server-roles/docs/wsus-update-management.md) · [15.09 WDS and PXE deployment](../../server-roles/docs/wds-pxe-deployment.md) · [15.10 RDS deployment](../../server-roles/docs/rds-deployment.md) · [15.11 Network Load Balancing](../../server-roles/docs/network-load-balancing.md) · [15.12 Role audit and operations](../../server-roles/docs/role-audit-operations.md) |
| `16-tools` | [16 Diagnostic tools](../../tools/docs/system-and-performance.md) | Diagnose processes, memory, disk, networks, file/registry operations, device/driver issues, crashes and event tracing. | [16.01 Network connections and packet diagnostics](../../tools/docs/network-diagnostics.md) · [16.02 Sysinternals and ETW traces](../../tools/docs/sysinternals.md) · [16.03 Netsh from first principles](../../tools/docs/netsh.md) · [16.04 Processes, Task Manager, Process Explorer and Handle](../../tools/docs/process-and-handles.md) · [16.05 Resource Monitor, RAMMap and VMMap](../../tools/docs/resource-memory.md) · [16.06 PerfMon, PDH and background counter collection](../../tools/docs/performance-counters.md) · [16.07 Process Monitor file and registry tracing](../../tools/docs/procmon-file-registry.md) · [16.08 Socket and packet capture tools](../../tools/docs/socket-packet-tools.md) · [16.09 ETW, WPR and WPA](../../tools/docs/etw-wpr-wpa.md) · [16.10 Autoruns, Sigcheck and inventory tools](../../tools/docs/autoruns-integrity.md) · [16.11 System, device and driver diagnostics](../../tools/docs/system-device-diagnostics.md) · [16.12 Crash dumps, ProcDump and WinDbg](../../tools/docs/crash-dump-debugging.md) · [16.13 Diagnostic operations and automation](../../tools/docs/diagnostic-operations.md) |
| `17-logging` | [17 Windows logging and auditing](../../logging/docs/logging.md) | Understand event generation, channels, retention, audit policy and evidence. | [17.01 Log lifecycle, rotation and automation](../../logging/docs/log-lifecycle.md) · [17.02 Audit policy category/event reference](../../logging/docs/audit-policy-reference.md) · [17.03–17.10 Eight implementation lessons](../../17-logging/README.md) |
| `18-collection` | [18 Log collection](../../collection/docs/collection-complete.md) | Forward, collect and verify events, including Sysmon and SIEM delivery. | [18.01–18.09 Implementation lessons](../../18-collection/README.md) |
| `19-security` | [19 Host and domain protection](../../security/docs/security-complete.md) | Apply and verify endpoint, policy, account and service controls. | [19.01–19.12 Implementation lessons](../../19-security/README.md) |
| `20-detections` | [20 Detection engineering](../../detections/docs/detections-complete.md) | Interpret event patterns, develop checks and investigate false positives. | — |
| `21-forensics` | [21 Investigation and forensics](../../forensics/docs/forensics-complete.md) | Preserve evidence and reconstruct an incident. | — |
| `22-recovery` | [22 Backup and recovery](../../recovery/docs/recovery-complete.md) | Restore files, systems and AD; verify backup and recovery. | [22.01 Backup, bare-metal and AD forest recovery](../../recovery/docs/backup-bare-metal-forest.md) |
| `23-labs` | [23 Integrated lab workbook](../../labs/docs/labs-complete.md) | Use the 67-module worksheet to prove the complete system. | — |

**Outside the main course:** [99 Optional existing hybrid identity material](../../hybrid-identity/docs/hybrid-identity-complete.md). This does not add cloud material to the on-premises learning path.

## Related

- [Linux storage and LVM](../../../01-linux/storage/docs/03-storage-and-lvm.md)
- [Scripting](../../../11-scripting/overview/docs/00-index.md)
- [Security](../../../08-security/overview/docs/00-index.md)
- [SIEM and detection engineering](../../../08-security/siem/docs/00-index.md)

---

# Windows Course Map

**67 modules in 18 parts.** Each module links to the relevant lessons and gives a result to check in your own lab. A single exercise can support several modules. Keep the lab results sheet in a private folder. All rows start as untested.

## Pick a starting point

- **Starting from scratch** — prepare two isolated virtual machines for Windows Server 2022 and Windows 11. Follow a process, open Event Viewer and read one logon record. Record the computer, user and time before changing any policy.
- **Missing an event** — open the logging lab and scripts and settings table. For a directory change use the 5136 exercise. For a federation sign-in use the 1200–1203 exercise. Test the node that handled the request.
- **Working on a detection** — choose one investigation idea, follow one event to the collector, then test three related event sequences offline. A SIEM [system that collects and searches security events] can only check the fields it receives.

## Suggested study order

Follow the [numbered folder reading order](#reading-order) above. The 67 rows below preserve their existing module numbers and 18 worksheet parts so your saved results remain comparable. Use the module links as practice checkpoints after studying the relevant chapter. Treat hybrid identity as optional study outside the on-premises path. Record whether each result was tested live, verified offline or only reviewed as a design. Keep real credentials, records and private lab data out of the repository.

## What to record for each module

| Stage | Record in the private worksheet |
|---|---|
| Understand | Purpose, components and machine roles. Draw the request path with service names, ports and trust boundaries [where access rules change] |
| Prepare | Build, edition, installed features, required rights and original state. Choose the setting owner, local or domain. Record the command or console path and how to undo it |
| Prove access | Identify who verified the identity, who granted access and which permission applied. Use a disposable account with the minimum rights |
| Observe | Identify channel or file, provider, ID, version, time, relevant fields, default state and extra audit settings. Include any object rule or service switch |
| Protect and test | Choose a risk, protective setting, permitted action and a similar action that should not match. Record the observed difference and how much data it produced |
| Collect and detect | Compare source, forwarded and parsed copies, timing and event counts. Save the query, expected fields, actual positive and negative results and known exceptions |
| Investigate and close | Explain what the data proves, competing explanations and where a missing event first disappears. Restore temporary settings, repeat the health check and record unresolved gaps |

## Part 1 · Operating system

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 1 | Windows editions and installation | [Server setup](../../basics/docs/01-server-basics.md) · [KVM and GNS3](../../labs/docs/labs-complete.md) | Record client and server build, edition, management tools and role choices on two isolated guests |
| 2 | Windows internals | [Processes](../../internals/docs/internals-complete.md) · [Boot and resources](../../internals/docs/internals-complete.md) | Follow a file read from a process to the disk and identify the service host by ID |
| 3 | Boot and shutdown | [Boot and resources](../../internals/docs/internals-complete.md) · [Processes](../../internals/docs/internals-complete.md) | Build a startup timeline and separate a planned restart from an unexpected power loss |
| 4 | File systems and storage | [6.15 · NTFS files and network shares](../../logging/docs/logging.md#615-ntfs-files-and-network-shares) · [Storage and SMB](../../storage/docs/storage-complete.md) | Trace a volume to its disk, check its file system and explain a file access result |
| 5 | Registry | [Core Registry](../../registry/docs/registry-complete.md#2-namespace-hives-and-views) · [Explicit view lab](../../registry/docs/registry-implementation.md#2-explicit-32-bit-and-64-bit-view-experiment) · [File and Registry audits](../../logging/docs/logging.md#614-registry-value-auditing) | Compare both Registry views and capture a change to a disposable value |

## Part 2 · Administration and access

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 6 | Users, groups and identities | [Accounts](../../accounts/docs/accounts-complete.md) · [Tokens and rights](../../accounts/docs/accounts-complete.md#3-sign-in-sessions-and-access-tokens) | Identify a local user, domain user and service by SID and show group membership |
| 7 | Access control | [Security descriptors and access checks](../../accounts/docs/accounts-complete.md#6-security-descriptors-acls-and-access-checks) · [Storage and SMB](../../storage/docs/storage-complete.md) | Compare the current token, share rules and file rules for the same user |
| 8 | Windows services | [6.19 · Service installation and state](../../logging/docs/logging.md#619-service-installation-and-state) · [Service identity](../../services/docs/services-complete.md#5-service-identities-and-security) · [Execution context](../../powershell/docs/powershell-complete.md#121-compare-execution-contexts) | Resolve a service to its account, start type, process and state history |
| 9 | Task Scheduler | [6.20 · Scheduled task changes and execution](../../logging/docs/logging.md#620-scheduled-task-changes-and-execution) · [Task history](../../scheduled-tasks/docs/scheduled-tasks-complete.md#9-logs-history-and-result-codes) · [Execution context](../../powershell/docs/powershell-complete.md#121-compare-execution-contexts) | Compare task registration, actual execution and a fresh output file |
| 10 | PowerShell and scripting | [PowerShell book](../../powershell/docs/powershell-complete.md) · [Execution context](../../powershell/docs/powershell-complete.md#121-compare-execution-contexts) | Create a report from named XML fields and run it in an unattended session |
| 11 | WMI and CIM | [WMI/CIM implementation](../../remote-management/docs/wmi-cim-wql.md) · [Remote logs](../../logging/docs/logging.md#610-wmi-and-winrm-logging) | Record the transport, namespace permission and result of a read-only query |
| 12 | Remote management | [WinRM](../../remote-management/docs/winrm-wsman.md) · [RDP](../../remote-management/docs/rdp-rds.md) · [6.11 · Remote Desktop and gateway sessions](../../logging/docs/logging.md#611-remote-desktop-and-gateway-sessions) · [Remote management foundation](../../remote-management/docs/remote-management.md) · [Remote audit](../../remote-management/docs/remote-management-audit.md) · [Remote logs](../../logging/docs/logging.md#610-wmi-and-winrm-logging) | Distinguish a listener failure from an authentication or permission failure |

## Part 3 · Networking

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 13 | Networking | [KVM and GNS3](../../labs/docs/labs-complete.md) · [Network setup](../../networking/docs/networking.md#22-choose-an-isolated-lab) | Draw the route from client to server and identify each DNS server and gateway |
| 14 | DNS | [DNS record lab](../../networking/docs/networking.md#44-create-a-forward-and-reverse-test-pair) · [DNS logs](../../logging/docs/logging.md#617-dns-changes-queries-and-debug-files) · [DHCP logs](../../logging/docs/logging.md#618-dhcp-lease-and-configuration-logging) | Resolve a domain service record and distinguish a zone change from a client query |
| 15 | DHCP | [6.18 · DHCP lease and configuration logging](../../logging/docs/logging.md#618-dhcp-lease-and-configuration-logging) · [DHCP scope lab](../../networking/docs/networking.md#53-create-the-first-scope-in-a-stopped-state) | Match one client lease to the intended scope, gateway, DNS options and audit file |
| 16 | Network protocols | [Ports](../../networking/docs/networking.md#65-map-requests-to-the-right-destination) · [Capture](../../networking/docs/networking.md#95-capture-a-single-dns-exchange) | Map a request to endpoints, transport, ports and identity checks |

## Part 4 · Active Directory

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 17 | AD Domain Services | [Directory setup](../../active-directory/docs/active-directory-complete.md) · [Account audits](../../logging/docs/logging.md#62-ad-accounts-computers-and-groups) | Build a test forest, check DNS and SYSVOL, join a supported client and verify trust |
| 18 | Directory internals | [Directory operations](../../active-directory/docs/active-directory-complete.md) · [Directory setup](../../active-directory/docs/active-directory-complete.md) | Identify the naming contexts, directory database, global catalog and role holders |
| 19 | Directory objects | [Directory setup](../../active-directory/docs/active-directory-complete.md) · [Account audits](../../logging/docs/logging.md#62-ad-accounts-computers-and-groups) · [Object audit rules](../../logging/docs/logging.md#63-ad-object-changes-and-access) | Create a disabled test account and distinguish its creator, member SID and group SID |
| 20 | Replication and trusts | [Directory operations](../../active-directory/docs/active-directory-complete.md) · [Directory scope](../../logging/docs/logging.md#64-ad-scope-and-replication) | Compare a change on two DCs and explain which domain accepts an identity |
| 21 | Group Policy | [Directory operations](../../active-directory/docs/active-directory-complete.md) · [Diagnostic traces](../../logging/docs/logging.md#68-kerberos-netlogon-and-tls-traces) | Find the winning computer policy and confirm its effect after a refresh |

## Part 5 · Authentication

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 22 | Windows authentication | [Sign-in paths](../../authentication/docs/authentication-complete.md) · [Local sign-in](../../authentication/docs/local-logon-sessions.md) | Name the credential verifier and the computer granting the session |
| 23 | Logon types | [Local logon sessions](../../authentication/docs/local-logon-sessions.md) · [Read XML](../../logging/docs/logging.md#81-read-xml-and-follow-a-session) | Explain the type number, target SID, local logon ID and limits of source attribution |
| 24 | NTLM | [NTLM and Negotiate](../../authentication/docs/ntlm-negotiate.md) · [Sign-in evidence](../../logging/docs/logging.md#67-ntlm-kerberos-and-logon-results) | Compare the validating system with the receiving host before proposing an NTLM restriction |
| 25 | Kerberos | [Sign-in evidence](../../logging/docs/logging.md#67-ntlm-kerberos-and-logon-results) · [Ticket lifecycle](../../authentication/docs/kerberos-ticket-lifecycle.md) | Trace a ticket request and a service visit while accounting for cached tickets |
| 26 | LDAP | [LDAP diagnostics](../../logging/docs/logging.md#65-ldap-and-directory-diagnostics) · [Service authentication](../../authentication/docs/service-authentication-delegation.md) | Separate a bind, a search and an object update. Record protection and diagnostic settings |

## Part 6 · Certificates and public key infrastructure

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 27 | Certificates and trust | [Cryptography and stores](../../certificates/docs/crypto-trust-stores.md) · [Service certificate use](../../certificates/docs/certificate-service-bindings.md) | Check a certificate chain, purpose, host name, private key location and expiry |
| 28 | AD Certificate Services | [Templates and enrollment](../../certificates/docs/templates-enrollment.md) · [CA audit and security](../../certificates/docs/certificate-audit-security.md) · [CA audit filter](../../logging/docs/logging.md#69-ad-cs-issuance-and-template-auditing) | Identify certificate authority, template and request ID from request through issue |

## Part 7 · Federation and AD FS

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 29 | AD FS fundamentals | [AD FS setup](../../ad-fs/docs/farm-architecture-deployment.md) · [Federation](../../ad-fs/docs/federation-fundamentals.md) | Draw the identity provider, application, trust and audience for one sign-in |
| 30 | Federation protocols | [SAML/WS-Fed](../../ad-fs/docs/saml-wsfed-trusts.md) · [OAuth/OIDC](../../ad-fs/docs/oauth-oidc-appgroups.md) | Compare SAML assertions, ID tokens and access tokens and identify the intended consumer |
| 31 | AD FS settings and protection | [Proxy](../../ad-fs/docs/wap-scale-network.md) · [Operations](../../ad-fs/docs/federation-operations-recovery.md) | Check trust endpoints, proxy path, certificate use and rollover ownership |
| 32 | AD FS logging | [Federation auditing](../../ad-fs/docs/federation-audit-security.md) · [AD FS audit controls](../../logging/docs/logging.md#66-ad-fs-sign-in-and-token-auditing) · [Delivery tests](../../logging/docs/logging.md#56-prove-delivery-from-source-to-detection) | Explain the difference between a failed credential check and failed token issuance on the serving node |

## Part 8 · Server roles

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 33 | Other directory services | [AD LDS](../../active-directory/docs/ad-lds.md) · [AD RMS](../../active-directory/docs/ad-rms.md) | Choose a directory or rights service and identify its account store and evidence |
| 34 | IIS | [6.22 · IIS access logs and request tracing](../../logging/docs/logging.md#622-iis-access-logs-and-request-tracing) · [IIS implementation](../../server-roles/docs/iis-implementation.md) | Connect a site binding, worker identity, HTTP result and access log |
| 35 | File servers and DFS | [6.15 · NTFS files and network shares](../../logging/docs/logging.md#615-ntfs-files-and-network-shares) · [Storage and SMB](../../storage/docs/storage-complete.md) · [Service roles](../../server-roles/docs/server-roles-complete.md) | Resolve a namespace to its target and compare share access with actual file use |
| 36 | Network Policy Server | [6.12 · NPS, RADIUS and VPN accounting](../../logging/docs/logging.md#612-nps-radius-and-vpn-accounting) · [NPS implementation](../../server-roles/docs/nps-radius.md) · [RRAS VPN](../../server-roles/docs/rras-vpn.md) | Explain a RADIUS decision using its policy, client and reason code |
| 37 | Other Windows roles | [Server roles](../../server-roles/docs/server-roles-complete.md) · [Role auditing](../../server-roles/docs/role-audit-operations.md) · [Service logs](../../logging/docs/logging.md#61-choose-a-service-and-check-its-channels) | Choose one role and record its dependencies, health check, log and recovery owner |

## Part 9 · Security and hardening

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 38 | Defender Antivirus | [6.23 · Defender Antivirus activity](../../logging/docs/logging.md#623-defender-antivirus-activity) · [Security controls](../../security/docs/security-complete.md) | Compare protection state, update age and recent detection or configuration history |
| 39 | Windows Firewall | [6.13 · Firewall decisions and changes](../../logging/docs/logging.md#613-firewall-decisions-and-changes) · [Security controls](../../security/docs/security-complete.md) | Match an active profile and rule to a connection decision and its log |
| 40 | Device and credential protection | [Security controls](../../security/docs/security-complete.md) · [Protection](../../security/docs/security-complete.md) | Distinguish configured, running and unsupported controls on a guest |
| 41 | Security baselines | [Security controls](../../security/docs/security-complete.md) | Document an approved exception, a pilot test and a way to undo the change |

## Part 10 · Logging and auditing

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 42 | Event Log service | [1.1 · What a log records](../../logging/docs/logging.md#11-what-a-log-records) · [Policy and channels](../../logging/docs/logging.md#32-save-settings-before-a-change) · [Source inventory](../../logging/docs/logging.md#73-source-inventory-and-field-reference) | Find an enabled channel, publisher, storage path, oldest event and overwrite policy |
| 43 | Event XML | [1.4 · Read the parts of one event](../../logging/docs/logging.md#14-read-the-parts-of-one-event) · [Read XML](../../logging/docs/logging.md#81-read-xml-and-follow-a-session) · [Source inventory](../../logging/docs/logging.md#73-source-inventory-and-field-reference) | Extract a header, user and session from one 4624 without relying on field positions |
| 44 | Advanced Audit Policy | [3.1 · Decide which actions to audit](../../logging/docs/logging.md#31-decide-which-actions-to-audit) · [Audit settings](../../logging/docs/logging.md#75-audit-settings-by-role) · [Policy and channels](../../logging/docs/logging.md#32-save-settings-before-a-change) | Compare intended Group Policy with effective success and failure settings |
| 45 | Security and System event IDs | [One row per ID](../../logging/docs/logging.md#71-read-75-windows-security-and-system-event-ids) · [Settings by event ID](../../logging/docs/logging.md#72-windows-logging-settings-by-event-id) · [Sign-in evidence](../../logging/docs/logging.md#67-ntlm-kerberos-and-logon-results) | Locate an event by channel and ID and explain the two unused Kerberos event definitions |

## Part 11 · Log sources

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 46 | Applications and Services Logs | [Source inventory](../../logging/docs/logging.md#73-source-inventory-and-field-reference) · [Service logs](../../logging/docs/logging.md#61-choose-a-service-and-check-its-channels) | Inventory installed channels and distinguish missing, disabled and unreadable logs |
| 47 | Text and other evidence | [Source inventory](../../logging/docs/logging.md#73-source-inventory-and-field-reference) · [DNS logs](../../logging/docs/logging.md#617-dns-changes-queries-and-debug-files) · [DHCP logs](../../logging/docs/logging.md#618-dhcp-lease-and-configuration-logging) | Locate a file record, preserve its header and verify time zone and file rotation |

## Part 12 · Endpoint monitoring

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 48 | Sysmon | [3.8 · Choose a Sysmon test configuration](../../logging/docs/logging.md#38-choose-a-sysmon-test-configuration) · [Sysmon and WEF](../../collection/docs/collection-complete.md) · [Sysmon IDs and Defender](../../collection/docs/collection-complete.md) | Review the active filter, prove an included event and identify an intentionally excluded source |
| 49 | Defender for Endpoint | [Sysmon IDs and Defender](../../collection/docs/collection-complete.md) | Check device onboarding, data freshness and the matching process event where licensed |

## Part 13 · Collection and SIEM

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 50 | Windows Event Forwarding | [5.2 · Forward Windows events to a collector](../../logging/docs/logging.md#52-forward-windows-events-to-a-collector) · [Sysmon and WEF](../../collection/docs/collection-complete.md) · [Collection checks](../../collection/docs/collection-complete.md) | Confirm source access and subscription health, then compare local and forwarded fields |
| 51 | Bindplane and Splunk | [5.3 · Read events and files with Bindplane](../../logging/docs/logging.md#53-read-events-and-files-with-bindplane) · [Splunk](../../logging/docs/logging.md#54-configure-one-splunk-forwarder-input) · [Delivery tests](../../logging/docs/logging.md#56-prove-delivery-from-source-to-detection) · [Collection checks](../../collection/docs/collection-complete.md) | Use one selected route per copy and measure delay, duplicates and field loss |
| 52 | Google SecOps | [5.5 · Check the Google SecOps parser](../../logging/docs/logging.md#55-check-the-google-secops-parser) · [Delivery tests](../../logging/docs/logging.md#56-prove-delivery-from-source-to-detection) · [Collection checks](../../collection/docs/collection-complete.md) | Compare raw XML and the parsed actor, target, product event type and event timestamp |

## Part 14 · Detection engineering

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 53 | Identity detections | [Detection cases](../../detections/docs/detections-complete.md#53-accounts-and-authentication) · [Sign-in evidence](../../logging/docs/logging.md#67-ntlm-kerberos-and-logon-results) | Compare repeated failures for a user with failures across distinct users from one address |
| 54 | Active Directory detections | [Detection cases](../../detections/docs/detections-complete.md#54-directory-and-trust-changes) · [Directory scope](../../logging/docs/logging.md#64-ad-scope-and-replication) | Resolve a changed object and its actor, then compare with an approved change |
| 55 | Endpoint detections | [Detection cases](../../detections/docs/detections-complete.md#55-endpoint-changes) · [Sysmon IDs and Defender](../../collection/docs/collection-complete.md) | Link a process to its parent and check a legitimate software installation |
| 56 | Network and remote access detections | [Detection cases](../../detections/docs/detections-complete.md#56-remote-activity) · [Sequence tests](../../detections/docs/detections-complete.md) | Show which records support the same remote session and which give only timing clues |
| 57 | Data access detections | [Detection cases](../../detections/docs/detections-complete.md#57-data-access-and-movement) · [File and Registry audits](../../logging/docs/logging.md#614-registry-value-auditing) | Separate a share check, a file read and evidence of actual data transfer |
| 58 | Multi-event detections | [Sequence tests](../../detections/docs/detections-complete.md) | Run three offline examples and explain one rejected match for each chain |

## Part 15 · Investigations

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 59 | Digital evidence | [Investigation guide](../../forensics/docs/forensics-complete.md) | Build a timeline retaining original time, host, source and confidence |
| 60 | Investigation tools | [Investigation guide](../../forensics/docs/forensics-complete.md) · [Workbook](../../labs/docs/labs-complete.md) | Document collection scope, tool version, file integrity, analysis copy and unanswered questions |

## Part 16 · Optional hybrid identity and cloud services (outside the on-premises course)

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 61 | Microsoft Entra ID | [Hybrid identity](../../hybrid-identity/docs/hybrid-identity-complete.md) | Compare user and application sign-ins and classify the policy result |
| 62 | Hybrid identity | [Hybrid identity](../../hybrid-identity/docs/hybrid-identity-complete.md) · [Federation](../../ad-fs/docs/ad-fs-complete.md) | Identify the authentication path and separate a sync problem from a sign-in failure |
| 63 | Microsoft cloud logs | [Hybrid identity](../../hybrid-identity/docs/hybrid-identity-complete.md) · [Collection checks](../../collection/docs/collection-complete.md) | Identify which service owns each record and compare its export and source time |

## Part 17 · Recovery and performance

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 64 | Backup and recovery | [Restore exercises](../../recovery/docs/recovery-complete.md) · [Protection](../../security/docs/security-complete.md) | Plan an isolated restore and define role-specific checks before reconnecting |
| 65 | Performance monitoring | [Performance tests](../../recovery/docs/recovery-complete.md) · [Boot and resources](../../internals/docs/internals-complete.md) | Compare CPU, memory, disk delay and collection rate under the same load |

## Part 18 · Logging configuration and proof

| Module | Topic | Lessons | Evidence to collect |
|---|---|---|---|
| 66 | Methods for enabling logs | [3.4 · Preview, apply and undo a local change](../../logging/docs/logging.md#34-preview-apply-and-undo-a-local-change) · [Policy and channels](../../logging/docs/logging.md#32-save-settings-before-a-change) · [Settings by event ID](../../logging/docs/logging.md#72-windows-logging-settings-by-event-id) · [Audit settings](../../logging/docs/logging.md#75-audit-settings-by-role) | Choose policy, channel, object rule, service setting or a short trace and record how to revert it |
| 67 | From configuration to alert | [8.2 · Find the first missing event](../../logging/docs/logging.md#82-find-the-first-missing-event) · [Logging lab](../../logging/docs/logging.md) · [Object audit rules](../../logging/docs/logging.md#63-ad-object-changes-and-access) · [AD FS audit controls](../../logging/docs/logging.md#66-ad-fs-sign-in-and-token-auditing) · [Delivery tests](../../logging/docs/logging.md#56-prove-delivery-from-source-to-detection) | Prove one AD or AD FS record locally, through delivery, in parsed fields and with a negative test |

## Choose a certification direction

Use the role names to search the official catalogs. Check the current exam, retirement dates, prerequisites [requirements before enrollment] and skill outline before booking. The modules are practice areas. They do not establish exam readiness.

| Direction | Practice | Credentials to compare |
|---|---|---|
| Server and endpoint operations | Parts 1–4, 8, 9 and 17 | [Microsoft](https://learn.microsoft.com/en-us/credentials/browse/) Windows Server Hybrid Administrator and Endpoint Administrator, [GIAC](https://www.giac.org/certifications/) Windows Security Administrator |
| Identity and architecture | Parts 4–7, 9 and 16 | Microsoft Identity and Access Administrator and Cybersecurity Architect |
| Security operations | Parts 10–14 and 18 | Microsoft Security Operations Analyst, GIAC Certified Detection Analyst and [CompTIA](https://www.comptia.org/en-us/certifications/) Security+ or CySA+ |
| Investigation | Parts 11–15 and 17 | GIAC Certified Forensic Examiner for host evidence and Certified Forensic Analyst for incident investigation |

Return to the [Windows overview](#windows-overview-and-course-map) for the original short route through the handbook.

---

*This chapter consolidates Windows overview, reading order, guide references and the 67-module course map into one complete guide for planning and navigating the Windows handbook.*

## Advanced on-premises implementation path (15 projects)

These projects extend the existing 67-module course without renumbering it. Use them after the relevant foundation chapters; implement only in the appropriate isolated lab. Every project is documentation-validated separately from live execution.

| Area | Projects |
|---|---|
| Installation and application deployment | [OS installation and Sysprep](../../basics/docs/windows-deployment.md) · [MSI/MSIX and servicing](../../basics/docs/windows-packaging-servicing.md) |
| Platform internals | [Drivers, kernel, memory and tracing](../../internals/docs/kernel-drivers-memory.md) |
| IIS | [Application pools, recycling and authentication](../../server-roles/docs/iis-implementation.md) |
| Virtualization and availability | [Hyper-V](../../server-roles/docs/hyper-v.md) · [Failover Clustering](../../server-roles/docs/failover-clustering.md) |
| PowerShell | [DSC](../../powershell/docs/dsc.md) · [JEA](../../powershell/docs/jea.md) · [Runspaces](../../powershell/docs/runspaces.md) |
| Storage | [iSCSI and dedup](../../storage/docs/iscsi-dedup.md) · [VSS and DFS Replication](../../storage/docs/vss-dfsr.md) |
| Directory roles | [AD LDS](../../active-directory/docs/ad-lds.md) · [AD RMS](../../active-directory/docs/ad-rms.md) |
| Policy | [Advanced Group Policy](../../active-directory/docs/group-policy-advanced.md) |
| Recovery | [Backup, bare metal and AD forest](../../recovery/docs/backup-bare-metal-forest.md) |

Use the [coverage review](windows-coverage-review.md#implementation-project-expansion) for remaining deep exercises and cross-check status.
