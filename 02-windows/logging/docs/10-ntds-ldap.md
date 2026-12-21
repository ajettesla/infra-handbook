# LDAP and directory diagnostics

<span id="ntds-diagnostics-ldap-signing-and-slow-directory-searches"></span>

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

The Directory Service channel helps identify unsigned connections or expensive searches that routine account audits cannot explain.

## Prerequisites

Use a writable lab domain controller with a local administrator session. NTDS [the Windows directory service] writes its diagnostics to **Directory Service**. Security policy does not set these levels. NTDS diagnostics are local to each DC. A client can bind on another DC.

Record the [starting settings](01-log-types.md) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

## Steps

### Pick one category for one symptom

```powershell
$diag = 'HKLM:\SYSTEM\CurrentControlSet\Services\NTDS\Diagnostics'
$params = 'HKLM:\SYSTEM\CurrentControlSet\Services\NTDS\Parameters'
Get-ItemProperty -LiteralPath $diag | Format-List *
Get-WinEvent -ListLog 'Directory Service' | Select-Object IsEnabled,RecordCount,MaximumSizeInBytes,LogMode
Get-WinEvent -LogName 'Directory Service' -Oldest -MaxEvents 1 | Select-Object TimeCreated
```

DWORD values range from 0 (minimum), 1 (minimal additional detail), 2 (basic), 3 (extensive), 4 (verbose) to 5 (internal detail). Level 0 still permits normal high-priority records. Start with the smallest relevant increase. Record old values and time, check disk and log overwrite risk, then restore. Never set every category to 5.

| Number and category | When to investigate | Compare with |
|---|---|---|
| 1 Knowledge Consistency Checker | DC replication topology or missing links | Sites, schedules and repadmin |
| 2 Security Events | Directory authentication and security behavior | Security events for the same time |
| 5 Replication Events, 19 Inter-site Messaging, 21 Linked-Value Replication | DC synchronization or membership link delay | Originating attribute version and link health |
| 6 Garbage Collection | Cleanup of expired directory objects | Maintenance window and database growth |
| 7 Internal Configuration, 9 Internal Processing | Directory engine or service failures | Service health, CPU and recent change history |
| 8 Directory Access | Unexpected access workload | Client identity and targeted 4662 |
| 10 Performance Counters, 15 Field Engineering | Slow directory searches | Counter trend and event 1644 |
| 13 Name Resolution | Name lookup failures | DNS tests and client site |
| 16 LDAP Interface Events | Client binds and channel protection | 2889 and channel binding events |
| 18 Global Catalog, 20 Group Caching | Forest-wide lookups and cached membership | Site, server role and time |
| 22 DS RPC Client, 23 DS RPC Server | RPC [remote procedure call] errors | Which endpoint initiated the request and network errors |

Other installed values cover Exchange/MAPI interfaces, initialization, service control, backups, setup, schema, transformation, claims and password notifications. Inspect actual names first. Changing these service diagnostics is independent of a Windows Event Log channel's IsEnabled state.

### Attribute an insecure LDAP bind

On the receiving DC review the existing **Domain controller: LDAP server signing requirements** and **Domain controller: LDAP server channel binding token requirements** under Local Policies → Security Options. Read the following values, including any GPO that sets them. An absent value can mean that version-specific defaults apply. Signing protects message integrity. Channel binding ties supported authentication to the TLS connection. Enabling diagnostics does not change either protection.

```powershell
Get-ItemProperty -Path $params | Select-Object LDAPServerIntegrity,LdapEnforceChannelBinding
$name = '16 LDAP Interface Events'
$prior = Get-ItemPropertyValue -LiteralPath $diag -Name $name -ErrorAction Stop
$prior
$start = Get-Date
try {
    if ($prior -lt 2) { Set-ItemProperty -LiteralPath $diag -Name $name -Value 2 -ErrorAction Stop }
    Get-ItemPropertyValue -LiteralPath $diag -Name $name
    Read-Host 'Observe one approved client operation, then press Enter' | Out-Null
} finally {
    if ($prior -lt 2 -and (Get-ItemPropertyValue $diag -Name $name) -eq 2) {
        Set-ItemProperty -LiteralPath $diag -Name $name -Value $prior
    }
}
Get-WinEvent -FilterHashtable @{
    LogName='Directory Service'; StartTime=$start
    Id=2886,2887,2888,2889,3039,3040,3041,3074,3075
} | Select-Object TimeCreated,Id,RecordId,Message
```

