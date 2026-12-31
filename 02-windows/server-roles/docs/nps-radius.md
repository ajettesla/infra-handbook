# Network Policy Server: RADIUS, 802.1X, EAP and accounting

**Chapter 15 · Further study 15.05 — Windows Server roles**

[Main lesson](server-roles-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](failover-clustering.md) · [Next →](rras-vpn.md)

> Windows Server 2022/2025 member NPS01; authorized isolated authenticator (switch, AP or RRAS), AD and CA. Pending live test. Read [authentication](../../authentication/docs/authentication-complete.md) and [PKI](../../certificates/docs/certificates-complete.md).

## 1. What actually exchanges messages?

802.1X controls network access on a switch port or wireless network. The endpoint (supplicant) exchanges EAP over LAN (EAPOL); the authenticator (switch/AP) relays EAP payloads inside RADIUS packets. A VPN gateway can also be a RADIUS client without EAPOL. RADIUS is AAA (authentication, authorization and accounting). NPS may decide locally or forward to another RADIUS server as a proxy.

```mermaid
sequenceDiagram
    participant C as Endpoint
    participant A as Switch or AP (RADIUS client)
    participant N as NPS01
    participant D as Directory / PKI
    C->>A: EAPOL identity and EAP message
    A->>N: Access-Request
    N-->>A: Access-Challenge (EAP)
    A-->>C: EAP challenge
    C->>A: EAP response
    A->>N: Access-Request
    N->>D: Certificate trust and account authorization
    D-->>N: Validation result
    alt Policy permits
        N-->>A: Access-Accept with attributes
        A-->>C: Access allowed
        A->>N: Accounting-Request (Start)
        N-->>A: Accounting-Response
    else Policy denies
        N-->>A: Access-Reject
        A-->>C: Access denied
    end
```

Classic RADIUS usually uses UDP 1812 for authentication and 1813 for accounting (older systems may use 1645/1646). The packet header includes Code, Identifier, Length, Authenticator and attributes. Identifier is only one byte and may be reused; correlate peer, time and session information. RADIUS is not full-packet encryption; protect network path, use strong peer-specific secrets and current updates, and enforce Message-Authenticator requirements where supported by both products. EAP-TLS protects certificate authentication within EAP, not every RADIUS attribute. Do not disable certificate validation or select PAP as a convenience fallback.

| Code | Packet | Meaning |
|---|---|---|
| 1 | Access-Request | Request authentication/authorization |
| 2 | Access-Accept | Permit with possible authorization attributes |
| 3 | Access-Reject | Denied |
| 11 | Access-Challenge | More EAP or challenge data needed |
| 4 | Accounting-Request | Start, stop, interim or other accounting message |
| 5 | Accounting-Response | Accounting receipt (not access permission) |

| Attribute | Meaning |
|---|---|
| User-Name | Presented identity; may be a realm or outer identity |
| NAS-IP-Address / NAS-Identifier | Authenticator identity; verify actual UDP source independently |
| Calling-Station-Id | Often client MAC/address or vendor-defined identifier |
| Called-Station-Id | Often AP MAC/SSID or access point identifier |
| EAP-Message | Encapsulated EAP payload |
| Tunnel-Type / Tunnel-Medium-Type / Tunnel-Private-Group-ID | Possible VLAN attributes; enforcement is on device |
| Acct-Session-Id, Acct-Status-Type | Accounting session and record type |
| Framed-IP-Address | Address attribute when applicable; not proof of host configuration |

## 2. Install and configure

```powershell
Get-WindowsFeature NPAS
Install-WindowsFeature NPAS -IncludeManagementTools -WhatIf
# On the approved NPS member:
Install-WindowsFeature NPAS -IncludeManagementTools
Get-Service IAS
Get-Command -Module NPS
Get-NetUDPEndpoint | Where-Object LocalPort -in 1812,1813
```

IAS is the NPS service name. Open nps.msc, right-click NPS (Local) → Register server in Active Directory when domain account/group authorization is needed; use authorized AD delegation. Check membership in RAS and IAS Servers where applicable. Create a dedicated security group GG-Lab-NetworkUsers in the test OU, one authorized member and one test nonmember (no production passwords). Confirm directory reachability and time.

