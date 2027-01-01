# Windows Firewall, WFP and IPsec

**Chapter 19 · Further study 19.04**

[Main book](security-complete.md) · [Previous → ASR](attack-surface-protection.md) · [Next → AppLocker](applocker.md)

> Windows 11 / Server 2022–2025; use an isolated VM with console access. Read [interfaces and routes](../../networking/docs/interfaces-routing.md), [packet capture](../../networking/docs/transport-capture.md) and [firewall and VPN](../../networking/docs/firewall-vpn-routing.md). Live validation pending.

## 1. What a firewall actually filters

Windows Defender Firewall is a policy engine using Windows Filtering Platform (WFP), not a separate physical device. Base Filtering Engine (BFE) coordinates policy and filters; the Windows Firewall service (MpsSvc) manages firewall policy. WFP exposes layers, filters, providers, sublayers and callouts [registered modules that perform additional classification]. Windows and other security products can register their own filters.

```mermaid
flowchart LR
    A["Application / Winsock"] --> B["ALE connect or receive/accept"]
    B --> C["Transport and IP layers"]
    C --> D["Interface / network"]
    S["Firewall policy: GPO, local, profile"] --> M["MpsSvc / BFE"]
    M --> B
    M --> C
    P["IPsec policy / other WFP providers"] --> C
    B --> E["Optional audit events"]
    C --> E
```

Application Layer Enforcement (ALE) can classify a connection using its application, local and remote endpoints, user and other supported conditions. Packet layers can classify individual packets. A flow decision is often remembered for the flow; changing a rule is not proof that every existing connection immediately closes. Firewall is not a replacement for routing, application authentication, certificate validation or resource ACLs.

| Policy | What it answers |
|---|---|
| Domain profile | Network whose domain authentication is established |
| Private profile | Administrator-designated trusted private network |
| Public profile | Untrusted or not identified as another category |
| Inbound rule | May the remote peer initiate traffic to this endpoint? |
| Outbound rule | May this endpoint initiate traffic? |
| Edge traversal | Applicable inbound edge traversal behavior |
| Connection security rule | How IPsec peers authenticate and protect traffic |

Typical defaults block unsolicited inbound traffic and permit outbound traffic, but verify. Profiles can differ across interfaces. Rules are not processed as an administrator-defined sequential ACL. An explicit applicable block normally wins over an ordinary allow, subject to supported authenticated bypass and other documented conditions. GPO can control local-rule merging.

## 2. Inspect the effective policy from a terminal

```powershell
Get-Service BFE,MpsSvc
Get-NetConnectionProfile
Get-NetFirewallProfile -PolicyStore ActiveStore |
    Select-Object Name,Enabled,DefaultInboundAction,DefaultOutboundAction,
        AllowLocalFirewallRules,LogAllowed,LogBlocked,LogFileName
Get-NetFirewallRule -PolicyStore ActiveStore -Enabled True |
    Select-Object Name,DisplayName,Direction,Action,Profile,PolicyStoreSource
```

A rule object does not contain every match condition directly. Use associated filter cmdlets:

```powershell
$r = Get-NetFirewallRule -PolicyStore ActiveStore |
    Where-Object DisplayName -Like '*Remote Desktop*' |
    Select-Object -First 1
if ($r) {
    $r | Get-NetFirewallPortFilter
    $r | Get-NetFirewallAddressFilter
    $r | Get-NetFirewallApplicationFilter
    $r | Get-NetFirewallServiceFilter
    $r | Get-NetFirewallInterfaceFilter
}
Get-NetTCPConnection -State Listen | Sort-Object LocalPort
Get-NetUDPEndpoint | Sort-Object LocalPort
netsh advfirewall show allprofiles
```

| Command family | Purpose |
|---|---|
| Get/New/Set/Remove-NetFirewallRule | Read, create, modify or remove named rules |
| Get-NetFirewall*Filter | Expand rule condition types |
| Get/Set-NetFirewallProfile | Inspect/configure default actions and logging |
| Get-NetIPsecRule, Get-NetIPsecMainModeSA, Get-NetIPsecQuickModeSA | Inspect IPsec rule and negotiated security associations |
| netsh wfp show state | Diagnostic WFP state XML; may contain internal addresses and paths |
| Test-NetConnection -ComputerName HOST -Port PORT | TCP reachability test; not application-level authentication |

