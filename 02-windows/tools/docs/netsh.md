# Netsh from first principles — the Windows network shell

**Chapter 16 · Further study 16.03 — Diagnostic tools**

[Main lesson](system-and-performance.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous further study](sysinternals.md) · [Next further study →](process-and-handles.md) · [Networking foundation](../../networking/docs/networking.md)

> 28 December 2026 · Draft / live test pending. Windows 11 and Windows Server 2022/2025 on-premises. Use a disposable VM with console access; wireless exercises require an actual Wi-Fi adapter and a personally controlled test access point (a virtual Ethernet adapter does not expose the host's Wi-Fi profiles). Commands are read-only unless marked otherwise. Run elevated only when necessary. Never change a production network or remote management interface for practice.

## 1. What netsh is and why it exists

Suppose Priya can open an internal website over Ethernet but not over Wi-Fi. Is the wireless adapter connected? Did DHCP provide an address? Does Windows have a route? Did the firewall block the request? Is the application using a proxy? These are separate questions, and each has a different owner inside Windows.

`netsh.exe` (network shell) is a native administrative executable that provides a common command interface for several of those owners. It is not a packet forwarder, network driver, network service, or a universal configuration database. It calls networking interfaces and configuration providers; the operating system continues networking when the shell exits.

A **context** [a group of commands for one component] is implemented by a helper loaded by netsh. Each context can have subcontexts, commands and parameters. The installed operating system and enabled roles determine which helpers are available.

```mermaid
flowchart TD
    A["Administrator: command line / PowerShell"] --> B["netsh.exe: parse context and parameters"]
    B --> C["interface: IP configuration APIs"]
    B --> D["wlan: Native Wi-Fi API"]
    B --> E["advfirewall: firewall policy APIs"]
    B --> F["winhttp: HTTP client configuration"]
    B --> G["trace: diagnostic ETW session"]
    C --> H["TCP/IP stack and network configuration"]
    D --> I["WLAN AutoConfig and Wi-Fi driver"]
    E --> J["Windows Firewall and WFP"]
    F --> K["WinHTTP application / service"]
    G --> L["ETL diagnostic file"]
    H --> M["Effective runtime state"]
    I --> M
    J --> M
    K --> M
```

Do not infer that every operation passes through the same service. A Wi-Fi connection request is handled by WLAN AutoConfig; a firewall rule belongs to the firewall policy system; a trace writes diagnostic evidence. Each has its own permissions, persistence and failure modes.

| Component | Function | Compare using |
|---|---|---|
| netsh | Native commands for multiple networking components | `Get-Command netsh.exe` |
| ipconfig | Display IP configuration; renew/release DHCP, flush resolver cache | `Get-NetIPConfiguration` |
| netstat | Connections, listeners, protocol statistics | `Get-NetTCPConnection` |
| route | IP routing table | `Get-NetRoute` |
| arp | IPv4 neighbor cache | `Get-NetNeighbor` |
| PowerShell NetTCPIP/NetAdapter | Object-based network administration | `Get-Command -Module NetTCPIP` |
| pktmon | Packet monitoring and capture | [Network diagnostics](network-diagnostics.md#4-firewall-and-packet-evidence) |

PowerShell does not implement netsh. It launches the executable and receives its output as text. Prefer the supported PowerShell module when an automation task needs structured objects and consistent filtering; learn netsh for contexts without equivalent cmdlets, older scripts, and diagnostics.

## 2. Discover the installed command hierarchy

### 2.1 Identify the executable and your environment

```powershell
Get-Command netsh.exe | Select-Object Name, Source, CommandType
(Get-Item "$env:SystemRoot\System32\netsh.exe").VersionInfo |
    Select-Object FileVersion, ProductVersion
Get-ComputerInfo | Select-Object WindowsProductName, OsBuildNumber
Get-NetAdapter | Format-Table Name, InterfaceDescription, Status, ifIndex
```

A typical installation resolves to `C:\Windows\System32\netsh.exe`. Use the executable name explicitly, rather than assuming an alias. Note the actual adapter name, interface index and operating system build. Do not assume every machine has an interface named Ethernet or Wi-Fi.

### 2.2 Read the grammar

```text
netsh [context] [subcontext] <command> [parameter=value ...]
netsh interface ipv4 show config name="Ethernet"
      context   sub    verb object  named parameter
```

- A **verb** specifies the operation: `show` reads, `add` creates, `set` modifies, `delete` removes. `reset` can alter many settings at once.
- The object follows the verb: `config`, `route`, `profile`, `rule`.
- Named parameters distinguish an interface, destination, policy store or field to change; spaces in names require quotes.
- The local help output is the authority for the installed context, parameter names, ranges and defaults. Not every context offers the same verbs.

```powershell
netsh.exe ?
netsh.exe interface ?
netsh.exe interface ipv4 ?
netsh.exe interface ipv4 show ?
netsh.exe interface ipv4 set address ?
netsh.exe wlan ?
netsh.exe wlan show profile ?
netsh.exe advfirewall firewall add rule ?
```

Read the output from the bottom-level help, not just the top-level list. If a command is absent, the helper may be unavailable or the syntax differs for that build. Do not install an unrelated role merely to make a command work.

### 2.3 Interactive, one-shot and script modes

```text
C:\> netsh
netsh> interface
netsh interface> ipv4
netsh interface ipv4> show interfaces
netsh interface ipv4> ..
netsh interface> ..
netsh> exit
```

The prompt tells you your current context. One-shot commands are easier to reproduce and audit. With `-c` you can select a context; `-f` executes a text script, and `dump` emits commands that may reconstruct portions of a configuration.

```powershell
netsh.exe -c "interface ipv4" show interfaces
netsh.exe interface ipv4 dump
```

A dump is neither a complete system backup nor a transaction [a group of changes that succeeds or fails as a unit]. Review it privately before replaying anything. It may contain sensitive configuration, obsolete interface names and operations that change connectivity. The global options for aliases and remote access are in the [official syntax](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/netsh); prefer approved PowerShell remoting for authorized remote administration and never put passwords on command lines.

### 2.4 Context map — what to learn where

| Context | What it controls or inspects | Related owner / prerequisite |
|---|---|---|
| `interface ipv4`, `interface ipv6` | IP addresses, routes, DNS server configuration, neighbors, MTU | TCP/IP and adapters |
| `interface tcp` | TCP stack settings | TCP/IP |
| `interface portproxy` | Existing TCP port-proxy mappings | IP Helper / TCP |
| `wlan` | Wi-Fi interface, profiles, connection, diagnostics | WLAN AutoConfig (WlanSvc) |
| `lan` | Wired 802.1X configuration | Wired AutoConfig (dot3svc) |
| `advfirewall` | Firewall policy, profiles, rules and log settings | MpsSvc, Windows Filtering Platform |
| `winhttp` | WinHTTP client proxy configuration | Application WinHTTP API |
| `http` | HTTP.sys reservations, TLS bindings and request queues | Kernel HTTP service |
| `winsock` | Socket provider catalog | Winsock |
| `trace` | Network tracing | Event Tracing for Windows (ETW) |
| `wfp` | Filtering Platform diagnostics, depending on build | Windows Filtering Platform |
| `dhcp`, `ras`, `routing` | Role-dependent/legacy administration | DHCP, RRAS and installed helpers |
| `dnsclient` | DNS client operations where exposed | DNS Client |

A context map is not a promise that all listed helpers exist. For DHCP, DNS, VPN and routing server administration, use role-specific supported PowerShell tools and read [Networking](../../networking/docs/networking.md#part-5-automatic-settings) and [server roles](../../server-roles/docs/roles-operations.md).

## 3. IP addresses, routing and the TCP stack

Read the [addressing lesson](../../networking/docs/networking.md#part-3-addresses-and-paths) if prefix lengths, next hops or DHCP are unfamiliar.

### 3.1 The settings and where they take effect

An adapter has link state, an interface index, zero or more IP addresses, a prefix length, and associated DNS settings. Routes belong to a routing table. A route chooses the destination prefix, next hop and interface; address configuration does not guarantee reachability. A DHCP lease is time-limited configuration supplied by a server. A manually configured DNS server can override the expected DHCP DNS settings.

```powershell
netsh.exe interface show interface
netsh.exe interface ipv4 show interfaces
netsh.exe interface ipv4 show config
netsh.exe interface ipv4 show addresses
netsh.exe interface ipv4 show dnsservers
netsh.exe interface ipv4 show route store=active
netsh.exe interface ipv4 show route store=persistent
netsh.exe interface ipv4 show neighbors
netsh.exe interface ipv4 show subinterfaces
```

```text
Illustrative output (not captured; labels vary by version/language):
Configuration for interface "Ethernet"
    DHCP enabled:                         Yes
    IP Address:                           192.168.50.20
    Subnet Prefix:                        192.168.50.0/24
    Default Gateway:                      192.168.50.1
    DNS servers configured through DHCP:  192.168.50.10
```

Interpretation: the client has an IPv4 address in a /24 network, a gateway for other networks and a DNS server. This does not establish that the gateway is alive, the DNS server answers, or a website is listening.

| Read command | Important output | Next verification |
|---|---|---|
| `show interfaces` | Index, metric, MTU, state, name | `Get-NetAdapter` |
| `show addresses` | Address and prefix; configuration origin where displayed | `Get-NetIPAddress` |
| `show dnsservers` | DHCP/static and addresses | `Get-DnsClientServerAddress`; `Resolve-DnsName` |
| `show route store=active` | Current route entries | `Find-NetRoute -RemoteIPAddress <lab-IP>` |
| `show route store=persistent` | Routes intended to persist | Compare active entries |
| `show neighbors` | Cached IP-to-link-layer mapping and state | `Get-NetNeighbor`; compare after known lab traffic |
| `show subinterfaces` | MTU and byte counts | `Get-NetAdapterStatistics` |

Active and persistent stores are distinct: active means current configuration; persistent means configuration intended to survive restart. Policy, DHCP or services may still change effective state later. Always query the effective state.

### 3.2 Change one isolated client's IPv4 and DNS settings

**Write lab:** only a second disposable client with an isolated adapter, no domain membership, no useful routes, a console, and a snapshot. Confirm the adapter began as DHCP for both address and DNS; otherwise do not use this rollback. Substitute your actual interface and verified free addresses. Example below uses an isolated network 192.168.50.0/24 with lab DNS 192.168.50.10; it intentionally creates no gateway.

```powershell
$nic = 'LabEthernet'
Get-NetAdapter -Name $nic -ErrorAction Stop
netsh.exe interface ipv4 show config name="$nic"
netsh.exe interface ipv4 set address ?
netsh.exe interface ipv4 set dnsservers ?
```

Read the illustrated configuration first. Stop unless DHCP was enabled and DNS came from DHCP, and ensure the fixed address is reserved for this lab.

```powershell
# Write: replace existing IPv4 configuration on this interface.
netsh.exe interface ipv4 set address name="$nic" source=static address=192.168.50.20 mask=255.255.255.0 gateway=none
if ($LASTEXITCODE -ne 0) { throw 'Address change failed; inspect before continuing' }
# Write: use the lab DNS server.
netsh.exe interface ipv4 set dnsservers name="$nic" source=static address=192.168.50.10 validate=yes
if ($LASTEXITCODE -ne 0) { throw 'DNS change failed; restore the recorded baseline' }

netsh.exe interface ipv4 show config name="$nic"
Get-NetIPConfiguration -InterfaceAlias $nic
Resolve-DnsName -Name 'lab.example.test' -Server 192.168.50.10
```

The last query expects an answer only if you created that record on the isolated DNS server. `validate=yes` asks netsh to validate the server; a successful configuration is still not proof that all application queries work. `set address` may remove previous static addresses and gateways; `set dnsservers` replaces the selection. For a second approved DNS server, `add dnsservers` accepts `index=2` to choose its position; do not invent a secondary address.

**Undo:** restore DHCP address and DNS separately and verify against the original baseline.

```powershell
netsh.exe interface ipv4 set address name="$nic" source=dhcp
netsh.exe interface ipv4 set dnsservers name="$nic" source=dhcp
netsh.exe interface ipv4 show config name="$nic"
Get-NetIPConfiguration -InterfaceAlias $nic
```

If rollback fails, recover the snapshot from the console. Never use these instructions on a DC, the adapter carrying your remote session, or an existing static server. Compare PowerShell equivalents in [3.3](../../networking/docs/networking.md#33-set-the-first-server-address) and [3.4](../../networking/docs/networking.md#34-restore-a-disposable-client-to-dhcp).

### 3.3 Routes, IPv6 and neighbors

```powershell
netsh.exe interface ipv6 show interfaces
netsh.exe interface ipv6 show addresses
netsh.exe interface ipv6 show route
netsh.exe interface ipv6 show neighbors
netsh.exe interface ipv6 show prefixpolicies
netsh.exe interface ipv4 add route ?
netsh.exe interface ipv4 delete route ?
```

A neighbor entry is a link-local mapping, not a proof of identity; IPv4 uses ARP and IPv6 uses Neighbor Discovery. Routes choose the longest matching prefix and then relevant route/interface metrics. See [the routing exercise](../../networking/docs/networking.md#37-practise-a-temporary-route) for an isolated topology with a real next hop. If using netsh there, inspect `prefix=`, `interface=`, `nexthop=`, `metric=` and `store=active` in local help; remove the same specific route after verification. Do not add a default route or disable IPv6 to fix a name-resolution problem.

### 3.4 TCP behavior and socket usage

```powershell
netsh.exe interface tcp show global
netsh.exe interface ipv4 show dynamicportrange protocol=tcp
netsh.exe interface ipv4 show dynamicportrange protocol=udp
netsh.exe interface ipv4 show excludedportrange protocol=tcp
netsh.exe interface ipv4 show tcpconnections
netsh.exe interface ipv4 show tcpstats
netsh.exe interface ipv4 show udpstats
netsh.exe interface portproxy show all
Get-NetTCPConnection -State Listen | Select-Object LocalAddress, LocalPort, OwningProcess
```

Dynamic ports are the local allocation range, commonly used for outbound connections; excluded ranges are reserved from ordinary allocation. A listening port can belong to a process, a kernel service or a forwarding mechanism. A port-proxy mapping forwards TCP between listening and destination endpoints; its presence is not proof of a firewall allow rule, UDP support, or an active listener.

TCP global settings (such as receive window auto-tuning behavior) are system-wide. Read them first; do not copy performance tuning recommendations from another machine without a measured baseline and documented rollback. See [TCP connection lifecycle](../../networking/docs/networking.md#12-from-a-program-to-a-connection).

## 4. Wi-Fi from the radio to the saved profile

### 4.1 Four objects that people confuse

| Object | Meaning | Where to look |
|---|---|---|
| Interface | Actual Wi-Fi adapter in Windows | `wlan show interfaces` |
| SSID | Network name advertised by the access point | `wlan show networks` |
| BSSID | Identifier (usually MAC address) of a particular access point radio | `wlan show networks mode=bssid` |
| Profile | Saved connection settings for an SSID, including authentication configuration | `wlan show profiles` |

A profile name may differ from its SSID. Multiple access points may share the same SSID. Wi-Fi signal strength is not internet throughput. A saved profile is not evidence of a current connection.

```mermaid
flowchart TD
    A["Adapter / driver enabled"] --> B["Scan: discover SSID and BSSID"]
    B --> C["Select saved profile / policy"]
    C --> D["Associate with access point"]
    D --> E{"Authentication"}
    E -->|Personal| F["WPA2/WPA3 personal: shared secret"]
    E -->|Enterprise| G["802.1X / EAP: user, machine or certificate"]
    F --> H["Protected Wi-Fi link"]
    G --> H
    H --> I["DHCP / static address"]
    I --> J["DNS and route selection"]
    J --> K["TCP / application request"]
```

WLAN AutoConfig (`WlanSvc`) manages scanning, saved profiles and connections using the Native Wi-Fi API. The driver implements radio and link functions. Some profile settings are supplied by Group Policy and cannot be altered by an ordinary user. Personal Wi-Fi uses a shared secret; enterprise Wi-Fi uses an EAP [Extensible Authentication Protocol] method, often certificates or user/machine credentials, and can depend on NPS/RADIUS. Enterprise authentication is not simply a saved shared Wi-Fi password.

### 4.2 Read-only wireless commands

```powershell
Get-Service WlanSvc -ErrorAction SilentlyContinue
Get-NetAdapter
netsh.exe wlan show interfaces
netsh.exe wlan show drivers
netsh.exe wlan show networks mode=bssid
netsh.exe wlan show profiles
netsh.exe wlan show profiles interface="Wi-Fi"
netsh.exe wlan show profile name="LabWiFi" interface="Wi-Fi"
netsh.exe wlan show filters
netsh.exe wlan show autoconfig
netsh.exe wlan show settings
```

If Windows restricts network scan/location data, respect its privacy settings and policy. A VM with virtual Ethernet and a server without Wireless LAN Service will not behave like a laptop with a supported adapter. Use local help for other available commands such as `show wirelesscapabilities`.

```text
Illustrative interface output:
    Name                   : Wi-Fi
    State                  : connected
    SSID                   : LabWiFi
    BSSID                  : 02:00:00:00:00:01
    Authentication         : WPA2-Personal
    Cipher                 : CCMP
    Channel                : 36
    Receive rate (Mbps)    : 144.4
    Signal                 : 82%
    Profile                : LabWiFi
```

`Authentication` and `Cipher` describe the link security mode. Receive/transmit rate is a negotiated link rate, not application speed; signal percentage is reported by the driver. If state is disconnected, first diagnose association and authentication. Do not start by changing DNS.

### 4.3 Inspect the saved key for your own lab Wi-Fi profile

Connect once through Windows Settings to a disposable, personally controlled hotspot with a unique test password; save that connection. Use a profile named `LabWiFi` (or substitute the exact name). This lab is for verifying a password you created and are authorized to view, not retrieving another user's credentials.

```powershell
netsh.exe wlan show profiles
netsh.exe wlan show profile name="LabWiFi" interface="Wi-Fi"
```

The normal output lists connection and security settings without revealing the actual key. On supported Windows builds, for this **single authorized personal test profile** you can inspect the saved key locally:

```powershell
netsh.exe wlan show profile name="LabWiFi" interface="Wi-Fi" key=clear
```

```text
Illustrative output (no real password):
    Authentication         : WPA2-Personal
    Security key           : Present
    Key Content            : [not reproduced in this handbook]
```

- `key=clear` requests that the stored key be shown in readable form, subject to the caller's access and operating system policy. It neither cracks Wi-Fi nor obtains a secret from a nearby network.
- A profile may be enterprise 802.1X, lack a saved shared key, be unavailable to the caller, or be controlled by policy. A missing `Key Content` is not permission to bypass protections.
- Keep this command local: do not enable transcription for the exercise, redirect output, copy it into tickets or Git, or repeat it across profiles or machines. If transcription or monitoring is mandatory, skip the key-display exercise. Never disable organizational controls.
- Supported APIs such as [WlanGetProfile](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/nf-wlanapi-wlangetprofile) return profile XML, with access checks for readable key material. Profile internals and storage locations are implementation details; do not extract or edit credential files. The supported profile commands are the administration interface.

**Proves:** the approved profile is saved and the authorized caller can inspect its saved key. **Does not prove:** the hotspot still accepts that key, the network is safe, or any internet connection succeeds.

### 4.4 Profile lifecycle and connection management

Profiles contain configuration such as SSID, connection mode, authentication and cipher settings. All-user profiles can be available across user sessions; current-user profiles are scoped to a user; policy profiles follow management policy. Exact profile ordering and access are visible on the installed machine.

| Operation | Syntax (replace lab names) | Consequence |
|---|---|---|
| Show details | `wlan show profile name="LabWiFi"` | Read |
| Connect | `wlan connect name="LabWiFi" interface="Wi-Fi"` | Changes active connection |
| Disconnect | `wlan disconnect interface="Wi-Fi"` | Interrupts connection |
| Export | `wlan export profile name="LabWiFi" folder="C:\LabPrivate" interface="Wi-Fi"` | Writes sensitive configuration XML; omit `key=clear` |
| Import | `wlan add profile filename="C:\LabPrivate\lab.xml" interface="Wi-Fi" user=current` | Creates/updates a local profile |
| Manual mode | `wlan set profileparameter name="LabWiFi" interface="Wi-Fi" ConnectionMode=manual` | Stops automatic connection for that profile |
| Auto mode | same command with `ConnectionMode=auto` | Enables automatic connection |
| Forget | `wlan delete profile name="LabWiFi" interface="Wi-Fi"` | Removes exactly that saved profile |

**Write lab:** use only the profile you just created. Verify in Settings and with `show profile` that its baseline connection mode is automatic; if not, skip the change.

```powershell
# Change one test profile.
netsh.exe wlan set profileparameter name="LabWiFi" interface="Wi-Fi" ConnectionMode=manual
netsh.exe wlan show profile name="LabWiFi" interface="Wi-Fi"
# Restore the recorded automatic mode.
netsh.exe wlan set profileparameter name="LabWiFi" interface="Wi-Fi" ConnectionMode=auto
netsh.exe wlan show profile name="LabWiFi" interface="Wi-Fi"
```

An export is a configuration artifact, not a guaranteed transferable working credential; protected key data can be tied to its original machine or user. If practising export/import, use an approved private directory, inspect the generated file name, do not overwrite an unrelated profile, and delete private test artifacts when finished. Forget the disposable profile using the exact name only if it was newly created for this exercise.

### 4.5 WLAN logs and the wired equivalent

```powershell
netsh.exe wlan show wlanreport
Get-WinEvent -ListLog 'Microsoft-Windows-WLAN-AutoConfig/Operational'
Get-WinEvent -FilterHashtable @{
    LogName = 'Microsoft-Windows-WLAN-AutoConfig/Operational'
    StartTime = (Get-Date).AddMinutes(-15)
} -MaxEvents 15 | Select-Object TimeCreated, Id, LevelDisplayName, Message
```

The report location is printed by netsh; keep it private because it contains connection history and identifying details. Read event provider, time, interface and reason; availability and ID meanings depend on the provider/version. A successful connection does not mean DHCP or DNS succeeded. Do not assume an event exists if that channel was disabled. The [wireless troubleshooting lesson](../../networking/docs/networking.md#81-diagnose-wi-fi-before-changing-ip-settings) links the next layers.

For wired 802.1X, inspect `Get-Service dot3svc`, `netsh.exe lan show interfaces` and `netsh.exe lan show profiles` if the context is installed. Wired authentication uses Wired AutoConfig, not WLAN AutoConfig. Read [enterprise access](../../networking/docs/networking.md#82-follow-an-enterprise-access-decision), [certificates](../../certificates/docs/certificates-complete.md) and [authentication](../../authentication/docs/authentication-complete.md) before changing EAP policy.

## 5. Windows Firewall profiles, policy, rules and evidence

The firewall has Domain, Private and Public profiles. Different interfaces may use different profiles. Rules can be created locally or by Group Policy; an effective rule can differ from what is present in a local store. Windows Filtering Platform (WFP) implements filtering through multiple network stack layers. The firewall is one policy user of WFP.

```powershell
Get-NetConnectionProfile
netsh.exe advfirewall show allprofiles
netsh.exe advfirewall show currentprofile
netsh.exe advfirewall show allprofiles logging
netsh.exe advfirewall firewall show rule name=all
netsh.exe advfirewall monitor show firewall
Get-NetFirewallRule -PolicyStore ActiveStore |
    Select-Object -First 15 DisplayName, Enabled, Direction, Action
```

For a specific named rule use `netsh.exe advfirewall firewall show rule name="Exact name" verbose`. Read direction (in/out), enabled status, action, applicable profile, protocol, program/service, addresses and ports. A rule existing in a store is not proof of a particular filtering decision.

### 5.1 A scoped write lab with rollback

Follow [networking 7.4](../../networking/docs/networking.md#74-prove-a-block-and-an-allow-without-disabling-the-firewall) first. On an isolated **Private-profile** client, use a verified reachable test server at 192.168.50.10 listening on TCP 8080. This example blocks only outbound connections to that address/port and is not a production security policy.

```powershell
$target = '192.168.50.10'
$rule = 'Handbook-Netsh-' + [guid]::NewGuid().ToString('N')
Get-NetConnectionProfile
Test-NetConnection -ComputerName $target -Port 8080
```

Stop unless the active lab path is Private and the TCP baseline succeeds. Use the same shell so `$rule` remains available.

```powershell
try {
    netsh.exe advfirewall firewall add rule name="$rule" dir=out action=block protocol=TCP remoteip=$target remoteport=8080 profile=private
    if ($LASTEXITCODE -ne 0) { throw 'Rule creation failed' }
    netsh.exe advfirewall firewall show rule name="$rule" verbose
    Test-NetConnection -ComputerName $target -Port 8080
} finally {
    netsh.exe advfirewall firewall delete rule name="$rule"
}
Test-NetConnection -ComputerName $target -Port 8080
```

Expected: initial connection succeeds, scoped new TCP test fails with the block, then succeeds after removal. If it does not, verify the profile and effective policies; a rule can be ignored by policy that disallows local rules. Retain the exact unique name until cleanup is confirmed. Do not disable the firewall or delete all rules.

### 5.2 Firewall text logs versus Security events

```powershell
netsh.exe advfirewall show allprofiles logging
Get-NetFirewallProfile |
    Select-Object Name, LogFileName, LogMaxSizeKilobytes, LogAllowed, LogBlocked
```

The common text log is `%SystemRoot%\System32\LogFiles\Firewall\pfirewall.log` (verify actual per-profile path). Its maximum size is in KB; the firewall log handles its own bounded file lifecycle. Logging successful or blocked connections is a profile configuration, whereas Security events (for example 5152, 5156, 5157) depend on the corresponding Advanced Audit Policy filtering platform subcategories. Rule-change events such as 4946–4948 depend on separate audit settings. Text logs, ETW and Security event logs are not interchangeable. See [logging — firewall decisions and changes](../../logging/docs/logging.md#613-firewall-decisions-and-changes) for enablement, event interpretation and rollback.

The local help for `netsh advfirewall set currentprofile logging ?` describes settings such as `filename`, `maxfilesize`, `droppedconnections` and `allowedconnections`. Do not enable high-volume auditing or change profile retention without a baseline and rollback plan. See [log lifecycle](../../logging/docs/log-lifecycle.md).

## 6. Proxy, HTTP.sys and Winsock three different layers

### 6.1 WinHTTP proxy configuration

A proxy is an intermediary that makes or relays requests for a client. WinHTTP is a Windows HTTP API used by some services and applications. It is not a general packet route, and a browser may use different user, system or application settings.

```powershell
netsh.exe winhttp show proxy
netsh.exe winhttp dump
netsh.exe winhttp ?
```

Illustrative result: `Direct access (no proxy server).` This describes the reported WinHTTP configuration, not every application. Newer builds may expose `show advproxy`; discover support locally. Inspect the client's own settings, account and logs as well.

| Configuration command | Meaning |
|---|---|
| `set proxy proxy-server=... bypass-list=...` | Configure static proxy and destinations that bypass it |
| `import proxy source=ie` | Import supported legacy user Internet Options proxy settings; not the settings of every browser |
| `reset proxy` | Reset static WinHTTP proxy configuration to direct access; **not** a generic fix |
| `show proxy` / `dump` | Read current settings or script representation |

These are syntax references, not commands to run against an existing managed computer. A proxy change can interrupt updates, logging agents and applications. For a real controlled exercise, configure an approved test proxy on an isolated client, record the exact prior values and verify using an actual WinHTTP client in the same security context; restore the baseline, not always direct access. Compare the [browser versus service lesson](../../networking/docs/networking.md#83-compare-a-browser-with-a-background-service).

### 6.2 HTTP.sys (server-side HTTP)

```powershell
netsh.exe http show urlacl
netsh.exe http show sslcert
netsh.exe http show iplisten
netsh.exe http show servicestate
```

HTTP.sys is Windows' kernel HTTP driver used by services including IIS. A URL reservation is a permission to register a URL namespace, not a firewall opening or an application sign-in rule. A TLS binding associates a certificate with an endpoint; a binding is not proof of a healthy application. A request queue belongs to the HTTP service path. Inspect `show servicestate` to help separate a kernel HTTP listener from user-mode application queues.

Use [IIS application pools](../../server-roles/docs/iis-implementation.md), [AD FS](../../ad-fs/docs/ad-fs-complete.md) and [certificates](../../certificates/docs/certificates-complete.md) for component-owned setup, certificate chain and application authentication. Do not add/delete URL ACLs or TLS bindings on a shared server by guessing.

### 6.3 Winsock and reset commands

```powershell
netsh.exe winsock show catalog
netsh.exe winsock ?
```

Winsock is the Windows sockets API and provider system. Its catalog records networking providers; a catalog entry is not a live TCP connection. `winsock reset` changes the catalog and may require restart. `interface ipv4 reset` affects IP configuration. Both are broad repair operations with possible application and connectivity impact, not ordinary diagnostics. Establish the failing layer and plan recovery before considering either; do not run them in this lesson.

## 7. Netsh trace evidence, not a configuration command

ETW [Event Tracing for Windows] records selected provider events to a session; an ETL file is the resulting trace file. Depending on settings, network trace sessions may include packets, provider events and reports. This is not the Windows Event Log EVTX channel format.

```powershell
netsh.exe trace show scenarios
netsh.exe trace show providers
netsh.exe trace show status
netsh.exe trace start ?
netsh.exe trace stop ?
```

### 7.1 A short trace with bounded size

Use an elevated console on an isolated VM with a private writable folder. Confirm there is no existing trace and the `InternetClient` scenario is listed. An existing unrelated trace must not be stopped. This example avoids explicit packet capture; provider events can still reveal sensitive data.

```powershell
$trace = Join-Path $env:TEMP ("HandbookNetsh-" + [guid]::NewGuid().ToString('N') + '.etl')
netsh.exe trace start scenario=InternetClient capture=no report=no persistent=no tracefile="$trace" maxsize=64 filemode=circular overwrite=no
if ($LASTEXITCODE -ne 0) { throw 'Trace start failed; do not stop another trace' }
try {
    # Use a known lab DNS name or run one isolated test request.
    Resolve-DnsName -Name 'lab.example.test'
} finally {
    netsh.exe trace stop
}
netsh.exe trace show status
Get-Item -LiteralPath $trace | Select-Object Name, Length, LastWriteTime
```

`maxsize=64` limits the trace size in MB, circular mode overwrites older trace contents when full, and `persistent=no` avoids continuing across restart. The trace proves that a diagnostic session was created; inspecting its actual records is necessary to prove a particular network event appeared.

Use supported ETL analysis tools or `netsh trace convert ?` to discover the local conversion options. Packet capture (`capture=yes`) requires explicit authorization, a narrow lab scope and a reason; it may collect sensitive payloads. For a controlled packet-level DNS lab see [networking 9.5](../../networking/docs/networking.md#95-capture-a-single-dns-exchange). For WFP diagnostics see `netsh wfp ?`; some read-style diagnostic commands generate XML files. Review file locations and privacy before running. Remove private ETL/report artifacts only after the exercise and required evidence retention is satisfied.

## 8. Automation: native output is not a PowerShell object

```powershell
$output = & netsh.exe interface ipv4 show config 2>&1
$exit = $LASTEXITCODE
if ($exit -ne 0) { throw "netsh failed with exit code $exit" }
$output | Select-Object -First 15

# Prefer structured data when equivalent:
Get-NetIPConfiguration |
    Select-Object InterfaceAlias, InterfaceIndex, IPv4Address, IPv4DefaultGateway
Get-NetTCPConnection -State Listen |
    Sort-Object LocalPort |
    Select-Object LocalAddress, LocalPort, OwningProcess
```

Text labels may be translated or changed by a Windows build. A zero exit code does not prove your intended configuration is effective. Read back the change, perform a functional test, and check the corresponding event provider if relevant. A native command does not automatically throw a PowerShell terminating error on nonzero exit under all engines/settings. The [PowerShell engine](../../powershell/docs/powershell-complete.md#13-powershell-execution-architecture-terminal-host-engine-and-os) explains native invocation and the [command reference](../../powershell/docs/powershell-complete.md#112-native-utilities-that-powershell-calls) maps the native families.

## 9. Diagnose one broken Wi-Fi request in order

```mermaid
flowchart TD
    A["Wi-Fi interface exists and is enabled?"] -->|No| B["Check adapter, driver, WlanSvc and policy"]
    A -->|Yes| C["Associated and authenticated?"]
    C -->|No| D["Inspect profile, WLAN event reason and EAP"]
    C -->|Yes| E["Valid IP address and DHCP / static configuration?"]
    E -->|No| F["Check lease and actual interface configuration"]
    E -->|Yes| G["Correct route and next hop?"]
    G -->|No| H["Inspect routing and neighbor state"]
    G -->|Yes| I["DNS answer and destination TCP port?"]
    I -->|No| J["Check DNS, listener and firewall policy"]
    I -->|Yes| K["Application proxy, TLS or authentication?"]
    K --> L["Correlate application and event evidence"]
```

| Symptom | First command | What that cannot prove |
|---|---|---|
| Wireless context missing | `netsh ?`; `Get-Service WlanSvc` | Whether a physical adapter is available |
| SSID found but authentication fails | `wlan show interfaces`; WLAN operational log | Whether the saved key is correct |
| Connected but address absent | `interface ipv4 show config` | Whether the DHCP server got the request |
| Correct IP but no internal hostname | `interface ipv4 show dnsservers`; `Resolve-DnsName` | Whether the application cached an old answer |
| Hostname resolves but port fails | `show route`; `Test-NetConnection`; effective firewall rules | Whether a specific rule blocked a particular packet |
| Browser works but service fails | `winhttp show proxy`; service logs | Whether the service actually uses WinHTTP |
| HTTPS binding suspected | `http show sslcert` | Whether a TLS handshake or authorization succeeded |

### Questions to answer without memorizing

1. Why is netsh not the service handling network traffic?
2. What distinguishes an SSID, BSSID and profile?
3. Does an enterprise EAP profile necessarily contain a Wi-Fi PSK?
4. What differs between an active and persistent store?
5. Why does a local firewall rule not prove an effective block?
6. Why is a proxy configuration not a routing entry?
7. What separates a URL reservation, TLS binding and actual application listener?
8. When do you choose an ETL trace instead of an EVTX channel?
9. Why is parsing native text less reliable than selecting PowerShell object properties?

Complete the questions before proceeding to [network diagnostics](network-diagnostics.md), [Windows logging](../../logging/docs/logging.md), and [security](../../security/docs/security-complete.md). Use the [depth review](../../overview/docs/windows-depth-review.md) to select the next tool or subsystem.

## 10. Official documentation and validation status

Microsoft Learn: [Netsh command and context syntax](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/netsh) · [Interface](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/netsh-interface) · [WLAN](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/netsh-wlan) · [LAN](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/netsh-lan) · [WinHTTP](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/netsh-winhttp) · [HTTP](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/netsh-http) · [Advanced firewall](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/netsh-advfirewall) · [Firewall logging](https://learn.microsoft.com/en-us/windows/security/operating-system-security/network-security/windows-firewall/configure-logging) · [Trace](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/netsh-trace) · [Dump](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/netsh-dump).

**Validation status:** written against published documentation; output examples are illustrative, not measured captures. Test all syntax and exercises on the target Windows build with local context help; verify output, policy precedence, permissions and restoration. This chapter teaches the principal networking contexts and discovery method, not every role-specific or historical helper option. Expand role-specific commands within their owning lessons rather than duplicating configuration in this chapter.

[Chapter 16](../../16-tools/README.md) · [16.08 socket and packet tools](socket-packet-tools.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [17 Windows logging and auditing →](../../logging/docs/logging.md)
