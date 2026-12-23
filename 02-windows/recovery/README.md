# Windows Recovery

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Prove that a backup can restore the service. Define recovery point objective (RPO) [maximum acceptable data loss] and recovery time objective (RTO) [maximum service outage]. Record the last verified recovery point and the time to a successful business transaction.

## Prove that a backup can restore the service

A backup job can succeed yet omit the key, policy, dependency or file permissions needed for a working service. Define a recovery point objective (RPO) [maximum acceptable data loss] and recovery time objective (RTO) [maximum service outage]. Record the last verified recovery point and the time to a successful business transaction.

### Start with a real file restore

1. Use an isolated member server, an independent dedicated backup disk and a separate restore directory. Confirm disk identity, free space, authorized readers and storage protection. A virtual disk on the same failing physical laptop provides limited protection.
2. Install Windows Server Backup with Server Manager or `Install-WindowsFeature Windows-Server-Backup` on the authorized lab server. Create the harmless marker below. Retain the original untouched for comparison.
3. In Windows Server Backup → Local Backup → Backup Once → Different options → Custom, include the test folder. Choose the approved separate target. Review any disk formatting notice and stop if the destination is uncertain. Run once and verify a new version.
4. Use **Recover → Files and folders** and select the recorded version. Restore to a **different empty folder** with security information when supported. Do not overwrite the source. Compare contents, timestamps, ownership, permissions and the intended test user's read access.

```powershell
# Create test marker
$base = Join-Path $env:ProgramData ('RestoreTest-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $base -ErrorAction Stop | Out-Null
$source = Join-Path $base 'evidence.txt'
Set-Content -LiteralPath $source -Value 'Handbook file recovery' -Encoding UTF8 -NoClobber
Get-FileHash $source
(Get-Acl $source).Sddl
vssadmin.exe list writers
wbadmin.exe get status
wbadmin.exe get versions
Get-WinEvent -ListLog '*Backup*' -Force
```

```powershell
# Set this to the actual restored file after recovery
$copy = 'D:\RestoredLab\evidence.txt'
if ((Get-Item $copy -ErrorAction Stop).FullName -eq $source) { throw 'Choose a separate copy' }
if ((Get-FileHash $source).Hash -ne (Get-FileHash $copy).Hash) { throw 'Content mismatch' }
Compare-Object -ReferenceObject @((Get-Acl $source).Sddl) -DifferenceObject @((Get-Acl $copy).Sddl)
```

An inherited permission may differ at the new parent. Explain every difference. Save the backup version, target, result and elapsed time. Confirm the backup remains usable after removing only your temporary files. VSS [Volume Shadow Copy Service] coordinates point-in-time copies using application writers. A previous version on the same machine is not an independent recovery source.

### Match the failure to the recovery unit

| Failure | Protect before the loss | Proof after isolated recovery |
|---|---|---|
| One deleted AD user | Review AD Recycle Bin availability and deletion retention ahead of time. Enabling it is a forest decision | In AD Administrative Center → Deleted Objects use an eligible disposable entry. Verify original SID, GUID, groups, OU and sign-in restrictions |
| Damaged member OS | Bare-metal backup includes critical boot volumes. Explicitly include required data volumes and drivers | Boot recovery media in an isolated VM with correctly sized empty disks. Compare services, data, configuration and boot state before reconnecting |
| One DC with healthy partners | Supported AD-aware backups and recovery credentials. Often a clean replacement DC is appropriate | Verify DNS, SYSVOL, NETLOGON, global catalog, role owners, secure channel and replication. A non-authoritative restore accepts newer partner changes |
| Deleted data needing authoritative recovery | Authorized system state backup at a known time and a rehearsed restore plan | An authoritative restore marks selected directory data to propagate. Authoritative SYSVOL recovery is a separate action. Use the exact version-specific forest guide |
| Forest-wide compromise or loss | Protected offline backups and a documented forest recovery process including DSRM [Directory Services Restore Mode] secrets | Isolate, establish clean recovery infrastructure, restore a trusted writable DC for the forest root first and follow the plan for each domain. Revalidate trust, secrets and replication before controlled reconnection |
| DNS | Back up AD-integrated zones with directory state. Preserve file-backed zones and separate server configuration | Compare SOA, SRV, A/AAAA/PTR, updates, forwarding and answers from each intended resolver |
| DHCP | Back up database and configuration, leases, authorization and failover design. Store credentials separately | Restore on an isolated segment without a second active responder. Check scopes, options, exclusions, leases, reservations, DNS ownership and partner state |
| GPO | GPMC backup, link and filtering inventory, WMI filters, scripts and dependencies | Restore or import to a practice policy. Recheck links, security, AD and SYSVOL versions, resultant settings and actual action |
| AD CS | CA certificate/key or supported HSM recovery, database, logs, settings, templates and publication locations | Verify chain, prior requests, CRL availability and one approved isolated enrollment. Never run two independent active copies of an issuing identity |
| AD FS | Supported configuration backup, service identity, keys or reissuance plan, TLS and token certificates, trusts, endpoints and WAP settings | Match issuer, application acceptance, external path, signing key and new audit record. Check rapid restore tool support for installed version |
| Encrypted data | Approved handling for EFS user keys, recovery agents, BitLocker recovery material and application keys | A restored file hash is insufficient. Confirm authorized decryption on a controlled system without publishing recovery material |

### Inspect role backups without restoring over production

Run each block on the named role only. Use a private, newly created `$out` directory on supported protected storage with adequate capacity. Protect exports separately from source credentials and never commit them.

```powershell
# DC with a dedicated backup target verified as E: in this example
Get-Volume -DriveLetter E
wbadmin.exe get versions -backupTarget:E:
# After checking the target, storage impact and change approval
wbadmin.exe start systemstatebackup -backupTarget:E:
wbadmin.exe get versions -backupTarget:E:

# GPO management workstation with GroupPolicy
Backup-GPO -All -Path $out
Get-GPOReport -All -ReportType Xml -Path (Join-Path $out 'policy-report.xml')
# DHCP server with DhcpServer
Backup-DhcpServer -Path (Join-Path $out 'DhcpDB')
Export-DhcpServer -File (Join-Path $out 'dhcp.xml') -Leases
```

A system state backup and a full bare-metal backup serve different recovery needs. Check Microsoft backup and restore events, writer health, backup verification and an actual isolated restoration. For ransomware recovery preserve evidence, identify the last clean point, rebuild the management path, follow authorized credential recovery, validate offline and stage reconnection with extra monitoring. Record the business owner's acceptance and unresolved risks.

## Sources and next steps

- [System state backup](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/ad-forest-recovery-backing-up-system-state) · Microsoft
- [Full server backup](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-backing-up-a-full-server) · Microsoft
- [Forest recovery guidance](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-guide) · Microsoft
- [Non-authoritative domain controller recovery](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-perform-nonauthoritative-restore) · Microsoft
- [DHCP backup](https://learn.microsoft.com/en-us/powershell/module/dhcpserver/backup-dhcpserver) · Microsoft
- [DHCP export](https://learn.microsoft.com/en-us/powershell/module/dhcpserver/export-dhcpserver) · Microsoft
- [CA migration](https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority) · Microsoft
- [AD FS rapid restore](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/ad-fs-rapid-restore-tool) · Microsoft
- [Windows course map](../../overview/docs/01-course-map.md] · [Windows logging book](../../logging/docs/README.md]