Use wf.msc for the GUI. Inspect Monitoring, not only the configured rule list. For domain policy, edit Computer Configuration > Policies > Windows Settings > Security Settings > Windows Defender Firewall with Advanced Security in a dedicated GPO; scope to your pilot computers. Prefer the NetSecurity PowerShell module for new automation.

## 3. Lab: prove one named outbound decision

Start a benign TCP service on a second disposable VM (for example the IIS lab's HTTP listener). Confirm the listener and initial connection first. Use a unique rule name, exact lab address and one port. Run as administrator on the client VM, never against your console-management connection.

```powershell
$server = '192.0.2.10' # Replace with the isolated lab server's actual IP
$port = 8080
$name = 'HB19-Block-LabWeb'
if (Get-NetFirewallRule -Name $name -ErrorAction SilentlyContinue) {
    throw 'Rule already exists; choose a new name'
}
Test-NetConnection -ComputerName $server -Port $port
try {
    New-NetFirewallRule -Name $name -DisplayName $name -Direction Outbound `
        -Action Block -Protocol TCP -RemoteAddress $server -RemotePort $port
    Get-NetFirewallRule -Name $name -PolicyStore ActiveStore
    Test-NetConnection -ComputerName $server -Port $port
} finally {
    Remove-NetFirewallRule -Name $name -ErrorAction SilentlyContinue
}
Test-NetConnection -ComputerName $server -Port $port
```

The expected result is success, then failure, then success using fresh connections. If the first test fails, troubleshoot the listener, address and route before modifying policy. A GPO that disallows local rules can make the middle test behave differently. No broad inbound access is required.

## 4. Follow the decision into logs

```powershell
auditpol /get /subcategory:"Filtering Platform Connection"
auditpol /get /subcategory:"Filtering Platform Packet Drop"
Get-WinEvent -FilterHashtable @{LogName='Security';Id=5152,5156,5157;
    StartTime=(Get-Date).AddMinutes(-10)} -MaxEvents 50
Get-WinEvent -ListLog '*Firewall*' | Select-Object LogName,IsEnabled
```

| Security event | Meaning |
|---|---|
| 5152 | Filtering Platform blocked a packet |
| 5154 / 5155 | Permitted / blocked an application from listening |
| 5156 / 5157 | Permitted / blocked a connection |
| 5158 / 5159 | Permitted / blocked a bind to a local port |
| 4946 / 4947 / 4948 | Firewall rule added / modified / deleted (audit policy dependent) |

Read application path, direction, source/destination IP and port, protocol, layer and filter runtime ID in XML. Runtime IDs are not stable cross-reboot rule identifiers. Audit success can produce high volume; use the [audit policy lab](../../logging/docs/audit-policy-implementation.md) to back up, enable selectively and restore. Profile logging writes a separate text file (often %SystemRoot%\System32\LogFiles\Firewall\pfirewall.log). Configure profile log path, size, allowed/dropped logging in wf.msc Properties > profile > Logging > Customize or with Set-NetFirewallProfile, with prior values recorded and restored. It is not the Security channel. See [file collection](../../collection/docs/file-log-collection.md).

## 5. Connection security and troubleshooting

IPsec connection security rules negotiate identities/keys and optionally require integrity or encryption. Firewall allow alone doesn't satisfy an IPsec requirement. Do not require IPsec for every production connection before peer compatibility and exceptions are tested. Inspect negotiated associations with Get-NetIPsecMainModeSA and Get-NetIPsecQuickModeSA. In your domain pilot select two lab peers, prefer an authenticated request before require, establish certificate or Kerberos trust according to policy, and verify SAs and application traffic. Keep console access.

A missing flow may be DNS, address selection, route, local listener, transport, local/remote filtering, IPsec or the application. Compare fresh connection timestamps at both endpoints and use pktmon from [transport capture](../../networking/docs/transport-capture.md). Never infer malicious activity from 5157 alone.

**References:** [WFP architecture](https://learn.microsoft.com/en-us/windows/win32/fwp/windows-filtering-platform-architecture-overview) · [ALE](https://learn.microsoft.com/en-us/windows/win32/fwp/application-layer-enforcement--ale-) · [Firewall rules](https://learn.microsoft.com/en-us/windows/security/operating-system-security/network-security/windows-firewall/rules).