Keep a written copy of the prior value in case the shell closes. Monitor existing applications. An integrated signed or properly protected TLS bind may correctly produce **no 2889**. Do not send test passwords unprotected. For daily records query at least the preceding 25 hours. New diagnostics cannot reconstruct earlier client records.

| ID | Interpretation and extra conditions |
|---|---|
| 2886 | DC reminder about accepting unsigned binds under applicable policy |
| 2887 | Daily summary of permitted insecure binds when applicable |
| 2888 | Daily summary of rejected insecure binds under signing enforcement |
| 2889 | Per-client insecure bind detail with LDAP Interface Events at least 2. Inspect IP, port, attempted identity and bind type |
| 3039 | LDAP over TLS failed channel binding token (CBT) validation under applicable validation policy and diagnostics |
| 3040 | Summary of unprotected LDAPS binds when CBT enforcement is Never and matching activity occurred |
| 3041 | Reminder at startup or periodically when CBT validation is Never |
| 3074 / 3075 | On supported patched DCs, malformed or missing CBT compatibility information. Check level 2, OS updates and policy prerequisites |

Microsoft documents 3039/3074/3075 for When supported or Always, with additional update requirements for 3074/3075. Do not switch enforcement modes merely to generate events. Compare IP and time with DHCP leases, NAT and application service identities. Confirm the application owner, library version, bind method and TLS name validation. Repeat the same operation after the approved client fix.

### Investigate expensive LDAP searches

A search that visits many entries can return very few results. Check the existing threshold values under **NTDS\Parameters** and Field Engineering under **NTDS\Diagnostics**. Microsoft's example defaults include 30,000 milliseconds for the time threshold, 10,000 for expensive results and 1,000 for inefficient results. Preserve absence as well as values. Start with defaults, observe volume and follow the guidance for the installed build.

```powershell
$thresholds = 'Search Time Threshold (msecs)','Expensive Search Results Threshold','Inefficient Search Results Threshold'
Get-ItemProperty -LiteralPath $params | Select-Object -Property $thresholds
$field = '15 Field Engineering'
$original = Get-ItemPropertyValue -LiteralPath $diag -Name $field -ErrorAction Stop
if ($original -eq 5) { throw 'Already collecting. Coordinate with the current operator.' }
$start = Get-Date
try {
    Set-ItemProperty -LiteralPath $diag -Name $field -Value 5 -ErrorAction Stop
    Read-Host 'Reproduce a known slow request once, then press Enter' | Out-Null
} finally {
    if ((Get-ItemPropertyValue $diag -Name $field) -eq 5) {
        Set-ItemProperty -LiteralPath $diag -Name $field -Value $original
    }
}
Get-WinEvent -FilterHashtable @{LogName='Directory Service';Id=1644;StartTime=$start} |
    Select-Object TimeCreated,MachineName,RecordId,Message
```

For a threshold trial open the exact Parameters key in regedit. Capture the original type, value and absence. Set just **Search Time Threshold (msecs)** as a DWORD, Decimal, to an approved test value such as 5000 for a known six-second request **before** the short capture. No DC reboot is required for that threshold. Restore the original value or remove only the newly created test value immediately afterward. Avoid very low thresholds and deliberately resource-intensive queries. Inspect search base, scope, filter, elapsed time, entries visited and returned, client and available index information. A small, fast lookup should usually be absent.

## What you should see

Match a relevant 2889 to client, account and binding type when the diagnostic level and activity qualify. A search must meet the chosen thresholds to produce 1644.

## If it goes wrong

Check the serving DC, exact Registry category and an eligible request. Avoid weakening transport requirements to force a sample.

## Restore and verify

Restore prior diagnostic levels and thresholds from your notes. Recheck the Registry and Directory Service growth rate. Keep query text restricted.

## References



[NTDS categories and levels](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/configure-ad-and-lds-event-logging) · [LDAP signing](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/ldap-signing) · [Channel binding events](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/ldap-channel-binding) · [1644 thresholds](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/event1644reader-analyze-ldap-query-performance) · [Logging index](README.md)

---

**Next** · [6.6 · AD FS sign-in and token auditing](05-adfs-auditing.md)
