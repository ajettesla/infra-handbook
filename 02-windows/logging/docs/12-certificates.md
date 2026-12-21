# AD CS issuance and template auditing

<span id="ad-cs-certificate-templates-and-client-diagnostics"></span>

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Separate the request, the certificate authority decision and later use of the certificate.

## Prerequisites

One certificate request can leave evidence on the requesting computer, the certification authority (CA) and a domain controller. AD CS [Active Directory Certificate Services] uses both a Windows audit policy and its own event filter. A DC records changes to a template in Active Directory. A CA can load that template later.

## Steps

### On CA01, record both filters

Open elevated Windows PowerShell under a designated CA administrator in the [certificate lab](../../certificates/docs/12-certificate-services.md). Use the [backup procedure](01-log-types.md) first. Record the original filter and edit flags, who can change them, and the active issuing CA.

```powershell
Get-Service CertSvc
auditpol.exe /get /subcategory:"Certification Services"
certutil.exe -getreg CA\AuditFilter
certutil.exe -getreg policy\EditFlags
certutil.exe -catemplates
```

1. **CA computer policy → Advanced Audit Policy Configuration → Audit Policies → Object Access → Audit Certification Services**. Enable Success and Failure. Refresh and verify. Local lab alternative `auditpol.exe /set /subcategory:"Certification Services" /success:enable /failure:enable`.
2. Open `certsrv.msc`. Right-click the issuing CA → Properties → Auditing. Record current choices. Select **Issue and manage certificate requests** for the first test. The table shows additional categories. Keep existing selections.
3. Arrange a controlled Certificate Services restart after filter changes. A restart interrupts enrollment. Verify service health and reread both filters. The selected events normally go to **Windows Logs → Security**, Windows auditing provider.

| CA Auditing category | Bit | Representative Security evidence |
|---|---|---|
| Start and stop the service | 1 | 4880 start, 4881 stop |
| Back up and restore the CA database | 2 | 4876/4877 backup started/completed, 4878/4879 restore started/completed |
| Issue and manage requests | 4 | 4886 received, 4887 issued, 4888 denied, 4889 pending |
| Revoke certificates and publish revocation lists | 8 | 4870 revoked, 4871 publication requested, 4872 published |
| Change CA security settings | 16 | 4882 permissions changed, 4885 filter changed with applicable auditing |
| Store and retrieve archived keys | 32 | 4883 archived key retrieved. Review 4884 separately for a certificate imported into the CA database |
| Change CA configuration | 64 | 4890 manager settings, 4891 configuration entry, 4892 property |

The filter adds selected bit values. For example, 127 selects all seven categories. `certutil.exe -setreg CA\AuditFilter 127` **replaces** the current mask. Use that command only for an approved all-category lab or an explicitly required baseline. The console is safer for adding one category. An outcome such as a denied request can still represent successful processing of the denial. Inspect the actual event, disposition and request ID.

### Verify one request

Record `$since = Get-Date` on CA01. On the test client open `certlm.msc` → Personal → Certificates → All Tasks → Request New Certificate and enroll only for an approved lab machine template. Confirm the requested subject and purpose. On CA01 check Issued, Pending and Failed Requests for the same request number.

```powershell
Get-WinEvent -FilterHashtable @{
    LogName='Security';StartTime=$since
    Id=4886,4887,4888,4889,4870,4882,4885,4891,4898,4899,4900
} -Oldest | Select-Object TimeCreated,Id,RecordId,Message
```

Expect 4886 and, after successful issuance, 4887. Match CA name plus Request ID. Keep requester, template, serial number, certificate purpose and outcome where present. A pending request can complete well outside the query window. Do not revoke real certificates, run a restore or change CA rights to make an event.

### Verify two independent template paths

**Directory copy.** On the writing DC enable [Directory Service Changes and Access](03-directory-objects.md). In ADSI Edit connect to Configuration → CN=Services → CN=Public Key Services → CN=Certificate Templates → selected disposable template → Properties → Security → Advanced → Auditing. Select the authorized operator, this object only and successful writes to the selected property, for example displayName. Add Change permissions auditing separately for permission reviews. Expect scoped 5136 and access-dependent 4662. Keep enrollment permissions and issuance requirements unchanged.

**CA copy.** On an enterprise CA verify CA event auditing, AuditFilter and the policy module first. Microsoft's template-monitoring procedure uses the following additional flag with the Microsoft policy module. In an isolated CA maintenance window, apply only if missing, then restart once and verify.

```powershell
certutil.exe -getreg policy\EditFlags
certutil.exe -setreg policy\EditFlags +EDITF_AUDITCERTTEMPLATELOAD
if ($LASTEXITCODE -ne 0) { throw 'Policy module update failed' }
Restart-Service -Name CertSvc -ErrorAction Stop
Get-Service CertSvc
certutil.exe -getreg policy\EditFlags
```

4898 indicates a template load. 4899 concerns an updated loaded template and 4900 its changed permissions. A CA may notice these changes on a later enrollment attempt. A directory write alone does not guarantee an immediate CA event. Compare template name, CA, replication, prior load and an approved request. Use an archived example for sensitive permission changes. If the test added the flag, review current flags, remove only that addition with `certutil.exe -setreg policy\EditFlags -EDITF_AUDITCERTTEMPLATELOAD` and arrange the restart with restoration of the old filter.

### Client-side visibility

```powershell
Get-WinEvent -ListLog '*CertificateServicesClient*','*CAPI2*' -Force |
    Select-Object LogName,IsEnabled,RecordCount
wevtutil.exe sl Microsoft-Windows-CAPI2/Operational /e:true
Get-ChildItem Cert:\LocalMachine\My | Select-Object Subject,Thumbprint,NotAfter,HasPrivateKey
```

On the client check Application for **CertificateServicesClient-AutoEnrollment** and **CertificateServicesClient-CertEnroll**. Where installed, enable the specific enrollment or lifecycle Operational channel through its properties. In the machine GPO under Windows Settings → Security Settings → Public Key Policies inspect Certificate Services Client – Auto-Enrollment. Check template Read, Enroll and Autoenroll rights. After a normal policy refresh, an approved `certutil.exe -pulse` can initiate pending auto-enrollment work. It can affect multiple templates. Use only on a dedicated client. Inspect CAPI2/Operational for chain building and validation during one normal TLS connection. Restore prior tracing state after export.

**Private keys, imports and exports.** Under System → Audit System Integrity and Audit Other System Events check the provider-specific evidence available for the selected key storage provider. Inspect Security 5058 key file operations, 5059 key migration and 5061 cryptographic operations where supported. Verify the operation type, key name, provider, actor, status and process. A public certificate import is different from a private key export. An export of an existing key might never touch the issuing CA. Combine certificate store inventory, application logs, approved process creation and scoped file auditing for the destination. Do not collect secrets or export production keys to test. A hardware or non-exportable key can have its own audit trail.

## What you should see

Look for request 4886 and its decision, such as issue 4887 or denial 4888. Compare request number and issuing CA together.

## If it goes wrong

Confirm the Windows audit policy and the CA filter. An AD template edit and a CA loading a template have separate evidence.

## Restore and verify

Restore the original CA filter and test policy in a controlled window. Verify service health after any required restart. Follow the CA owner’s process for test certificates.

## References



[CA configuration and permissions](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/secure-delegate-audit-certification-authority) · [Certification Services event list](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-certification-services) · [Microsoft template monitoring](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-server-2012-R2-and-2012/dn786432%28v%3Dws.11%29) · [Key migration 5059](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5059) · [Logging index](README.md)

---

**Next** · [6.10 · WMI and WinRM logging](13-remote-access.md)
