# Windows

Build a Windows Server 2022 and Windows 11 lab in stages. Start with a local sign-in and a process event. Then trace one user's request across a domain controller, a file server and a log collector.

## Reading order

- **One computer** — start with [server basics](01-server-basics.md), [PowerShell](03-powershell.md) and [event logging](04-event-logs.md). The first Registry and task exercises also work on one machine.
- **Domain lab** — assign the [server address](08-dns-dhcp-and-networking.md), [create the forest](09-active-directory.md), then return to DHCP authorization and client enrollment. Add FS01 before testing group permissions on a share.
- **Security monitoring** — choose the [audit settings](14-audit-settings.md) that match your server role. Compare [raw events](15-event-xml.md) with their [forwarded copies](16-sysmon-and-forwarding.md).
- **Investigation practice** — use the [workbook](19-investigation-workbook.md) to distinguish failed authentication, denied access and missing logs.

The examples use an isolated network and disposable identities. Review commands before applying them. These drafts still need a live Windows lab test.

## Guides

### Getting started

| # | Guide | What you will do | Status |
|---|---|---|---|
| 01 | [Server editions and first lab](01-server-basics.md) | Select a Windows edition and prepare an isolated Windows Server 2022 lab on KVM. | draft |
| 02 | [Boot and performance](02-boot-and-performance.md) | Locate a startup problem and connect a running service to its process, CPU, memory and disk activity. | draft |
| 03 | [PowerShell and automation](03-powershell.md) | Work with PowerShell objects, read named XML fields and produce a daily channel report. | draft |
| 04 | [Event logs and audit policy](04-event-logs.md) | Collect local evidence of process creation, object access and logon sessions before configuring a collector. | draft |

### Local administration

| # | Guide | What you will do | Status |
|---|---|---|---|
| 05 | [Users, groups and permissions](05-accounts-and-permissions.md) | Create local identities and design group-based access for a file server and a managed service. | draft |
| 06 | [Storage, file systems and SMB](06-storage-and-shares.md) | Map Linux LVM concepts to Windows disks and pools, then publish a read-only share. | draft |
| 07 | [Registry, services and scheduled tasks](07-registry-services-and-tasks.md) | Observe a Registry write and verify a scheduled report under a known identity. | draft |

### Networking and identity

| # | Guide | What you will do | Status |
|---|---|---|---|
| 08 | [DNS, DHCP and time](08-dns-dhcp-and-networking.md) | Configure a lab network and verify name resolution, lease assignment, DC discovery and time sources. | draft |
| 09 | [Active Directory and Group Policy](09-active-directory.md) | Build a forest, join a client, create users and groups, scope policy and verify changes on a DC. | draft |
| 10 | [Kerberos, NTLM and LDAP](10-windows-authentication.md) | Trace one user from desktop sign-in to a remote service and identify where credentials were checked. | draft |
| 11 | [WMI, WinRM, RDP and SSH](11-remote-management.md) | Authorize scoped management access and separate host reachability from authentication and namespace rights. | draft |
| 12 | [Certificates and AD CS](12-certificate-services.md) | Configure an isolated certification authority, issue a machine certificate and follow the request into the audit log. | draft |
| 13 | [AD FS and application sign-in](13-ad-fs.md) | Trace federation from an application request through credential validation and token issuance. | draft |

### Auditing and detection

| # | Guide | What you will do | Status |
|---|---|---|---|
| 14 | [Audit settings by role](14-audit-settings.md) | Select a source machine, policy, extra audit requirement and controlled test for each event family. | draft |
| 15 | [Read XML and follow a session](15-event-xml.md) | Connect a destination logon with share activity using named fields and a short local timeline. | draft |
| 16 | [Sysmon, forwarding and SIEM](16-sysmon-and-forwarding.md) | Compare source XML with received data in Windows Event Collector, Bindplane, Splunk or Google SecOps. | draft |

### Operations and practice

| # | Guide | What you will do | Status |
|---|---|---|---|
| 17 | [Host protection and recovery](17-protection-and-recovery.md) | Pilot endpoint controls, preserve investigation evidence and test an independent restore. | draft |
| 18 | [Additional server roles and cloud identity](18-server-roles.md) | Follow the request and identity across IIS, RADIUS, file services and a hybrid directory. | draft |
| 19 | [Investigation workbook](19-investigation-workbook.md) | Test a complete workflow from an authorized action to its local event, collected copy and detection. | draft |

## Related

- [Linux storage and LVM](../01-linux/03-storage-and-lvm.md)
- [Scripting](../11-scripting/00-index.md)
- [Security](../08-security/00-index.md)
- [SIEM and detection engineering](../08-security/01-siem/00-index.md)
