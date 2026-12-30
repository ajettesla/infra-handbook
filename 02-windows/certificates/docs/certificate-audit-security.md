# 12.07 — CA auditing, event IDs, certificate security and SIEM investigation

[← 12.06 Terminal commands](certificate-command-reference.md) · [Chapter guide](../../12-certificates/README.md) · [12.08 Operations and recovery →](pki-operations-recovery.md)

**Lab:** CA01, DC01/DC02, APP01, CL01 and authorized logging system. Perform only legitimate requests and scoped configuration changes. Do not intentionally create an exploitable template, relay credentials, forge certificates or recover private keys for a log test. Live validation pending.

## 1. Audit the producer, not the collector

```mermaid
flowchart TD
  A["Client key and request"] --> B["CA policy and signing"]
  B --> C["CA ESE request record"]
  B --> D["Audit filter + OS policy = CA Security"]
  E["Template or NTAuth object edit"] --> F["DC policy + object's SACL = DC Security"]
  A --> G["Client enrollment channel"]
  H["Client chain validation"] --> I["CAPI2 Operational"]
  J["Actual certificate use"] --> K["TLS application, KDC or NPS logs"]
  D --> L["WEF or agent"]
  F --> L
  G --> L
  I --> L
  K --> L
  L --> M["SIEM ingestion and parser"]
```

The CA database is an operational store, not an EVTX file. The Event Log service stores Security events emitted by the provider. A WEF collector or agent collects them; it does not manufacture missing events. Different producers have separate prerequisites. See [17 logging](../../logging/docs/logging.md), [18 collection](../../collection/docs/collection-complete.md) and [11.06 authentication evidence](../../authentication/docs/authentication-evidence.md).

## 2. Enable both audit controls on the issuing CA

### 2.1 OS advanced audit policy

GPMC → Computer Configuration → Policies → Windows Settings → Security Settings → Advanced Audit Policy Configuration → Audit Policies → Object Access → Audit Certification Services. Enable Success and Failure in scoped CA GPO. Apply and check:

```powershell
auditpol.exe /list /subcategory:*
auditpol.exe /get /subcategory:"Certification Services"
gpresult.exe /r /scope computer
```

Local experiment alternative after preserving policy with auditpol /backup /file and documenting effective GPO (not a way to override managed policy):

```powershell
auditpol.exe /set /subcategory:"Certification Services" /success:enable /failure:enable
auditpol.exe /get /subcategory:"Certification Services"
```

Display names can be localized; auditpol /list /subcategory:* /v reveals GUIDs. Use the specific subcategory and policy owner. Do not casually restore the entire host's policy or clear Security logs. Inspect [audit subcategories](../../logging/docs/audit-policy-reference.md#45-certification-services).

### 2.2 CertSvc's own AuditFilter

CA console → CA properties → Auditing controls which CA operations the CA submits. This is a DWORD bitmask (individual choices are powers of two and may be combined). Official filter mapping:

| Decimal | Operation category | Example evidence |
|---:|---|---|
| 1 | Service start/stop | 4880/4881 |
| 2 | CA database backup/restore | 4876–4879 |
| 4 | Issuing/managing requests | 4886–4889, 4868/4869 |
| 8 | Revocation/CRL publication | 4870–4872 |
| 16 | CA security configuration | 4882/4885, 4897 |
| 32 | Key archival/retrieval | 4883/4893/4894 where applicable |
| 64 | CA settings changes | 4891/4892 and template monitoring with additional flag |

Examples: 4 + 8 + 64 = 76; 1 + 2 + 4 + 8 + 16 + 32 + 64 = 127. Use bitwise OR rather than overwriting unrelated choices on an existing CA. Full 127 can slow service startup/shutdown on large CA databases due to hashing; measure and schedule rather than assuming free visibility.

Record prior CA registry value, ensure CA recovery access, then in disposable CA lab only:

```powershell
certutil.exe -getreg CA\AuditFilter
certutil.exe -getreg Policy\EditFlags
# Planned change on lab CA only
certutil.exe -setreg CA\AuditFilter 127
certutil.exe -setreg Policy\EditFlags +EDITF_AUDITCERTTEMPLATELOAD
Restart-Service CertSvc
Get-Service CertSvc
certutil.exe -getreg CA\AuditFilter
certutil.exe -getreg Policy\EditFlags
```

EDITF_AUDITCERTTEMPLATELOAD enables template-load related audit (with Change CA settings auditing). Templates can be loaded/updated as a result of later enrollment; 4899/4900 need not appear when the directory object is first modified. Preserve baseline, do not turn off monitoring after test if it was already enabled; restore exact approved prior policy/filter and remove newly enabled edit flag only if it was not originally set, with service restart as required.

