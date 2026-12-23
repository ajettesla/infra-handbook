# Windows Hybrid Identity: On-Premises to Cloud

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

This chapter provides a complete guide to Windows hybrid identity, from following an identity from on-premises AD to a cloud application to deciding which identity and scope matter. Learn how to distinguish cloud-only users, synchronized users, guests and guests, and how to locate the identity decision across sync paths and audit planes.

## 1. Follow an Identity from AD to a Cloud Application

### Goal

Follow an identity from on-premises Active Directory to a cloud application. Microsoft Entra ID is the current name for Azure AD. A tenant [an organization's cloud directory boundary] can contain cloud-only users, synchronized users, guests, groups, devices and workload identities. An on-premises domain controller handles Windows directory protocols. Microsoft Entra Domain Services provides a separate managed domain for compatible workloads. Distinguish these systems before investigating a missing sign-in.

### 1.1 Decide Which Identity and Scope Matter

| Decision | Inspect in the test tenant | Evidence |
|---|---|---|
| **Human access** | Account type, home and resource tenant, direct and group assignments, invitation status | Compare immutable object IDs. A guest's UPN and displayed email may differ |
| **Administration** | Entra directory roles, administrative units, Azure resource roles and scope | A tenant role differs from a subscription assignment. Check the actual operation and scope |
| **Privileged access** | Privileged Identity Management (PIM), eligibility, activation time, approval and access reviews | Compare assignments with time-limited activation and review results |
| **Application** | App registrations hold application definitions. Enterprise applications show local service principals | Record tenant ID, application/client ID and service principal object ID separately |
| **Workload** | A managed identity lets an Azure resource access other services without a manually distributed secret | Check resource identity and role assignments. Recreating a system-assigned identity can change its object ID |
| **Permissions** | Delegated access operates with a signed-in user. Application access works as a workload | Identify consent, scopes or app roles and the requested API. Token issuance cannot prove resource access |
| **User conditions** | Authentication methods, MFA, Conditional Access, Identity Protection risk and device compliance | Review evaluated policies and individual authentication steps. A prior session can satisfy a requirement |

For a lab use an authorized test tenant and a low-privilege reader. Review a test user and one enterprise application. Compare assigned user, requested resource, sign-in result and application audit. If evaluating Conditional Access, use What If and report-only on a pilot group first. Preserve emergency access. Do not enable tenant-wide restrictions during a logging test.

### 1.2 Check the Windows Device

```powershell
whoami.exe /upn
dsregcmd.exe /status
Get-WinEvent -ListLog '*AAD*','*User Device Registration*','*HelloForBusiness*' -Force -ErrorAction Continue |
    Select-Object LogName,IsEnabled,RecordCount
```

Run in the actual signed-in user context. Keep the output private. DomainJoined and AzureAdJoined together can indicate hybrid join. AzureAdJoined without DomainJoined is consistent with cloud join. WorkplaceJoined is a user registration state. Review tenant and device IDs, device authentication status and AzureAdPrt [primary refresh token state] separately. A joined device need not be compliant, and a signed-in user need not have working SSO.

### 1.3 Locate the Identity Decision

| Path | What actually occurs | When an event seems missing |
|---|---|---|
| **Connect Sync** | Local sync engine imports, applies mapping and exports | Check active vs staging server, scope, connector run history and export errors |
| **Cloud Sync** | Cloud provisioning service uses local provisioning agents | Review agent health, configuration assignment, scoping and provisioning logs |
| **Password hash synchronization** | Cloud checks a derived representation synchronized from AD | Check last password synchronization separately from object synchronization. A fresh on-premises 4624 is not required for each cloud sign-in |
| **Pass-through authentication** | Local agents validate applicable sign-ins against the directory | Check available agents, network, DC decision and tenant correlation |
| **Federation** | Tenant redirects to the configured issuer | Compare [AD FS and proxy records](../../logging/docs/00-index.md#66-ad-fs-sign-in-and-token-auditing) with Entra sign-in and downstream app records |
| **Seamless SSO** | Eligible intranet clients can use integrated sign-in | Check domain connectivity, browser policy, device state and real authentication method |

Synchronization and authentication are independent choices. Before provisioning, inventory matching identifiers, verified UPN suffix, OU scope, duplicate objects and source of authority. Grant the connector only required permissions. Use one disposable synced user. Record a harmless attribute already included in the mapping, change it once in the authoritative directory, follow the [sync run](../../logging/docs/00-index.md#632-entra-connect-sync-operations), verify the target value and restore the source. A filtered attribute is a useful negative control.

### 1.4 Password Writeback

Password writeback sends eligible cloud password changes back to AD and has separate permissions. For cloud groups provisioned to AD review current Cloud Sync support and migration from the retired Connect Sync group writeback v2 preview. Verify group scope, supported memberships and destination OU. Device synchronization depends on join design. Do not infer device provisioning from a successfully synchronized user. For Defender for Identity verify sensor support for each role, connectivity, service permissions, monitoring health and event prerequisites.

## 2. Locate the Correct Audit Plane

| Activity | Source to query | Important fields |
|---|---|---|
| **Human interactive or background action** | Entra → Monitoring & health → Sign-in logs, interactive and non-interactive tabs | User, app, resource, client IP, device, status, correlation ID, authentication and Conditional Access detail |
| **Workload authentication** | Service principal and managed identity sign-in views | Service principal ID, resource, app ID and credential detail where present |
| **Directory changes** | Entra Audit logs | Initiated by, target resources, modified properties, result |
| **Provisioning** | Provisioning logs and sync history | Job, action, source, target, skipped reason and error |
| **Identity risk** | Risky users and risk detections | Detection time vs activity time, type, risk state and remediation |
| **Azure resources** | Azure Activity Log for management operations, resource diagnostic logs for data operations | Subscription, caller, operation, resource ID, result and correlation ID |
| **Mail, files and collaboration** | Microsoft Purview Audit [unified audit search], including Exchange Online, SharePoint and Teams activities | Workload, operation, user, object, time and available client context |
| **Device management** | Intune admin center audit logs and device policy reports | Actor, assignment and actual device status |
| **Security findings** | Microsoft Defender XDR incidents, alerts and [hunting tables](../../collection/docs/17-sysmon-and-defender.md) | Alert and device IDs plus original evidence |

In Entra diagnostic settings select available categories for an authorized lab destination. Choose Log Analytics for interactive KQL, Event Hubs for streaming, or storage for retention. Azure Monitor settings for a subscription or individual resource have their own scope. Check licensing, required permissions, region and cost. A new export may have no historical backlog.

### Kusto Query Examples

```kusto
SigninLogs
| where TimeGenerated > ago(1h)
| summarize Attempts=count(), Users=dcount(UserId) by AppDisplayName, ResultType, bin(TimeGenerated, 10m)
| order by TimeGenerated desc
```

This query uses a Log Analytics workspace receiving interactive sign-ins. Check AuditLogs, AADNonInteractiveUserSignInLogs, AADServicePrincipalSignInLogs and AADManagedIdentitySignInLogs separately when available. For Microsoft Graph, supported read endpoints include `/v1.0/auditLogs/signIns` and `/v1.0/auditLogs/directoryAudits`. Use approved least-privilege access, time filters, pagination and throttling handling. For Google SecOps verify the actual source-specific feed, raw event, parsed actor and result. Do not route Azure resource events and Entra sign-ins through one assumed parser.

## Sources and Next Steps

- [Application objects and service principals](https://learn.microsoft.com/en-us/entra/identity-platform/app-objects-and-service-principals)
- [Choose hybrid authentication](https://learn.microsoft.com/en-us/entra/identity/hybrid/connect/choose-ad-authn)
- [Group provisioning with Cloud Sync](https://learn.microsoft.com/en-us/entra/identity/hybrid/group-writeback-cloud-sync)
- [Entra diagnostic destinations](https://learn.microsoft.com/en-us/entra/identity/monitoring-health/concept-diagnostic-settings-logs-options)
- [Reporting API access](https://learn.microsoft.com/en-us/entra/identity/monitoring-health/howto-configure-prerequisites-for-reporting-api)
- [Defender for Identity deployment](https://learn.microsoft.com/en-us/defender-for-identity/deploy/prerequisites)
- [Windows course map](../../overview/docs/01-course-map.md] · [Windows logging book](../../logging/docs/00-index.md)

---

*This chapter provides comprehensive coverage of Windows hybrid identity, consolidating sign-in path investigation, identity decision location and audit plane selection into one complete guide for administrators connecting on-premises AD to cloud applications.*