1. On the authenticator choose NPS01's lab address, UDP ports, unique shared secret and accounting settings. On NPS → RADIUS Clients and Servers → RADIUS Clients → New, set friendly name, actual NAS source IP, appropriate vendor and matching secret. Never enter a user's IP as a RADIUS client unless it really is the NAS. Keep secrets in approved secure storage. Restrict inbound rules to NAS addresses; do not expose UDP ports broadly.
2. Under Policies → Connection Request Policies create a rule matched to approved client/realm, place before a conflicting broad rule, choose process on this server (or a defined remote RADIUS server group if proxy). That policy selects who handles the request.
3. Under Network Policies create a named policy for the actual NAS port type and AD group; Grant access only if matching conditions and constraints. Configure EAP-TLS (Microsoft: Smart Card or other certificate); select an NPS server-auth certificate whose SAN matches the expected name. Trust CA chain and client certificate issuance; require client authentication EKU and appropriate account mapping. Verify client validates server name and CA, revocation reachability, strong certificate mapping and clocks. Review user dial-in permission or the deliberate policy setting to ignore it. Use only an approved authentication method.
4. Review ordering: first matching network policy determines authorization; failure of its constraints can deny rather than trying the next policy. Do not leave a broad allow underneath. Configure appropriate VLAN/session attributes if the device supports them. Test a nonmember and verify rejection.
5. On NPS → Accounting → Configure Accounting choose protected text file or SQL database as required, record request/accept/reject and accounting where needed. File logging properties set directory, format (DTS-compliant XML or supported text format), rotation interval/size and behavior on logging failure. Retention/deletion is a separate policy; protect accounting identities and secrets.

```powershell
Get-NpsRadiusClient | Select-Object Name,Address,Enabled
Get-Help New-NpsRadiusClient -Full
Get-Help Export-NpsConfiguration -Full
auditpol.exe /get /subcategory:"Network Policy Server"
# Authorized change; record original S/F first.
auditpol.exe /set /subcategory:"Network Policy Server" /success:enable /failure:enable
```

NPS cmdlets do not replace all GUI policy editors. Inspect help before using New-NpsRadiusClient; avoid embedding shared secret command-line literals. Export-NpsConfiguration exports shared secrets in plaintext; only export into a restricted backup location approved for secrets, never Git or SIEM. Import may replace configuration: test restore separately.

## 3. Prove a real decision and accounting

From a real lab endpoint initiate 802.1X or VPN with authorized user/certificate; repeat with a nonmember. Verify NAS logs and actual access (IP, VLAN, restricted resource), not just NPS acceptance. Disconnect and find accounting start/stop if configured. NPS decision is not proof the endpoint received its address or could use the application.

```powershell
Get-WinEvent -FilterHashtable @{LogName='Security';Id=6272,6273,6274,6275;StartTime=(Get-Date).AddMinutes(-15)} -MaxEvents 50 |
    Select-Object TimeCreated,Id,RecordId,Message
Get-ChildItem "$env:windir\System32\LogFiles" -File | Select-Object Name,Length,LastWriteTime
```

| Security ID | Meaning | Key evidence |
|---|---|---|
| 6272 | NPS granted access | User, client friendly name, policy, authentication type |
| 6273 | NPS denied access | Reason Code and reason text, policy, identity |
| 6274 | NPS discarded access request | Peer, reason, request data |
| 6275 | NPS discarded accounting request | Reason and accounting source |

Read Reason Code and full XML rather than translating one ID into a cause. Additional quarantine/health events are policy and version dependent. See [audit and forwarding](role-audit-operations.md). Accounting files and Security events are independent.

| Symptom | Inspect |
|---|---|
| No decision | NAS configured destination/source, UDP route, scoped firewall, shared-secret mismatch or discarded packet |
| Certificate rejected | SAN, EKUs, CA trust, mapping, expiry, revocation, EAP configuration |
| Accept but no network | NAS enforcement, VLAN, DHCP, client route |
| Missing accounting | NAS sends 1813, NPS accounting settings, write access, disk limit |
| High failure rate | Group membership, policy order, reason codes, authenticator retransmissions |

TCP Test-NetConnection does not validate RADIUS UDP. Use approved capture [09 transport](../../networking/docs/transport-capture.md) and NAS/NPS logs; capture may contain identity attributes. Undo only lab policies, client, group and firewall rule; restore the original audit success/failure settings and protect/delete lab accounting per policy.

References: [NPS](https://learn.microsoft.com/en-us/windows-server/networking/technologies/nps/nps-top) · [NPS configuration export](https://learn.microsoft.com/en-us/powershell/module/nps/export-npsconfiguration) · [Audit Network Policy Server](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-network-policy-server).