### 2.3 Directory and registry changes are separate

On DCs apply Directory Service Changes (success), scope a SACL on the exact lab template in Configuration → Services → Public Key Services → Certificate Templates. Use ADSI Edit / Advanced Security / Auditing with delegated rights, select the approved actor/operations such as Write Property, Write DAC and applicable object scope. See [10.04](../../active-directory/docs/directory-audit-operations.md). 5136 can report add/delete attribute values during a single change; 5137/5141 concern creation/deletion if applicable. Ensure the event-generating DC is collected, not just CA01. Audit relevant changes to NTAuthCertificates and enrollment services with dedicated scoped SACLs, not broad entire directory monitoring.

Direct registry edits can differ from CA console audit behavior. On CA selectively scope registry SACL on the relevant CA configuration key and enable Object Access → Registry for appropriate writes; check 4657 and related object activity. Registry auditing also requires its SACL and applicable operation. Process Creation (4688) with authorized command-line policy and endpoint monitoring can add change context. Do not collect raw command lines indiscriminately: they may contain secrets.

## 3. Certification Services event map

Common producer Microsoft-Windows-Security-Auditing, channel Security, on actual CA. IDs and meanings below reflect Microsoft documentation and supplemental template guidance. Select both success/failure because operation outcome and the Windows event keyword are separate from informal labels; inspect KeywordsDisplayNames from actual generated records. Not all are produced by ordinary issuance. 4899/4900 have additional eligibility as described above.

| ID | Operation | Evidence interpretation |
|---:|---|---|
| 4868 | Manager denial of a pending request | Review approver and same ID queue |
| 4869 | Request resubmission received | A reprocessing step, not a new cert by itself |
| 4870 | Revocation of a certificate | Verify affected issuer/serial, reason |
| 4871 | CRL publication requested | Request only |
| 4872 | CRL published | Check public distribution separately |
| 4873 | Request extension modified | Inspect permitted change and request |
| 4874 | Request attribute modified | Compare authorization and actual request |
| 4875 | Shutdown request received | Request rather than proof stopped |
| 4876 | CA backup start | Planned job or exceptional operation |
| 4877 | CA backup finish | Does not prove secure storage/recoverability |
| 4878 | CA restore start | Review recovery change |
| 4879 | CA restore finish | Verify recovered CA state |
| 4880 | CA service start | Compare authorized maintenance |
| 4881 | CA service stop | Service outage, not necessarily attack |
| 4882 | CA permissions modified | Compare role ACL and actor |
| 4883 | Archived key fetched | Highly sensitive, verify approved recovery |
| 4884 | Certificate imported into CA database | Database action, not endpoint key import |
| 4885 | Audit filter change | Check old/new mask and approval |
| 4886 | Incoming certificate request | Requestor and request ID; not issuance |
| 4887 | Request approved and cert issued | Match DB and client certificate; not proof used |
| 4888 | Request denied | Inspect status/disposition and request policy |
| 4889 | Request moved to pending | Waiting for decision |
| 4890 | Certificate manager settings modified | Review manager scope |
| 4891 | CA configuration entry modified | Exact setting and owner |
| 4892 | CA property modified | Compare known baseline |
| 4893 | Key archived | Check archival policy and purpose |
| 4894 | Key imported and archived | Review approval/custody |
| 4895 | CA certificate published in AD | Trust infrastructure change; inspect actual object |
| 4896 | CA DB rows deleted | Historical record impact, validate policy |
| 4897 | Role separation enabled | Review administrative access implications |
| 4898 | Template loaded | Check template version and publishing |
| 4899 | Template update observed by CA | May occur at next use |
| 4900 | Template security update observed by CA | Compare DC ACL change independently |

Do not treat OCSP responder operational records as CA request IDs. Discover actual Online Responder provider/channels with Get-WinEvent -ListProvider '*OnlineResponder*' and '*OCSP*', inspect Application/Security when relevant, and correlate responder health and CRL refresh. IDs vary across role/version; avoid inventing an ID map without a matching provider manifest.

## 4. Read XML and match records across hosts

Begin with short time window while generating normal lab request. On CA01:

```powershell
$since = (Get-Date).AddMinutes(-30)
$events = Get-WinEvent -FilterHashtable @{LogName='Security';ProviderName='Microsoft-Windows-Security-Auditing';Id=4886,4887,4888,4889;StartTime=$since} -MaxEvents 100
$events | Select-Object TimeCreated,Id,MachineName,RecordId,KeywordsDisplayNames
if ($events) {
    $one = $events | Select-Object -First 1
    ([xml]$one.ToXml()).Event.EventData.Data |
        ForEach-Object { [pscustomobject]@{Name=$_.Name;Value=$_.'#text'} }
}
```

