# Windows

[67-module Windows course map](01-course-map.md) · [KVM and GNS3](../../labs/docs/20-enterprise-network.md) · [Detection cases](../../detections/docs/01-catalogue.md) · [Investigation guide](../../forensics/docs/01-evidence.md)

**[PowerShell book](../../powershell/docs/00-index.md)** · [First command](../../powershell/docs/00-index.md#11-ask-one-question) · [Services](../../services/docs/01-service-identity.md) · [Scheduled reports](../../scheduled-tasks/docs/01-task-history.md) · [Shell logging](../../powershell/docs/00-index.md#92-find-the-right-powershell-log)

**[Windows networking book](../../networking/docs/00-index.md)** · [First connection](../../networking/docs/00-index.md#13-make-one-connection-and-watch-it-close) · [Ports](../../networking/docs/00-index.md#65-map-requests-to-the-right-destination) · [Network evidence](../../networking/docs/00-index.md#part-9-network-evidence)

**[Windows logging book](../../logging/docs/00-index.md)** · [Settings by event ID](../../logging/docs/00-index.md#72-windows-logging-settings-by-event-id) · [AD DS](../../logging/docs/00-index.md#62-ad-accounts-computers-and-groups) · [AD FS](../../logging/docs/00-index.md#66-ad-fs-sign-in-and-token-auditing) · [Test delivery](../../logging/docs/00-index.md#56-prove-delivery-from-source-to-detection)

Build a Windows Server 2022 and Windows 11 lab in stages. Start with a local sign-in and a process event. Then trace one user's request across a domain controller, a file server and a log collector.

## Reading order

- **One computer** — start with [server basics](../../basics/docs/01-server-basics.md), [PowerShell from your first command](../../powershell/docs/00-index.md) and [event logging](../../logging/docs/00-index.md#21-find-your-first-windows-event). The first Registry and task exercises also work on one machine.
- **Domain lab** — assign the [server address](../../networking/docs/00-index.md#33-set-the-first-server-address), [create the forest](../../active-directory/docs/09-active-directory.md), then return to DHCP authorization and client enrollment. Add FS01 before testing group permissions on a share.
- **Security monitoring** — choose the [audit settings](../../logging/docs/00-index.md#75-audit-settings-by-role) that match your server role. Compare [raw events](../../logging/docs/00-index.md#81-read-xml-and-follow-a-session) with their [forwarded copies](../../collection/docs/16-sysmon-and-forwarding.md).
- **Investigation practice** — use the [workbook](../../labs/docs/19-investigation-workbook.md) to distinguish failed authentication, denied access and missing logs.

The examples use an isolated network and disposable identities. Review commands before applying them. These drafts still need a live Windows lab test.

## Guides

### Getting started

| # | Guide | What you will do | Status |
|---|---|---|---|
| 01 | [Server editions and first lab](../../basics/docs/01-server-basics.md) | Select a Windows edition and prepare an isolated Windows Server 2022 lab on KVM. | draft |
| 02 | [Boot and performance](../../internals/docs/02-boot-and-performance.md) | Locate a startup problem and connect a running service to its process, CPU, memory and disk activity. | draft |
| 03 | [PowerShell and automation](../../powershell/docs/00-index.md) | Work with PowerShell objects, read named XML fields and verify a two-channel report. | Local report checked |
| 04 | [First Windows event](../../logging/docs/00-index.md#21-find-your-first-windows-event) | Read an existing System event in PowerShell and Event Viewer. | draft |

### Local administration

| # | Guide | What you will do | Status |
|---|---|---|---|
| 05 | [Users, groups and permissions](../../accounts/docs/05-accounts-and-permissions.md) | Create local identities and design group-based access for a file server and a managed service. | draft |
| 06 | [Storage, file systems and SMB](../../storage/docs/06-storage-and-shares.md) | Map Linux LVM concepts to Windows disks and pools, then publish a read-only share. | draft |
| 07 | [Registry, services and scheduled tasks](../../registry/docs/07-registry-services-and-tasks.md) | Observe a Registry write and verify a scheduled report under a known identity. | draft |

### Networking and identity

| # | Guide | What you will do | Status |
|---|---|---|---|
| 08 | [Windows networking book](../../networking/docs/00-index.md) | Follow a connection through DNS, DHCP, domain access, firewall decisions and packet capture. | Local exercises checked |
| 09 | [Active Directory and Group Policy](../../active-directory/docs/09-active-directory.md) | Build a forest, join a client, create users and groups, scope policy and verify changes on a DC. | draft |
| 10 | [Kerberos, NTLM and LDAP](../../authentication/docs/10-windows-authentication.md) | Trace one user from desktop sign-in to a remote service and identify where credentials were checked. | draft |
| 11 | [WMI, WinRM, RDP and SSH](../../remote-management/docs/11-remote-management.md) | Authorize scoped management access and separate host reachability from authentication and namespace rights. | draft |
| 12 | [Certificates and AD CS](../../certificates/docs/12-certificate-services.md) | Configure an isolated certification authority, issue a machine certificate and follow the request into the audit log. | draft |
| 13 | [AD FS and application sign-in](../../ad-fs/docs/13-ad-fs.md) | Trace federation from an application request through credential validation and token issuance. | draft |

### Auditing and detection

| # | Guide | What you will do | Status |
|---|---|---|---|
| 14 | [Audit settings by role](../../logging/docs/00-index.md#75-audit-settings-by-role) | Select a source machine, policy, extra audit requirement and controlled test for each event family. | draft |
| 15 | [Read XML and follow a session](../../logging/docs/00-index.md#81-read-xml-and-follow-a-session) | Connect a destination logon with share activity using named fields and a short local timeline. | draft |
| 16 | [Sysmon, forwarding and SIEM](../../collection/docs/16-sysmon-and-forwarding.md) | Compare source XML with received data in Windows Event Collector, Bindplane, Splunk or Google SecOps. | draft |

### Operations and practice

| # | Guide | What you will do | Status |
|---|---|---|---|
| 17 | [Host protection and recovery](../../security/docs/17-protection-and-recovery.md) | Pilot endpoint controls, preserve investigation evidence and test an independent restore. | draft |
| 18 | [Additional server roles and cloud identity](../../server-roles/docs/18-server-roles.md) | Follow the request and identity across IIS, RADIUS, file services and a hybrid directory. | draft |
| 19 | [Investigation workbook](../../labs/docs/19-investigation-workbook.md) | Test a complete workflow from an authorized action to its local event, collected copy and detection. | draft |

## Related

- [Linux storage and LVM](../../../01-linux/storage/docs/03-storage-and-lvm.md)
- [Scripting](../../../11-scripting/overview/docs/00-index.md)
- [Security](../../../08-security/overview/docs/00-index.md)
- [SIEM and detection engineering](../../../08-security/siem/docs/00-index.md)
