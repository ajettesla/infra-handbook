# Follow a Windows request across network boundaries

Use this as a diagnostic map. Confirm the actual listeners and direction before changing a firewall. Ports are common defaults. Every path has a purpose and an intended source group. Treat the return traffic as part of a stateful connection. Avoid a blanket allow list.

| Client to service | Transport and usual destination | Check after reachability |
|---|---|---|
| Client to DNS | UDP and TCP 53, DoH over HTTPS 443 where configured | Compare servers, question, answer and TTL. TCP can carry large replies and transfers |
| DHCP client and relay | IPv4 UDP 68 to 67, replies to 68, relay uses server port 67. IPv6 UDP 546/547 | Confirm segment, address offered and owning server |
| Domain member to DC | Kerberos TCP/UDP 88, password change 464, LDAP TCP 389, DC discovery can use UDP 389, SMB TCP 445 | Resolve site SRV records, inspect tickets, shares and actual policy refresh |
| LDAP clients | TCP 389 with optional StartTLS, LDAPS 636, Global Catalog 3268 or TLS 3269 | Validate hostname, issuer, bind and access to the requested attribute |
| DC and management RPC | Endpoint Mapper TCP 135, then selected dynamic port, typically TCP 49152–65535 on modern Windows unless constrained | A working mapper connection alone cannot verify a DCOM method or replication |
| AD management tools | AD Web Services TCP 9389 | Confirm ADWS service and AD cmdlet authorization |
| File client to server | SMB TCP 445. Legacy NetBIOS uses UDP 137/138 and TCP 139. SMB over QUIC uses UDP 443 on supported endpoints | Compare dialect, signing, encryption, user and share path. QUIC also needs certificate trust |
| Client to time source | NTP UDP 123 | `w32tm.exe /query /source` and `w32tm.exe /query /status` |
| Browser or application to web | HTTP TCP 80, HTTPS TCP 443, HTTP/3 can use UDP 443 | Check certificate hostname and application status separately from TLS transport |
| Management to target | WinRM TCP 5985 or HTTPS 5986, SSH TCP 22, RDP TCP/UDP 3389 | Check listener, identity, allowed endpoint and resulting operation |
| Desktop client via gateway | HTTPS TCP 443, possible UDP 3391 for RD Gateway, then gateway to internal RDP | Separate gateway policy from desktop logon rights |
| Network device to NPS | RADIUS UDP 1812 authentication, 1813 accounting | The registered RADIUS client is the access device. Compare request identifier and NPS reason code |
| Access device and endpoint | 802.1X EAP over LAN at layer 2 | Authentication can fail before a DHCP address exists |
| VPN and IPsec | SSTP over TCP 443. IKEv2 typically UDP 500/4500 and ESP IP protocol 50 when applicable | Confirm certificate, selected tunnel, routes, RRAS and network policy |
| Management station to monitoring device | SNMP queries typically UDP 161, traps to UDP 162 | Match version, device identity and collector. Prefer an appropriately protected management path |

SMB1 is a legacy protocol. CIFS can refer to the historical dialect or a service name in a Kerberos ticket. A `cifs/` SPN alone does not indicate SMB1. SMB2 and SMB3 negotiate capabilities. Signing provides integrity and encryption protects contents. Named pipes are local communication objects that can be accessed remotely over SMB. A named pipe creation alone says nothing about a remote connection. WebDAV provides file operations over HTTP(S) and can follow a separate proxy path.

## Compare what the client and server know

```powershell
# Client
Resolve-DnsName FS01.lab.example -DnsOnly
Test-NetConnection FS01.lab.example -Port 445
Get-ChildItem '\\FS01.lab.example\Reports' | Select-Object -First 1
Get-SmbConnection | Select-Object ServerName,ShareName,Dialect,Encrypted,UserName
Get-NetTCPConnection -State Established | Select-Object -First 15 LocalAddress,RemoteAddress,RemotePort,OwningProcess
Get-NetUDPEndpoint | Select-Object -First 10 LocalAddress,LocalPort,OwningProcess
# File server
Get-NetTCPConnection -State Listen -LocalPort 445
Get-SmbSession | Select-Object ClientComputerName,ClientUserName,NumOpens
Get-SmbServerConfiguration | Select-Object EnableSMB1Protocol,EnableSMB2Protocol,RequireSecuritySignature,EncryptData
```

UDP has no TCP-style established state. Identify the process at the observation time and compare its owner with server-side 4624, 5140 and 5145. A successful connection with an access denial means the path reached the service. Check both permission layers.

## Diagnose local name discovery and proxy use

Check `Get-DnsClientServerAddress`, `Get-DnsClientNrptPolicy -Effective` and `%SystemRoot%\System32\drivers\etc\hosts`. DNS suffix search, NetBIOS name service, LLMNR [link-local name resolution, port 5355] and mDNS [multicast DNS, UDP 5353] can explain differences between a short name and a full name. Availability depends on policy and application. WPAD [automatic web proxy discovery] can use DHCP or DNS. Verify the approved proxy source. Compare `netsh.exe winhttp show proxy` with the signed-in user's Internet Options for WinINet applications. A background service may never read that user's settings.

## Capture a bounded sample

On a disposable endpoint check `pktmon.exe status` and `pktmon.exe filter list` first. If a capture or shared filter set exists, leave it to its owner. With administrator rights use `pktmon.exe start help` and `pktmon.exe etl2pcap help` for installed options. For a clean test use a fresh private directory and one named filter.

```powershell
# Only in an otherwise unused lab capture session with $out set to a private folder
pktmon.exe filter add LabDNS -p 53
if ($LASTEXITCODE -ne 0) { throw 'Filter failed' }
try {
    pktmon.exe start --capture --comp nics --pkt-size 128 --file-name "$out\labdns.etl"
    if ($LASTEXITCODE -ne 0) { throw 'Capture failed' }
    try { Resolve-DnsName -Server 10.10.10.10 -Name FS01.lab.example -Type A -DnsOnly }
    finally { pktmon.exe stop }
    pktmon.exe etl2pcap "$out\labdns.etl" --out "$out\labdns.pcapng"
} finally { pktmon.exe filter list }
```

On the isolated lab VM only, after verifying LabDNS is the sole filter and no other owner has started a capture, use `pktmon.exe filter remove` to remove all filters. Check the empty list. Otherwise coordinate cleanup with the owner. In Wireshark use `dns && ip.addr == 10.10.10.10`. Compare direction, transaction ID, name, response code and time. A short capture can truncate a reply. A cache hit or encrypted resolver can bypass port 53. Confirm the capture stopped, restrict the files and remove them according to the lab retention plan.

## Sources and next steps

- [Pktmon filters](https://learn.microsoft.com/en-in/windows-server/administration/windows-commands/pktmon-filter)
- [Pktmon capture settings](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/pktmon-start)
- [SMB over QUIC](https://learn.microsoft.com/en-ca/windows-server/storage/file-server/smb-over-quic)
- [Microsoft service port reference](https://learn.microsoft.com/en-us/support/windows-server/networking/service-overview-and-network-port-requirements)
- [Remote Desktop Services ports](https://learn.microsoft.com/en-us/troubleshoot/windows-server/remote/ports-used-by-rds)
- [WinRM listener configuration](https://learn.microsoft.com/en-us/windows/win32/winrm/installation-and-configuration-for-windows-remote-management)
- [DNS client encryption](https://learn.microsoft.com/en-us/windows-server/networking/dns/dns-encryption-dns-over-https)
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging book](../../logging/docs/README.md)

