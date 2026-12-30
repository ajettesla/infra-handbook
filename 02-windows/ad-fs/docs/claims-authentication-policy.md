# 13.05 Claims engine, authentication and access policy

[13.04 OAuth/OIDC](oauth-oidc-appgroups.md) · [Chapter 13](ad-fs-complete.md) · [13.06 Web Application Proxy](wap-scale-network.md)

**Lab:** existing farm, dedicated relying party, authorized AD administration. Live validation pending.

## 1. How AD FS evaluates sign-in

Proving Priya controls her account is different from permitting Finance login. AD FS establishes identity, accepts relevant input, evaluates authentication and access requirements, transforms claims and issues a token. The application independently validates it and authorizes operations.

```mermaid
flowchart TD
    A["Incoming request and identity provider"] --> B["Primary authentication or SSO session"]
    B --> C["Provider acceptance and identity claims"]
    C --> D["Access and additional authentication requirements"]
    D -->|Denied or unsatisfied| X["No authorized application token"]
    D -->|Satisfied| E["RP issuance transform rules"]
    E --> F["Token signed and optionally encrypted"]
    F --> G["Application validates token"]
    G --> H["Application enforces resource permission"]
```

This is a conceptual path, not a promise each protocol and provider executes identical stages.

| Configuration | Purpose |
|---|---|
| Claim descriptions | Name, identify and publish types |
| Provider acceptance transform rules | Filter/normalize upstream inputs |
| RP issuance transform rules | Decide what goes into this app's token |
| Access control / issuance authorization | Decide who may receive token |
| Additional authentication rules | Require extra authentication when applicable |
| Application authorization | Permit particular operation after sign-in |

## 2. Claim structure and rule language

A claim has type (often URI), value, issuer, original issuer, value type and optional properties. The URI is an identifier, not necessarily a website.

```text
c:[Type == "http://schemas.xmlsoap.org/ws/2005/05/identity/claims/upn"]
 => issue(claim = c);
```

- c is the matching input claim alias.
- Brackets contain selectors for type, value or issuer; combine conditions with &&.
- => separates conditions from action. A semicolon terminates a rule.
- issue adds a claim to output and the input available to subsequent rules; add only adds to the input set.
- Rules execute in order and multiple matches may issue multiple values. Exact issuer and type matter.
- Rules belong to a specific rule set. An upstream rule on one trust does not automatically execute for all trusts.

Templates include LDAP attributes as claims, transform incoming claim, group membership as claim, filter/pass-through and custom rules. Prefer templates and minimal required attributes.

## 3. Configure a real mapping

Reuse the dedicated security group GG-Lab-FinanceReaders from 13.03, or create it in AD Users and Computers if it does not yet exist. Add only an approved test user. Inspect:

```powershell
Get-ADGroup -Identity 'GG-Lab-FinanceReaders' | Select-Object Name,SID,GroupScope
Get-ADUser -Identity 'priya' -Properties UserPrincipalName,Department |
    Select-Object SamAccountName,UserPrincipalName,Department
Get-ADGroupMember 'GG-Lab-FinanceReaders'
```

In **AD FS Management → Relying Party Trusts → Lab-Finance-App → Edit Claim Issuance Policy**:

1. Add Send LDAP Attributes as Claims, store Active Directory, map User-Principal-Name to UPN. The local AD account-name claim must be available.
2. If the SP requires Name ID, add Transform an Incoming Claim, pick the precise input/output types and NameID format supported by the application.
3. Add Send Group Membership as a Claim for GG-Lab-FinanceReaders, outgoing Role value FinanceReader.

UPN can change; use the SP's required stable identifier for durable account binding. Avoid full directory attributes or group lists when unnecessary. Equivalent example for a custom rule set, depending on actual accepted input claims:

```text
c:[Type == "http://schemas.microsoft.com/ws/2008/06/identity/claims/windowsaccountname",
   Issuer == "AD AUTHORITY"]
 => add(store = "Active Directory",
        types = ("http://schemas.xmlsoap.org/ws/2005/05/identity/claims/upn"),
        query = ";userPrincipalName;{0}", param = c.Value);

c:[Type == "http://schemas.xmlsoap.org/ws/2005/05/identity/claims/upn"]
 => issue(Type = "http://schemas.xmlsoap.org/ws/2005/05/identity/claims/nameidentifier",
          Value = c.Value,
          Properties["http://schemas.xmlsoap.org/ws/2005/05/identity/claimproperties/format"]
            = "urn:oasis:names:tc:SAML:1.1:nameid-format:unspecified");
```

