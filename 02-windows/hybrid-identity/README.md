# Windows Hybrid Identity

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Compare user and application sign-ins and classify the policy result. Identify the authentication path and separate a sync problem from a sign-in failure.

## Sign-in and Cloud Logs

### 1. Compare user and application sign-ins

| Sign-in type | Source | Typical event IDs | Policy result |
|---|---|---|---|
| Local account sign-in | Security log, Windows 11 | 4624 (LogonType 3 or 2) | Local policy only |
| Domain account sign-in | Security log, DC | 4624 (LogonType 3) | Kerberos or NTLM |
| Microsoft Entra ID (cloud) | Microsoft Entra sign-in logs | 300030, 300031, thereabouts | Cloud policy, Conditional Access |
| Federated sign-in (AD FS) | AD FS event log | 1200, 1201, 1202, 1203 | Federation trust, token issuance |

### 2. Classify the policy result

| Result | Description | Next action |
|---|---|---|
| Success | Sign-in completed as expected | Record and move on |
| Failure - invalid credentials | Wrong password or UPN | Verify credentials, check for lockout |
| Failure - Conditional Access blocked | Policy denied the sign-in | Review Conditional Access policy, exception required |
| Failure - MFA required | Multi-factor authentication not completed | Complete MFA, add trusted device |
| Failure - sync problem | Identity not synced from on-premises | Check Azure AD Connect, synchronization service |
| Failure - account disabled | Account disabled in AD or Entra | Enable the account, verify synced state |

### 3. Identify the authentication path

```powershell
# Check sign-in details from Entra ID
Get-MgSignIn -UserId 'user@lab.example' -All -Top 1 | Select-Object CreatedDateTime, Status, Location, ConditionalAccessStatus

# Check federation sign-in from AD FS
Get-EventLog -LogName 'AD FS/Admin' -InstanceId 1200 -After (Get-Date).AddHours(-1) | Select-Object TimeGenerated, EventID, %Message
```

### 4. Separate a sync problem from a sign-in failure

```powershell
# Check Azure AD Connect sync status
Get-ADSyncConnector -ErrorAction Stop | Select-Object ConnectorName, State, LastSync

# Check for sync errors
Get-ADSyncError | Where-Object { $_.Status -eq 'Error' } | Select-Object Error, ErrorCategory, SourceObject

# If sync errors exist, resolve them before assuming a sign-in failure is due to policy
```

### 5. Troubleshoot common hybrid identity problems

| Problem | Likely cause | Fix |
|---|---|---|
| User signs in locally but not to Entra ID | Azure AD Connect not running or configured | Start and configure Azure AD Connect |
| Sign-in shows "account disabled" | Account disabled in on-premises AD, sync propagated | Enable in on-premises AD, wait for sync |
| Conditional Access blocks sign-in | Policy requires MFA or device compliance | Complete requirement or add exception |
| Federated sign-in fails with 1200 | Token issuance failure in AD FS | Check AD FS event log, certificate, trust relationship |

## Sources and next steps

- [Hybrid identity](../../hybrid-identity/docs/01-signin-and-cloud-logs.md] · [Windows course map](../../overview/docs/01-course-map.md] · [Windows logging book](../../logging/docs/README.md]