The exact field names vary by event/version. Typical request record has RequestId, Requester and Attributes; issuance may carry certificate template/serial or other details, not necessarily all requested fields. Use the actual schema and compare CA database. Distinguish rendered message labels from named XML fields. Do not publish CSR/request attributes or raw identity information without review.

Read the local provider event descriptions (not an event-generation test):

```powershell
(Get-WinEvent -ListProvider 'Microsoft-Windows-Security-Auditing').Events |
    Where-Object { $_.Id -ge 4868 -and $_.Id -le 4900 } |
    Select-Object Id,Version,Description
```

Read-only discovery of client and DC evidence:

```powershell
Get-WinEvent -ListLog '*CertificateServicesClient*','*CAPI2*','*Kerberos*' |
    Select-Object LogName,IsEnabled,RecordCount
Get-WinEvent -FilterHashtable @{LogName='System';Id=39,40,41;StartTime=(Get-Date).AddHours(-1)} -MaxEvents 100 |
    Where-Object ProviderName -match 'Kerberos-Key-Distribution-Center|Kdcsvc' |
    Select-Object TimeCreated,Id,ProviderName,MachineName
```

System event IDs are provider-specific: System 41 from Kernel-Power is not a certificate mapping event. On updated DCs inspect KDC provider and documented KB5014754 applicability; 4768 may expose certificate issuer, serial, thumbprint depending on version/authentication. CAPI2/Operational logs detailed chain decisions (e.g. chain build 11 and policy verification 30 where emitted). Enable only in approved short test window, retain original enabled state:

```powershell
$channel = 'Microsoft-Windows-CAPI2/Operational'
$oldEnabled = (Get-WinEvent -ListLog $channel -ErrorAction Stop).IsEnabled
try {
    if (-not $oldEnabled) { wevtutil.exe sl $channel /e:true }
    # Perform authorized certificate validation in the same investigation window.
    Get-WinEvent -FilterHashtable @{LogName=$channel;StartTime=(Get-Date).AddMinutes(-5)} -MaxEvents 30
} finally {
    if (-not $oldEnabled) { wevtutil.exe sl $channel /e:false }
}
```

Check effective state and native exit codes in an automated version. Application Schannel events in System can report TLS alert/credential issues; IIS W3C logs are request logs and HTTP.sys/application evidence adds binding details. CertificateServicesClient-AutoEnrollment and CertEnroll related providers can emit in Application and/or named channels based on OS/setup. Discover first; do not guess a channel based on friendly name.

## 5. From raw Windows XML to SIEM

| Producer | Correlation keys | What remains unproved |
|---|---|---|
| CA request and disposition | CA identity, CA host, request ID | actual cert use |
| CA database | CA, request ID, certificate serial, disposition, template/OID | client access to key |
| DC directory change | object GUID/DN, attribute, actor, operation, time | CA reloaded/used change |
| Client store and enrollment | client, key context, thumbprint, issuance period | remote acceptance |
| KDC 4768 / logon | DC, account, certificate issuer/serial/thumbprint if populated, result | exact method of private-key acquisition |
| NPS / application logs | target/peer, configured name/policy, result | which template produced cert without matching metadata |

Preserve UTC event time, machine, provider, channel, event ID, version, record ID, collector timestamp, request ID, actual requester, identity/subject, serial/issuer/thumbprint, template, outcome and original fields if available under policy. WEF source computer is the original host; forwarded record and SIEM ingestion timestamp are not original event creation time. Do not join request ID across CAs, serial across issuers, or EventRecordID across hosts/channels. Subject name is not necessarily requester.

For a WEF/agent pilot collect CA Security 4868–4900, DC scoped 5136/5137/5141 and relevant 4768, enrollment channel, client CAPI2 during diagnostics, and applicable web/application logs. Use native subscription ACLs and approved filters from [18 Collection](../../collection/docs/collection-complete.md), then verify original event, forwarded event and normalized data. A parser that drops issuer/serial makes certain correlations weaker. Keep raw events protected and follow retention policy.

## 6. Defensive certificate risk categories

ESC identifies classes of AD CS configuration risks. Labels describe potential paths, not proof of exploitation. Audit existing configuration in your own environment; monitor template/control changes and independently verify actual issuance/usage. No exploitation exercise is required.

