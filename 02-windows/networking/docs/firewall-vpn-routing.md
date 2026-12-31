# 09.04 — Windows Firewall, WFP, NAT, NPS and VPN

[← 09.03 DNS and DHCP](dns-dhcp-implementation.md) · [Reading order](../../09-networking/README.md) · [10 Active Directory and Group Policy →](../../active-directory/docs/active-directory-complete.md)

**Lab:** private Windows 11 and Server VMs with consoles. Read [Parts 7 and 8](networking.md#part-7-traffic-controls) first. Command examples assume the relevant installed modules; live Windows validation pending. Never disable host protection to make a test pass.

## 1. Firewall architecture: the rule is not the packet filter

Windows Filtering Platform (WFP) exposes classification points for traffic across the network stack. Base Filtering Engine (BFE) manages WFP policy and filter interactions. Windows Defender Firewall (service MpsSvc) uses WFP to enforce firewall policy. Other security/inspection products can use WFP callouts (specialized filtering functions). Application Layer Enforcement (ALE) classifies operations such as binding, connecting, receiving and accepting; transport and network layers support packet classification.

```mermaid
flowchart TB
    A["Local / Group Policy firewall rules"] --> B["Firewall service MpsSvc"]
    B --> C["Base Filtering Engine"]
    E["Other WFP providers and callouts"] --> C
    C --> D["Runtime filters at WFP layers"]
    F["Socket bind, connect or packet arrival"] --> D
    D --> G{"Classification"}
    G -->|Permit| H["Continue through stack"]
    G -->|Block| I["Reject / drop"]
    G --> J["Optional audit evidence"]
```

Inspect running state without restarting:

```powershell
Get-Service -Name BFE,MpsSvc
Get-NetConnectionProfile |
    Format-Table InterfaceAlias, NetworkCategory, IPv4Connectivity, IPv6Connectivity
Get-NetFirewallProfile -PolicyStore ActiveStore |
    Format-Table Name, Enabled, DefaultInboundAction, DefaultOutboundAction, AllowLocalFirewallRules
Get-NetFirewallRule -PolicyStore ActiveStore |
    Group-Object Direction, Action, Enabled | Select-Object Name, Count
```

A network profile (Domain, Private, Public) changes which rules are active. The DomainAuthenticated category requires successful domain detection; it cannot simply be assigned like Private. Different adapters may have different active profiles.

### 1.1 Rule fields and policy stores

| Field | What it controls |
|---|---|
| Name / DisplayName | Stable rule name vs human label (labels can duplicate/localize) |
| Direction | Inbound or outbound, relative to local host |
| Action | Allow or Block; authenticated bypass is a special IPsec case |
| Profile | Domain, Private, Public, or Any |
| Protocol | TCP, UDP, ICMP, or protocol number/Any |
| LocalPort / RemotePort | Port on this host / peer; TCP/UDP interpretation depends on direction |
| LocalAddress / RemoteAddress | Address ranges or supported address keywords |
| Program / Service | Executable path or service identity |
| Interface / InterfaceType | Scope to adapter or class of interface |
| PolicyStore | Local persisted configuration, GPO store or effective active policy |

Firewall rules are CIM objects with related filter objects. Reading `Get-NetFirewallRule` alone does not show every condition:

```powershell
$r = Get-NetFirewallRule -PolicyStore ActiveStore -Enabled True -Direction Inbound |
    Select-Object -First 1
$r | Format-List Name, DisplayName, Direction, Action, Profile, PolicyStoreSource, PolicyStoreSourceType
$r | Get-NetFirewallPortFilter
$r | Get-NetFirewallAddressFilter
$r | Get-NetFirewallApplicationFilter
$r | Get-NetFirewallServiceFilter
$r | Get-NetFirewallInterfaceFilter
$r | Get-NetFirewallSecurityFilter
```

`ActiveStore` combines applicable policy sources. `PersistentStore` represents local persisted rules. GPO can disallow local rule merging, so a locally written rule may not be effective. Windows Firewall normally prioritizes explicit block rules over conflicting ordinary allows; authenticated bypass and WFP callout behavior require additional policy context. Default actions apply when no applicable rule decides. This is not a first-match text list like a simple packet-filter chain.

| Command | Operation |
|---|---|
| `Get-NetFirewallRule -PolicyStore ActiveStore` | See effective rules |
| `Get-NetFirewallRule -Name ...` | Select stable identity |
| `New-NetFirewallRule -Name ... -Direction Inbound -Action Allow -Protocol TCP -LocalPort ... -RemoteAddress ...` | Create narrow rule |
| `Set-NetFirewallRule -Name ...` | Update selected rule |
| `Enable-NetFirewallRule -Name ...` / `Disable-NetFirewallRule -Name ...` | Change enablement |
| `Remove-NetFirewallRule -Name ...` | Delete exact rule |
| `Get-NetFirewallProfile` | Defaults, logging and policy settings |
| `netsh advfirewall show allprofiles` | Native status |
| `netsh advfirewall firewall show rule name=all verbose` | Native rule inspection |

For full native syntax and HTTP.sys proxy configuration see [Netsh](../../tools/docs/netsh.md). For domain deployment see [Group Policy](../../active-directory/docs/group-policy.md); do not overwrite a policy you do not own.

### 1.2 Lab — one temporary deny rule with verified rollback

Use a disposable FS01 private VM with a known running SMB test service and CL01 at its actual reserved lab IP. First from CL01: `Test-NetConnection -ComputerName FS01.lab.example -Port 445`. If baseline fails, diagnose before testing. Do not use a real managed file server or remote console relying on SMB.

On FS01, in administrator PowerShell:

```powershell
$client = [ipaddress](Read-Host 'Exact CL01 private IPv4 address')
$rule = 'HandbookBlock-' + [guid]::NewGuid().ToString('N')
if ((Read-Host 'Confirm private disposable server (type LAB)') -ne 'LAB') { throw 'Cancelled' }
$created = $false
try {
    New-NetFirewallRule -Name $rule -DisplayName $rule -Direction Inbound -Action Block -Protocol TCP -LocalPort 445 -RemoteAddress $client.IPAddressToString -Profile Any -ErrorAction Stop | Out-Null
    $created = $true
    Get-NetFirewallRule -PolicyStore ActiveStore -Name $rule -ErrorAction SilentlyContinue |
        Format-List Name, Enabled, Action, PolicyStoreSource
    Read-Host 'From CL01 repeat the TCP port test (new connection), then press Enter'
} finally {
    if ($created) { Remove-NetFirewallRule -Name $rule }
}
Get-NetFirewallRule -Name $rule -ErrorAction SilentlyContinue
```

Repeat baseline from CL01. If local policy is not merged, the lab rule might not affect traffic. Observe actual TCP result and rule visibility; do not change GPO or disable firewall to force expected output. Existing sessions need not behave like new connection attempts. If a partial creation error occurred, query the unique rule name before removing only your rule.

## 2. Firewall logs and audit: how evidence is generated

A firewall text log is generated by the firewall according to per-profile logging settings. It is normally at `%SystemRoot%\System32\LogFiles\Firewall\pfirewall.log` or an administrator-defined path; it is not an EVTX file. WFP auditing generates separate Security events according to Advanced Audit Policy. The in-memory WFP runtime filter identifies a decision; its numeric runtime ID is not the rule's friendly name or permanent GUID.

```powershell
Get-NetFirewallProfile -PolicyStore ActiveStore |
    Format-List Name, LogFileName, LogAllowed, LogBlocked, LogMaxSizeKilobytes
auditpol.exe /get /subcategory:"Filtering Platform Connection"
auditpol.exe /get /subcategory:"Filtering Platform Packet Drop"
auditpol.exe /get /subcategory:"MPSSVC Rule-Level Policy Change"
```

These subcategory names assume English system language; use the GUID and explanation from [17.02 Audit Policy](../../logging/docs/audit-policy-reference.md) when necessary.

| Security event | What it means | Audit subcategory |
|---|---|---|
| 4946 / 4947 / 4948 | Local firewall rule added / changed / deleted | MPSSVC Rule-Level Policy Change |
| 4954 / 4956 | Firewall Group Policy applied / active profile changed | MPSSVC Rule-Level Policy Change |
| 5154 / 5155 | Listen permitted / blocked | Filtering Platform Connection |
| 5156 / 5157 | Connection permitted / blocked | Filtering Platform Connection |
| 5158 / 5159 | Local port bind permitted / blocked | Filtering Platform Connection |
| 5152 | Packet blocked | Filtering Platform Packet Drop |

Enable audit success/failure only as required, with current values and rollback recorded; success connection events can be high-volume. Firewall text allowed/dropped settings are independent. The main [traffic controls lab](networking.md#part-7-traffic-controls) covers enabling and restoring text logging. Inspect the field header before parsing rows, and configure log size plus external collection retention. See [log lifecycle](../../logging/docs/log-lifecycle.md).

```powershell
Get-WinEvent -FilterHashtable @{
    LogName = 'Security'
    Id = 5156,5157,5152
    StartTime = (Get-Date).AddMinutes(-10)
} -MaxEvents 50 | ForEach-Object {
    $xml = [xml]$_.ToXml()
    $data = @{}
    foreach ($d in $xml.Event.EventData.Data) { $data[[string]$d.Name] = [string]$d.'#text' }
    [pscustomobject]@{
        Time = $_.TimeCreated
        ID = $_.Id
        Application = $data.Application
        Source = $data.SourceAddress
        Destination = $data.DestAddress
        SourcePort = $data.SourcePort
        DestPort = $data.DestPort
        Protocol = $data.Protocol
        FilterRuntimeId = $data.FilterRTID
    }
}
```

Inspect original XML if a field is absent; names depend on event and version. `netsh wfp show filters` can generate a runtime filter diagnostic file; check help, file location, permission and size first. Correlate runtime filter/layer ID with contemporaneous state, not some later snapshot after policy changes. A permitted WFP event is not proof of a completed handshake, SMB login or delivered SIEM event.

## 3. Routing, NAT and Windows forwarding

A router forwards IP packets between interfaces when routing is enabled and routes exist. NAT (Network Address Translation) rewrites addresses and often transport ports while maintaining state for response traffic. Forwarding alone does not hide a source address; NAT alone does not replace access policy. RRAS (Routing and Remote Access Service) is a Windows Server role for routing and remote access; WinNAT is also used in local virtualization scenarios.

```mermaid
flowchart LR
    C["Lab client 10.10.20.2:51000"] --> I["Router internal NIC"]
    I --> R["Forwarding + route lookup"]
    R --> N["Optional NAT state: translated address/port"]
    N --> O["Router external NIC"]
    O --> S["Authorized destination"]
    S --> O
    O --> N
    N --> I
    I --> C
```

| Inspect | Meaning |
|---|---|
| `Get-NetIPInterface` property Forwarding | Whether a particular IP interface forwards |
| `Get-NetRoute` | Forward path and required return path |
| `Get-NetNat` | WinNAT configurations |
| `Get-NetNatSession` | Active translation state |
| `Get-NetNatStaticMapping` | Configured static mappings, not ordinary socket listeners |
| `Get-Service RemoteAccess` | RRAS service if present |
| `Get-NetAdapter` | Actual NIC and virtual switch topology |

### 3.1 Lab design: route two private subnets

Example: CL01 10.10.20.2/24 with gateway 10.10.20.1; Router01 dedicated private NICs 10.10.20.1/24 and 10.10.30.1/24; FS01 10.10.30.2/24 with gateway 10.10.30.1. No Internet uplink. Configure addresses using [09.01](interfaces-routing.md) and the main chapter's isolated NIC configuration, preserving management paths. The router has connected routes for both subnets; end hosts need their corresponding return paths.

```powershell
Get-NetIPInterface -AddressFamily IPv4 |
    Format-Table InterfaceIndex, InterfaceAlias, Forwarding, ConnectionState
Get-NetRoute -AddressFamily IPv4
Get-NetNat -ErrorAction SilentlyContinue
```

On a disposable Router01 only, select both approved private NICs, record their previous forwarding properties, and test existing authorized traffic:

```powershell
$i1 = [uint32](Read-Host 'Router lab NIC 1 index')
$i2 = [uint32](Read-Host 'Router lab NIC 2 index')
if ($i1 -eq $i2) { throw 'Two distinct private interfaces required' }
$before = @(Get-NetIPInterface -InterfaceIndex @($i1,$i2) -AddressFamily IPv4)
$before | Format-Table InterfaceIndex, InterfaceAlias, Forwarding
if ($before.Count -ne 2) { throw 'Check interface selection' }
if ((Read-Host 'Confirm isolated router, no uplink (type LAB)') -ne 'LAB') { throw 'Cancelled' }
try {
    foreach ($item in $before) {
        Set-NetIPInterface -InterfaceIndex $item.InterfaceIndex -AddressFamily IPv4 -Forwarding Enabled -ErrorAction Stop
    }
    Read-Host 'Test approved connection between private endpoints, then Enter'
} finally {
    foreach ($item in $before) {
        Set-NetIPInterface -InterfaceIndex $item.InterfaceIndex -AddressFamily IPv4 -Forwarding $item.Forwarding
    }
}
Get-NetIPInterface -InterfaceIndex @($i1,$i2) -AddressFamily IPv4
```

Verify both endpoints' source/return routing and firewalls. No route to the Internet is needed. If forwarding was already enabled before the test, restoration keeps it enabled. A single route or ping does not prove application access. For permanent Windows Server routing use supported RRAS design and role configuration, not blanket interface changes.

WinNAT provisioning uses `New-NetNat -Name ... -InternalIPInterfaceAddressPrefix ...` after a properly designed internal network exists; inspect existing NATs first, because WinNAT has constraints around internal prefixes and may already serve Hyper-V/container workloads. `Remove-NetNat` deletes the named translation configuration and disrupts its sessions. A static mapping publishes a destination through NAT; it is not a listener or firewall allow rule by itself. Do not add Internet-facing mappings to this lab.

## 4. Wi-Fi, wired access and VPN authentication

An Ethernet link or Wi-Fi association is not proof the endpoint is authorized. IEEE 802.1X controls attachment to a protected port. A supplicant (client) exchanges EAP authentication messages with an authenticator (switch/AP), which may use RADIUS to reach a Network Policy Server (NPS).

```mermaid
sequenceDiagram
    participant C as Windows supplicant
    participant A as Switch or AP
    participant N as NPS (RADIUS)
    participant D as AD / certificate validation
    C->>A: EAPOL authentication
    A->>N: RADIUS Access-Request
    N->>D: Check identity and policy
    D-->>N: Validation result
    N-->>A: Access-Accept or Access-Reject
    A-->>C: Permit or deny network attachment
    Note over C,A: DHCP/IP follows authorized attachment
```

| Authentication type | Meaning |
|---|---|
| Personal Wi-Fi PSK | Shared secret or SAE-based personal authentication (depending on WPA version) |
| PEAP | Protected EAP tunnel, commonly inner credential-based authentication |
| EAP-TLS | Certificate-based authentication; validate issuing chain, names, identity and policy |
| RADIUS | Transfers authentication/authorization/accounting between NAS and policy server; protect communication and shared secrets |

Windows WLAN/Wired AutoConfig and the network driver handle adapter/profile behavior. NPS evaluates connection request policies and network policies; policies define conditions, constraints and settings. NPS is not a DHCP server. See [Netsh WLAN profile management](../../tools/docs/netsh.md) and [certificates](../../certificates/docs/certificates-complete.md).

```powershell
Get-Service -Name WlanSvc,dot3svc -ErrorAction SilentlyContinue
netsh.exe wlan show interfaces
netsh.exe wlan show profiles
netsh.exe wlan show drivers
netsh.exe lan show interfaces
Get-WinEvent -ListLog '*WLAN*'
Get-WinEvent -ListLog '*Wired*'
```

On NPS, Security 6272 indicates access granted and 6273 denied when the Network Policy Server audit subcategory is configured. Accounting files are separate, often under `%SystemRoot%\System32\LogFiles` when enabled. Check NAS identity, user/computer identity, authentication method, policy, reason code and timestamps; do not export shared secrets.

### 4.1 VPN routes and authentication

A VPN creates an authenticated and commonly encrypted logical path between networks or a client and gateway. In a full tunnel, default traffic generally uses the tunnel; in a split tunnel, specific prefixes use it. Effective route and DNS policy determine actual behavior. VPN connection success does not guarantee access to a remote service.

| Technology | Layer and considerations |
|---|---|
| IKEv2/IPsec | IKE negotiates security associations; IPsec protects IP traffic; UDP 500/4500 commonly relevant |
| SSTP | Encapsulates PPP over TLS over TCP 443 |
| L2TP/IPsec | Legacy deployment combines L2TP and IPsec; check organization policy and client/server support |
| PPTP | Obsolete insecure design; do not deploy |
| Always On VPN | Managed user/device connection policy; identity, routing and certificates matter |

```powershell
Get-VpnConnection
Get-VpnConnection -AllUserConnection
Get-NetIPConfiguration -All
Get-NetRoute -AddressFamily IPv4
Get-DnsClientServerAddress
Get-DnsClientNrptPolicy
Get-WinEvent -ListLog '*Ras*'
```

Common profile-management cmdlets: `Add-VpnConnection`, `Set-VpnConnection`, `Add-VpnConnectionRoute -ConnectionName ... -DestinationPrefix ... -RouteMetric ...`, `Remove-VpnConnectionRoute` and `Remove-VpnConnection`. Choose per-user vs all-user profile explicitly. Configure server address, tunnel type, approved EAP/authentication and certificate validation with the organization's VPN design. Do not enter passwords in command history or bypass validation.

A safe exercise is to inspect an already-approved lab VPN disconnected and connected. Compare route, IP, interface metric and DNS snapshots and test the intended internal service. Remove no routes or profiles belonging to a real network. RRAS/NPS and client RasClient logs are separate sources; enumerate provider channels and inspect reason codes, rather than treating a disconnect event alone as compromise.

## 5. Proxy paths and troubleshooting

An HTTP proxy receives a client request and forwards it (or establishes a tunnel for HTTPS CONNECT); it is not synonymous with a router or NAT. WinHTTP settings support applications using WinHTTP; interactive user/browser settings may differ. Applications can use their own proxy/PAC (proxy auto-configuration) logic.

```powershell
netsh.exe winhttp show proxy
Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' |
    Select-Object ProxyEnable, ProxyServer, AutoConfigURL
Get-ChildItem Env: | Where-Object Name -match 'proxy'
```

Proxy environment variables may contain sensitive credentials; inspect locally only, do not export raw values. No proxy reset is needed for inspection.

| Symptom | First evidence |
|---|---|
| Listener exists but remote TCP fails | Route, NIC, profile, effective rules and WFP evidence |
| Firewall local allow not applied | ActiveStore, GPO merge, conflicting block and profile |
| NAT session exists, application fails | Reverse route, remote listener, TLS/application, mapping lifetime |
| Wi-Fi connected but no IP | 802.1X authorization, VLAN, DHCP path |
| NPS denies | Reason code, RADIUS client/NAS, matching policy, identity/cert validity |
| VPN connected but domain inaccessible | Route selection, internal DNS and SRV, time and access policy |
| Browser succeeds but service fails | Service identity, WinHTTP vs browser proxy, TLS trust |

**References:** [WFP architecture](https://learn.microsoft.com/en-us/windows/win32/fwp/windows-filtering-platform-start-page) · [Firewall rules](https://learn.microsoft.com/en-us/windows/security/operating-system-security/network-security/windows-firewall/rules) · [NetSecurity](https://learn.microsoft.com/en-us/powershell/module/netsecurity/) · [NetNat](https://learn.microsoft.com/en-us/powershell/module/netnat/) · [Hyper-V NAT](https://learn.microsoft.com/en-us/virtualization/hyper-v-on-windows/user-guide/setup-nat-network) · [Network Policy Server](https://learn.microsoft.com/en-us/windows-server/networking/technologies/nps/nps-top) · [VpnClient](https://learn.microsoft.com/en-us/powershell/module/vpnclient/)

[← 09.03 DNS and DHCP](dns-dhcp-implementation.md) · [10 Active Directory and Group Policy →](../../active-directory/docs/active-directory-complete.md)

For server implementation and policy/accounting, continue to [15.05 NPS](../../server-roles/docs/nps-radius.md) and [15.06 RRAS VPN](../../server-roles/docs/rras-vpn.md).
