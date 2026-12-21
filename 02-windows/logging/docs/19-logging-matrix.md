# Windows logging settings by event ID

[Interpret individual Security and System IDs](21-event-catalogue.md) · **[Open the full 25-column CSV](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/windows-logging-matrix.csv)** · [Download CSV](https://raw.githubusercontent.com/ajettesla/infra-handbook/main/02-windows/logging/config/windows-logging-matrix.csv) · [Logging lab and scripts](README.md)

Search for an event number or the activity, then follow the linked source for the commands, prerequisites [conditions that must be met], test and cleanup. The host column identifies the machine making the decision. **S** means Success, **F** Failure and **SF** both in the audit policy. A setting can cover events with different outcomes. An enabled policy only affects future activity.

| Class | Suggested use |
|---|---|
| Essential | Start with this evidence on applicable roles. Verify capacity and sensitive field handling first |
| Extended | Select for a defined system, investigation need or detection |
| Diagnostic | Enable briefly for one issue, cap disk usage, restore the original settings |

These are lab priorities. Volume is an estimate of relative load for a busy role. The reference scope is Server 2022 and Windows 11, with exceptions noted. The CSV distinguishes a known starting state from a setting that must be measured. Domain policy, product version and prior changes can override a default. Read [effective policy](01-log-types.md) before applying any configuration. Do not execute the CSV as a script.

**4772 and 4773** are defined but not generated. Use [the Kerberos failure paths](06-authentication.md) instead. For lock, unlock and system time see [the source inventory](20-source-inventory.md).

## Read a row from left to right

1. For **5136**, go to the writing DC, check Directory Service Changes and verify a matching SACL [object audit rules]. Change a disposable user's description. A read alone is the negative test.
2. For **1203**, check the AD FS node's service right and Application Generated policy, then both farm audit selections and level. Verify an actual failed fresh credential check. An existing sign-in session may skip that step.
3. Use the [delivery lab](08-delivery.md) for example XML, private capture commands, collection settings, field checks and a sample rule. The CSV gives a capture method for each record format. Some sources have no XML event or universal event ID. File codes, HTTP status and native product records have different meanings.

## Working with the full sheet

Import the CSV as UTF-8 with the event column treated as text. Filter Host, Tier and Expected volume. A wildcard in the channel column is for discovery. Resolve it to an installed internal name before creating an input. Commands may be inspection commands. Review linked guides before changing policy. A plus sign in a verification cell separates independent checks. The command, service and object settings can all be required.

Bindplane and Splunk columns describe the input for **direct** reads. For forwarded copies select ForwardedEvents on the collector instead. UDM [Unified Data Model] cells identify checks and a few documented mappings. Verify against the chosen feed and actual parsed data. A suggested field, sample or test is not proof of live coverage. Keep raw logs and local test results out of this public sheet.

**141 entries** grouped by source. The short view omits the Microsoft-Windows- prefix. Use full names from the CSV or installed host.

## Log health

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [Log integrity](01-log-types.md) · Any | Log health. Dropped events, clear or full log | Security · 1101 1102 1104 | Essential · Low |

## Desktop, devices, network and clock

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [Desktop lock and unlock](20-source-inventory.md) · Client | Audit Other Logon/Logoff Events (S). Interactive desktop. Compare session ID | Security · 4800 4801 | Essential · Low |
| [System time](20-source-inventory.md) · Any | Review Audit Security State Change. 4616 recorded independently of subcategory | Security · 4616 | Essential · Low |
| [NetworkProfile](20-source-inventory.md) · Applicable endpoint | Check installed Admin or Operational channel. Resolve local channel name and check feature state | *NetworkProfile* · 10000 10001 | Extended · Medium |
| [WLAN-AutoConfig](20-source-inventory.md) · Applicable endpoint | Check installed Admin or Operational channel. Resolve local channel name and check feature state | *WLAN-AutoConfig* · 8001 8002 8003 | Extended · Medium |
| [User Device Registration](20-source-inventory.md) · Applicable endpoint | Check installed Admin or Operational channel. Resolve local channel name and check feature state | *User Device Registration* · By join path | Extended · Medium |
| [HelloForBusiness](20-source-inventory.md) · Applicable endpoint | Check installed Admin or Operational channel. Resolve local channel name and check feature state | *HelloForBusiness* · By method | Extended · Medium |
| [AAD](20-source-inventory.md) · Applicable endpoint | Check installed Admin or Operational channel. Resolve local channel name and check feature state | *AAD* · By provider | Extended · Medium |
| [Kernel-PnP](20-source-inventory.md) · Applicable endpoint | Check installed Admin or Operational channel. Resolve local channel name and check feature state | *Kernel-PnP* · By instance | Extended · Medium |
| [DriverFrameworks-UserMode](20-source-inventory.md) · Applicable endpoint | Check installed Admin or Operational channel. Resolve local channel name and check feature state | *DriverFrameworks-UserMode* · By driver | Extended · Medium |
| [Time-Service](20-source-inventory.md) · Applicable endpoint | Check installed Admin or Operational channel. Resolve local channel name and check feature state | *Time-Service* · By provider | Extended · Medium |
| [Windows Firewall With Advanced Security](20-source-inventory.md) · Applicable endpoint | Check installed Admin or Operational channel. Resolve local channel name and check feature state | *Windows Firewall With Advanced Security* · By provider | Extended · Medium |

## AD accounts, groups and policy

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [AD user](02-domain-controller.md) · DC | Audit User Account Management (SF). Create, enable, disable, delete, change, rename | Security · 4720 4722 4725 4726 4738 4781 | Essential · Low |
| [AD password](02-domain-controller.md) · DC | Audit User Account Management (SF). Change, reset, lock, unlock. Check outcome | Security · 4723 4724 4740 4767 | Essential · Low |
| [AD computer](02-domain-controller.md) · DC | Audit Computer Account Management (S). Inspect reuse of existing object | Security · 4741 4742 4743 | Essential · Low |
| [AD global group](02-domain-controller.md) · DC | Audit Security Group Management (S). Group SID and member SID | Security · 4727 4728 4729 4730 4737 | Essential · Low |
| [Domain local group](02-domain-controller.md) · DC | Audit Security Group Management (S). Workstation local group records on workstation | Security · 4731 4732 4733 4734 4735 | Essential · Low |
| [Universal group](02-domain-controller.md) · DC | Audit Security Group Management (S). Verify scope and affected domain | Security · 4754 4755 4756 4757 4758 | Essential · Low |
| [AD trusts](02-domain-controller.md) · DC | Audit Authentication Policy Change (S). Trust and domain policy changes | Security · 4706 4707 4713 4716 4739 | Essential · Low |
| [User rights](02-domain-controller.md) · Affected host | Audit Authorization Policy Change (S). Inspect principal and assigned privilege | Security · 4704 4705 | Essential · Low |
| [Audit policy](02-domain-controller.md) · Affected host | Audit Audit Policy Change (S). 4719 independent of setting | Security · 4719 | Essential · Low |

## AD object access and changes

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [AD attribute](03-directory-objects.md) · DC | Audit Directory Service Changes (S). SACL on exact object and property | Security · 5136 | Essential · Medium |
| [AD lifecycle](03-directory-objects.md) · DC | Audit Directory Service Changes (S). Parent and object SACLs depend on operation | Security · 5137 5138 5139 5141 | Extended · Medium |
| [AD rights](03-directory-objects.md) · DC | Audit Directory Service Access (SF). SACL selects actor, right and outcome | Security · 4662 | Extended · High |

## Directory scope and replication

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [AD policy object](09-directory-scope.md) · DC | Audit Directory Service Changes (S). GPO version and gPLink SACL plus file audit | Security · 5136 | Extended · Medium |
| [AD service identity](09-directory-scope.md) · DC | Audit Directory Service Changes (S). SPN or delegation attribute SACL | Security · 5136 | Essential · Medium |
| [Distribution group](09-directory-scope.md) · DC | Audit Distribution Group Management (S). Scope selects ID family | Security · 4744–4748 4749–4753 4759–4763 | Extended · Low |
| [Other accounts](09-directory-scope.md) · DC | Audit Other Account Management Events (S). Special account operations | Security · 4782 4793 | Extended · Low |
| [Replication](09-directory-scope.md) · DC | Audit Directory Service Replication (SF). Two controllers and replication activity | Security · 4932 4933 | Extended · Medium |
| [Detailed replication](09-directory-scope.md) · DC | Audit Detailed Directory Service Replication (SF). Short window on selected controller | Security · 4928–4931 4934–4937 | Diagnostic · High |
| [Privilege use](09-directory-scope.md) · Any | Audit Sensitive Privilege Use (SF). Actual privileged operation required | Security · 4673 4674 | Extended · High |

## NTDS and LDAP

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [NTDS](10-ntds-ldap.md) · DC | NTDS diagnostic category. Raise one level for one issue | Directory Service · By category | Diagnostic · High |
| [LDAP binds](10-ntds-ldap.md) · DC | 16 LDAP Interface Events = 2. Summary depends on policy. 2889 per client | Directory Service · 2886 2887 2888 2889 | Extended · Medium |
| [LDAP channel binding](10-ntds-ldap.md) · DC | 16 LDAP Interface Events = 2. TLS, CBT policy and update level | Directory Service · 3039 3040 3041 3074 3075 | Extended · Medium |
| [LDAP searches](10-ntds-ldap.md) · DC | 15 Field Engineering = 5. Query thresholds and short window | Directory Service · 1644 | Diagnostic · High |

## AD FS and Web Application Proxy

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [AD FS credentials](05-adfs-auditing.md) · AD FS node | Audit Application Generated (SF). SeAuditPrivilege, both audit flags and audit level | Security · 1202 1203 | Essential · Medium |
| [AD FS token](05-adfs-auditing.md) · AD FS node | Audit Application Generated (SF). Same four controls and token request | Security · 1200 1201 | Essential · Medium |
| [AD FS password](05-adfs-auditing.md) · AD FS node | Audit Application Generated (SF). Same controls and password change endpoint | Security · 1204 1205 | Extended · Low |
| [AD FS sign-out](05-adfs-auditing.md) · AD FS node | Audit Application Generated (SF). Same controls and federated sign-out | Security · 1206 1207 | Extended · Medium |
| [AD FS lockout](05-adfs-auditing.md) · AD FS node | Audit Application Generated (SF). Extranet Smart Lockout Log-Only or Enforce and AD FS audits | Security · 1210 | Essential · Low |
| [AD FS admin](05-adfs-auditing.md) · AD FS node | Admin events. Check selected service levels | AD FS/Admin · 364 and service events | Essential · Low |
| [AD FS trace](05-adfs-auditing.md) · AD FS node | Temporary tracing. Short window, protect data | AD FS Tracing/Debug · Activity ID | Diagnostic · High |
| [WCF tracing](05-adfs-auditing.md) · AD FS node | Review service trace settings. Back up service config and plan restart | trace:WCF · Trace records | Diagnostic · High |
| [Web Application Proxy](05-adfs-auditing.md) · WAP | Proxy Admin channel. External path must traverse proxy | *WebApplicationProxy* · By provider | Essential · Medium |

## Kerberos, NTLM and logons

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [Kerberos initial](06-authentication.md) · DC | Audit Kerberos Authentication Service (SF). No generated 4772. Check status | Security · 4768 4771 | Essential · Medium |
| [Service ticket](06-authentication.md) · DC | Audit Kerberos Service Ticket Operations (SF). No generated 4773. Cache may avoid request | Security · 4769 4770 | Essential · High |
| [NTLM validation](06-authentication.md) · Account authority | Audit Credential Validation (SF). Domain account on DC. Local on target | Security · 4776 | Essential · Medium |
| [Logon](06-authentication.md) · Target | Audit Logon (SF). 4648 on explicit credential caller | Security · 4624 4625 4648 | Essential · High |
| [Logoff](06-authentication.md) · Target | Audit Logoff (S). Join same host and logon ID | Security · 4634 4647 | Extended · Medium |
| [Special logon](06-authentication.md) · Target | Audit Special Logon (S). Privileges assigned to session | Security · 4672 | Essential · Medium |
| [Locked logon](06-authentication.md) · Target | Audit Account Lockout (F). Review locked status and DC 4740 separately | Security · 4625 | Essential · Low |
| [NTLM client](06-authentication.md) · Client | Outgoing NTLM traffic to remote servers. Audit all, no deny | NTLM/Operational · 8001 + 4020 4021 on supported newer builds | Extended · Medium |
| [NTLM server](06-authentication.md) · Server | Audit Incoming NTLM Traffic. Enable auditing for all accounts | NTLM/Operational · 8002 + 4022 4023 on supported newer builds | Extended · Medium |
| [NTLM domain](06-authentication.md) · DC | Audit NTLM authentication in this domain. Enable all. Inspect actual emitting machine and message | NTLM/Operational · 8003 8004 + 4032 4033 on supported newer builds | Extended · Medium |

## Authentication and policy diagnostics

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [Kerberos client](11-auth-traces.md) · Client | LogLevel. Short trace window | System · Kerberos errors | Diagnostic · High |
| [KDC](11-auth-traces.md) · DC | KDC diagnostics. Discover KDC logs and current flags | *Kerberos* · Build-specific | Diagnostic · High |
| [Netlogon](11-auth-traces.md) · DC or member | Netlogon debug. Record original DBFlag | file:Netlogon.log · Text | Diagnostic · High |
| [Group Policy](11-auth-traces.md) · Member | Group Policy processing. Compare winning GPO | GroupPolicy/Operational · Activity ID | Essential · Medium |
| [Group Policy debug](11-auth-traces.md) · Member | GPSvcDebugLevel. Create restricted diagnostic folder | file:gpsvc.log · Text | Diagnostic · High |
| [Schannel](11-auth-traces.md) · TLS endpoint | EventLogging. Choose severity bits | System · Schannel provider | Diagnostic · Medium |

## Certificate services

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [CA requests](12-certificates.md) · CA | Audit Certification Services (SF). CA AuditFilter 4 | Security · 4886 4887 4888 4889 | Essential · Medium |
| [CA revocation](12-certificates.md) · CA | Audit Certification Services (SF). CA AuditFilter 8 | Security · 4870 4871 4872 | Essential · Low |
| [CA changes](12-certificates.md) · CA | Audit Certification Services (SF). CA security 16, configuration 64 | Security · 4882 4885 4890 4891 4892 | Essential · Low |
| [CA lifecycle](12-certificates.md) · CA | Audit Certification Services (SF). Start/stop 1, backup and restore 2 | Security · 4880 4881 4876–4879 | Essential · Low |
| [CA keys](12-certificates.md) · CA | Audit Certification Services (SF). Archived key 32. Check import separately | Security · 4883 4884 | Essential · Low |
| [CA templates](12-certificates.md) · CA | Audit Certification Services (SF). Template load, publication and additional CA settings | Security · 4898 4899 4900 | Extended · Low |
| [Template in AD](12-certificates.md) · DC | Audit Directory Service Changes (S). Configuration partition template SACL | Security · 5136 | Essential · Low |
| [Certificate validation](12-certificates.md) · Client | CAPI2 Operational. Client must build a chain | CAPI2/Operational · Chain events | Diagnostic · High |
| [Enrollment](12-certificates.md) · Client | Certificate enrollment channels. Policy and template eligibility | *CertificateServicesClient* · By provider | Extended · Medium |
| [Key operations](12-certificates.md) · Key host | Provider-specific key auditing. Provider and key storage matter | Security · 5058 5059 where supported | Extended · Medium |

## Processes, tasks, PowerShell and Sysmon

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [Process](07-more-sources.md) · Any | Audit Process Creation (S). Separate command-line policy | Security · 4688 | Essential · High |
| [Process exit](07-more-sources.md) · Any | Audit Process Termination (S). Pair with start and time | Security · 4689 | Extended · High |
| [Service install](07-more-sources.md) · Server | Audit Security System Extension (S). Compare system service event | Security · 4697 | Essential · Low |
| [Service state](07-more-sources.md) · Server | Service Control Manager. Inspect service path and state | System · 7045 7040 7036 | Essential · Medium |
| [Task change](07-more-sources.md) · Any | Audit Other Object Access Events (SF). Definition and task path | Security · 4698–4702 | Essential · Low |
| [Task execution](07-more-sources.md) · Any | Task history. Enable history if disabled | TaskScheduler/Operational · 100 102 200 201 | Extended · Medium |
| [PS modules](07-more-sources.md) · Any | Turn on Module Logging. Choose module names | PowerShell/Operational · 4103 | Extended · High |
| [PS script block](07-more-sources.md) · Any | Turn on PowerShell Script Block Logging. New shell and multipart reconstruction | PowerShell/Operational · 4104 | Essential · High |
| [PS invocation](07-more-sources.md) · Any | Log invocation start and stop. Script Block Logging option | PowerShell/Operational · 4105 4106 | Diagnostic · High |
| [PS transcript](07-more-sources.md) · Any | Turn on PowerShell Transcription. Restricted directory and headers | file:Transcripts · Text | Extended · High |
| [PowerShell 7](07-more-sources.md) · Any | PowerShell Core policy. Install provider, check separate policy | PowerShellCore/Operational · 4103 4104 | Essential · High |
| [Sysmon processes](07-more-sources.md) · Any | ProcessCreate and FileCreate filters. Compatible installed schema | Sysmon/Operational · 1 11 16 | Extended · High |
| [Sysmon Registry](07-more-sources.md) · Any | RegistryEvent rules. Selected Registry paths | Sysmon/Operational · 12 13 14 | Extended · Medium |
| [Sysmon WMI](07-more-sources.md) · Any | WmiEvent rules. Permanent registration, no backfill | Sysmon/Operational · 19 20 21 | Extended · Low |
| [Sysmon DNS](07-more-sources.md) · Any | DnsQuery rule. Name must match filter | Sysmon/Operational · 22 | Extended · High |

## WMI, RDP, network access and firewall

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [WMI activity](13-remote-access.md) · Managed host | WMI Activity. Provider activity, errors or registrations | WMI-Activity/Operational · 5857 5858 5859–5861 | Extended · Medium |
| [WMI trace](13-remote-access.md) · Managed host | Short trace. Hidden analytic channel | WMI-Activity/Trace · Trace records | Diagnostic · High |
| [WMI namespace](13-remote-access.md) · Managed host | Object access and namespace auditing. Namespace SACL, verify object server | Security · 4662 where supported | Extended · Medium |
| [WinRM](13-remote-access.md) · Client and server | WS-Management. DCOM uses another path | WinRM/Operational · By operation | Extended · Medium |
| [RDP session](13-remote-access.md) · RDP host | Audit Other Logon/Logoff Events (SF). Inspect session and client | Security · 4778 4779 | Essential · Low |
| [RDP authentication](13-remote-access.md) · RDP host | RemoteConnectionManager. Compare 4624 type 10 and NLA | TerminalServices-RemoteConnectionManager/Operational · 1149 | Essential · Medium |
| [RDP desktop](13-remote-access.md) · RDP host | LocalSessionManager. Session ID and user | TerminalServices-LocalSessionManager/Operational · 21 23 24 25 | Essential · Medium |
| [RDP transport](13-remote-access.md) · RDP host | RdpCoreTS. TCP or UDP path | *RdpCoreTS* · By transport | Extended · Medium |
| [RDP client](13-remote-access.md) · Client | RDP client activity. ClientActiveXCore where installed | *RDPClient* · By provider | Extended · Medium |
| [RD Gateway](13-remote-access.md) · Gateway | Gateway Operational. Request crosses gateway | *TerminalServices-Gateway* · By policy | Essential · Medium |
| [NPS](13-remote-access.md) · NPS | Audit Network Policy Server (SF). Policy result and reason | Security · 6272 6273 | Essential · Medium |
| [RADIUS accounting](13-remote-access.md) · NPS | NPS Accounting wizard. Enable request and accounting records | file:NPS accounting · Text or SQL | Extended · Medium |
| [VPN](13-remote-access.md) · RRAS and client | Remote access channels. Compare RRAS and NPS decision | *RasClient* · By provider | Essential · Medium |
| [Firewall traffic](13-remote-access.md) · Any | Audit Filtering Platform Connection (SF). Allow and block events can flood Security | Security · 5156 5157 | Diagnostic · High |
| [Packet drop](13-remote-access.md) · Any | Audit Filtering Platform Packet Drop (F). Check direction and protocol | Security · 5152 | Diagnostic · High |
| [Firewall rules](13-remote-access.md) · Any | Audit MPSSVC Rule-Level Policy Change (S). Rule source and active profile matter | Security · 4946 4947 4948 | Essential · Low |
| [Firewall file](13-remote-access.md) · Any | Log dropped or allowed packets. Profile-specific path and service ACL | file:pfirewall.log · Text | Extended · High |

## Registry, files, shares and devices

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [Registry](16-registry-files.md) · Any | Audit Registry (SF). Key SACL, Set Value, view and operation | Security · 4657 4656 4660 4670 | Extended · Medium |
| [NTFS files](16-registry-files.md) · File host | Audit File System (SF). File or folder SACL and inheritance | Security · 4656 4663 4660 4670 | Extended · Medium |
| [Handles](16-registry-files.md) · File host | Audit Handle Manipulation (SF). Object audit and applicable access policy | Security · 4658 4690 | Diagnostic · High |
| [Global objects](16-registry-files.md) · Any | Global Object Access Auditing. Global SACL plus File System or Registry policy | Security · 4657 4663 as applicable | Extended · High |
| [SMB share](16-registry-files.md) · File host | Audit File Share (SF). Network share access or administration | Security · 5140 5142 5143 5144 | Essential · Medium |
| [SMB path](16-registry-files.md) · File host | Audit Detailed File Share (SF). Share check, compare NTFS result | Security · 5145 | Extended · High |
| [SMB service](16-registry-files.md) · Client and server | SMB operational and security logs. Match client and server time | *SMB* · By provider | Extended · Medium |
| [USB or device](16-registry-files.md) · Endpoint | Audit Plug and Play Events (S). Recognized device may not be storage | Security · 6416 | Extended · Low |
| [Removable media](16-registry-files.md) · Endpoint | Audit Removable Storage (SF). Device class must qualify | Security · 4663 4656 | Extended · High |

## DNS and DHCP

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [DNS zone](17-dns-dhcp.md) · DNS | DNS Audit. Zone and update type | DNSServer/Audit · 515–520 | Essential · Medium |
| [DNS resolver](17-dns-dhcp.md) · DNS | DNS Analytical. Short trace, read closed ETL | DNSServer/Analytical · 257–264 | Diagnostic · High |
| [DNS transfers](17-dns-dhcp.md) · DNS | DNS Analytical. IXFR, AXFR and notifications | DNSServer/Analytical · 265–276 | Diagnostic · High |
| [DNS debug](17-dns-dhcp.md) · DNS | Packet debug file. IP filter, packet directions, rollover | file:dns.log · Text | Diagnostic · High |
| [DNS client](17-dns-dhcp.md) · Client | Client Operational. Check cache and chosen resolver | DNS-Client/Operational · 3008 where present | Extended · High |
| [DHCP leases](17-dns-dhcp.md) · DHCP | DHCP audit logging. Text codes, daily rotation | file:DhcpSrvLog-*.log · 10 11 12 30 31 32 | Essential · Medium |
| [DHCP changes](17-dns-dhcp.md) · DHCP | Admin and Operational. Check authorization and scope | *DHCP* · By operation | Essential · Low |
| [DHCP failover](17-dns-dhcp.md) · Both partners | Failover state. Compare old and new state | *DHCP* · 20252 20253 examples | Essential · Low |
| [DHCP client](17-dns-dhcp.md) · Client | Client DHCP logs. DHCP-enabled adapter | *DHCP* · By provider | Extended · Medium |

## Other Windows services and applications

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [IIS](18-server-sources.md) · Web server | W3C site logging. Select fields and rollover | file:W3SVC · HTTP status | Essential · High |
| [IIS trace](18-server-sources.md) · Web server | Failed Request Tracing. Rule for HTTP 404 | trace:FREB XML · Per request | Diagnostic · High |
| [Defender](18-server-sources.md) · Endpoint | Antivirus Operational. Verify active product | Windows Defender/Operational · 1000 1001 1116 1117 5007 | Essential · Medium |
| [AppLocker](18-server-sources.md) · Endpoint | Audit only by collection. Rule set and Application Identity | *AppLocker* · 8003 8006 8004 8007 | Extended · Medium |
| [App Control](18-server-sources.md) · Endpoint | Audit mode policy. Verify active policy ID | CodeIntegrity/Operational · 3076 3077 3089 3099 | Essential · Medium |
| [BitLocker](18-server-sources.md) · Endpoint | Management channels. Volume protection status | *BitLocker* · By provider | Essential · Low |
| [LAPS backup](18-server-sources.md) · Endpoint | Windows LAPS policy. Updated build with Windows LAPS | LAPS/Operational · 10003 10004 10005 10018 10029 | Essential · Low |
| [LAPS read](18-server-sources.md) · DC | Audit Directory Service Access (SF). Set-LapsADAuditing on specific OU | Security · 4662 | Essential · Low |
| [Printing](18-server-sources.md) · Print server | PrintService Operational. Job sent to that server | PrintService/Operational · 307 | Extended · Medium |
| [BITS](18-server-sources.md) · Client | BITS Client Operational. Check service and job identity | Bits-Client/Operational · Job records | Extended · Medium |
| [Windows Update](18-server-sources.md) · Any | Update client logs. Compare WindowsUpdateClient/Operational | System · 19 20 | Essential · Medium |
| [Hyper-V](18-server-sources.md) · VM host | VMMS and Worker. Host and VM ID | *Hyper-V* · By provider | Extended · Medium |
| [Clustering](18-server-sources.md) · Cluster node | FailoverClustering. Compare all nodes and cluster logs | System · 1135 | Essential · Low |
| [Entra Connect](18-server-sources.md) · Sync server | Sync Operations and Application. Active vs staging server | Application · By connector | Essential · Medium |
| [Exchange mailbox](18-server-sources.md) · Exchange | Mailbox auditing. Mailbox and logon type | app:Mailbox audit · Action | Extended · Medium |
| [Exchange admin](18-server-sources.md) · Exchange | Admin audit filters. Organization-level settings | app:Admin audit · Cmdlet | Essential · Low |
| [Exchange SMTP](18-server-sources.md) · Exchange | ProtocolLoggingLevel Verbose. Connector and transport role | file:SMTP logs · SMTP codes | Diagnostic · High |
| [SQL Server](18-server-sources.md) · SQL instance | SQL Server Audit. Active audit and specification | app:sqlaudit · Action ID | Essential · Medium |
| [SQL trace](18-server-sources.md) · SQL instance | Extended Events. Database filter and file cap | trace:xel · sql_batch_completed | Diagnostic · High |

## Forwarding

| Source and host | Control and extra condition | Channel and records | Class and volume |
|---|---|---|---|
| [Forwarding](08-delivery.md) · Collector | WEF subscription. Source permission and XML query | ForwardedEvents · Selected IDs | Essential · Medium |
| [Forwarding health](08-delivery.md) · Source and WEC | Forwarding and collector logs. Also check EventCollector channels | *Forward* · Subscription status | Essential · Low |

## Maintain the table

Edit the CSV in `02-windows/logging/config` first. From the repository root run `python 02-windows/logging/scripts/render-logging-table.py` and commit both the CSV and this generated page. The build checks them with `--check`.