| Category or boundary | Risk to review | Defensive control and evidence |
|---|---|---|
| ESC1 | broad enrollment plus requester-selected identities and authentication purposes | restrict name control, EKUs, enroll rights and approval; 5136 + 4899 + CA issuance |
| ESC2 | Any Purpose or unconstrained EKU template with broad enrollment | narrow application purpose and eligibility, inspect actual cert |
| ESC3 | overbroad enrollment-agent capability | constrain agents and allowed subjects/templates, independent approval |
| ESC4 | untrusted template object control | audit owner, WriteDACL/WriteOwner/attribute writes; 5136/4900 |
| ESC5 | control of other PKI directory/server objects | restrict CA host, enrollment services, NTAuth, trust and parent-chain publication |
| ESC6 | CA-wide acceptance of requester names via inappropriate SAN policy | review CA policy flags and identity constraints; 4891/4892, configuration baseline |
| ESC7 | excessive Manage CA / Issue and Manage Certificates rights | role separation, scoped manager approval, 4882/4890/4897 |
| ESC8 | web enrollment endpoint exposed to NTLM relay | remove unneeded endpoints, HTTPS + supported EPA, restrict NTLM and network per KB5005413; IIS, NTLM and CA evidence |
| ESC9 / ESC10 | missing security extension or weak certificate mapping assumptions | supported strong mapping, patch DCs/CA, inspect SID extension and 4768/KDC events |
| ESC11 | insecure RPC enrollment protection | require supported RPC packet privacy/encryption, patch and constrain access; baseline CA interface policy |
| ESC13 | overly privileged issuance-policy/group linkage | review OID policy objects, mapped groups and template eligibility |
| ESC15 | vulnerable application-policy handling associated with CVE-2024-49019 | apply supported security updates and narrow template subject/application/enrollment policies |
| CA key theft / forged certificate | compromised signing key or backup undermines trust | offline/HSM protection, privileged access, backup monitoring, incident response and potential CA/key replacement |
| Forced authentication / relay | unwanted authentication to enrollment endpoint may cross service trust boundary | EPA/NTLM controls, endpoint segmentation, monitor source and target authentication plus subsequent request; do not conclude from one named-pipe event |

These examples are not an exhaustive set of all evolving ESC labels or conditions. Patch-dependent mappings and exploitability must be assessed with installed policy, strong mapping enforcement and real configuration. Avoid creating deliberately weak settings to demonstrate. See [11.03 NTLM](../../authentication/docs/ntlm-negotiate.md) and [09 networking](../../networking/docs/networking.md) for protocol context.

### 6.1 Detection experiments with ordinary activity

- Scoped LabWebServer template change under approved change record → DC 5136 if audited → CA 4899/4900 if applicable after normal enrollment → 4886/4887 for approved request.
- Manager approval/pending flow: 4886 + 4889 followed by issued or denied result on same CA/request. Distinguish late retrieval from late issuance.
- Unused cert revocation: 4870 and CRL publish request/result → new published CRL → client actual status.
- Approved CA backup: 4876/4877 plus protected backup job record; no raw private key in SIEM.
- Unexpected CA config/permissions/backup event or unusual issuance template: compare approved owner and baseline, real cert and later auth. A 4887 alone cannot prove forged cert, credential theft or private-key export. An absent 4887 may reflect other issuer, retention, missing audit, restored database, or non-CA-issued material; not automatic proof of forgery.

Do not label any correlation an attack solely from test timing. Validate benign false positives and required fields before turning on a detection. See [Windows detections](../../detections/docs/detections-complete.md).

## 7. Missing-event checklist

1. Correct CA/DC/client and UTC window? Confirm time and actual target CA.
2. CA database request row exists? Pending, denied, issued, never submitted?
3. OS Certification Services policy and CA mask include operation? Template-load flag and later use?
4. AD SACL on relevant template and directory auditing on the DC that accepted change?
5. Event channel enabled and caller may read it? Check provider, ID, event version, status.
6. Security retention/overwrites, WEF subscription and forwarding permissions?
7. SIEM raw payload and parser: request ID, issuer, serial and actor preserved? Is collector time being compared incorrectly?
8. Keep state changes documented and avoid clearing event logs or CA database after tests.

## References

- [Audit Certification Services](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/audit-certification-services)
- [CA audit bitmask](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-server-2012-R2-and-2012/dn786422(v=ws.11))
- [CA template monitoring](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-server-2012-R2-and-2012/dn786432(v=ws.11))
- [Secure, delegate and audit CA](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/secure-delegate-audit-certification-authority)
- [Microsoft certificate configuration risk assessments](https://learn.microsoft.com/en-us/defender-for-identity/security-posture-assessments/certificates)
- [KB5005413](https://support.microsoft.com/en-us/topic/kb5005413-mitigating-ntlm-relay-attacks-on-active-directory-certificate-services-ad-cs-3612b773-4044-4aa9-b23d-b87910cd3429)
- [KB5014754](https://support.microsoft.com/en-us/servicing/os/windows-server/2022/05/kb5014754-certificate-based-authentication-changes-on-windows-domain-controllers)

[12.08 Operations and recovery →](pki-operations-recovery.md)