First rule obtains an intermediate attribute; second emits a transformed NameID. The actual template can differ. Group mapping must use the real group SID; inspect the generated rule and its issuer. Merely issuing a role is not equivalent to restricting token issuance.

```powershell
$rp = Get-AdfsRelyingPartyTrust -Name 'Lab-Finance-App'
$rp | Select-Object Name,Identifier,AccessControlPolicyName
$rp.IssuanceTransformRules
Get-AdfsClaimsProviderTrust | Select-Object Name,Identifier,Enabled
Get-AdfsClaimDescription | Select-Object Name,ClaimType
Get-AdfsAttributeStore | Select-Object Name,StoreType
Get-Help Set-AdfsRelyingPartyTrust -Full
```

For repeatable configuration save the validated rule text to a protected admin location, e.g. C:\Lab\Admin\finance-rules.txt. Set-AdfsRelyingPartyTrust -TargetName 'Lab-Finance-App' -IssuanceTransformRulesFile 'C:\Lab\Admin\finance-rules.txt' replaces the **complete** rule set. Save and review the original first. Restore it only if no intervening legitimate change would be overwritten.

## 4. Restrict issuance

In **Access Control Policies → Add Access Control Policy**, create Lab-Finance-Readers. Select a group-based permit rule for GG-Lab-FinanceReaders without a competing permit-everyone rule. If required, add MFA after configuring and validating a supported provider. On the relying party select Edit Access Control Policy, choose the new policy, review and apply.

```powershell
Get-AdfsAccessControlPolicy | Select-Object Name,Identifier
Get-AdfsRelyingPartyTrust -Name 'Lab-Finance-App' |
    Select-Object Name,AccessControlPolicyName
# After creating the dedicated policy:
Set-AdfsRelyingPartyTrust -TargetName 'Lab-Finance-App' -AccessControlPolicyName 'Lab-Finance-Readers'
Get-AdfsRelyingPartyTrust -Name 'Lab-Finance-App' |
    Select-Object Name,AccessControlPolicyName
```

For OAuth APIs inspect their own access control policy and permission objects. An OAuth Web API is not a SAML relying party object.

## 5. Authentication methods and sessions

| Path | What it does |
|---|---|
| WIA (Windows Integrated Authentication) | Browser/network allow Windows authentication to AD FS; check Kerberos/SPN, DNS, browser intranet configuration |
| Forms | AD FS login page; may use existing SSO session |
| Certificate authentication | Client certificate plus supported mapping/authentication; check chain and revocation |
| MFA | Additional requirement using configured supported provider |
| Intranet vs extranet | Determined by AD FS and supported proxy path; actual availability depends on farm policy |

```powershell
Get-AdfsGlobalAuthenticationPolicy | Format-List
Get-AdfsAuthenticationProvider | Select-Object Name,AdminName
Get-AdfsProperties | Select-Object HostName,AuditLevel,SsoLifetime,
    EnableExtranetLockout,ExtranetLockoutThreshold,ExtranetObservationWindow
Get-AdfsRelyingPartyTrust -Name 'Lab-Finance-App' |
    Select-Object Name,AccessControlPolicyName,TokenLifetime
setspn -Q "HOST/fs.lab.example"
klist
```

Review [Chapter 11](../../authentication/docs/authentication-complete.md) for Kerberos, SPNs and NTLM. The service identity SPN must be unique. WIA success by itself does not prove Kerberos. Extranet Smart Lockout is separate from AD account lockout and tracks applicable external authentication activity; configure following the version's documentation. Do not trigger repeated failed production logins.

## 6. Prove and undo

Enable [13.07 auditing](federation-audit-security.md). Record policy and time range; sign out of app, use fresh sessions, allow directory membership replication and session refresh.

| Test | Evidence |
|---|---|
| User in approved group | Correct subject/role, access allowed |
| Valid user outside group | AD FS denies issuance |
| Valid token without app resource permission | Application independently denies operation |
| Wrong attribute in isolated copy | Wrong/missing claim; trace rule order and input |
| Required MFA unavailable | Expected failure; do not disable MFA to pass |

Revert only dedicated lab trust and policy changes. Keep approved evidence according to retention policy.

## References

- [Claim rule language](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/technical-reference/the-role-of-the-claim-rule-language)
- [LDAP claims rules](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/create-a-rule-to-send-ldap-attributes-as-claims)
- [Access control policies](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/access-control-policies-in-ad-fs)
- [Extranet Smart Lockout](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/configure-ad-fs-extranet-smart-lockout-protection)

[13.06 Proxy and farm scaling →](wap-scale-network.md)
