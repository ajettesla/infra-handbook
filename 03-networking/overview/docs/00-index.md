# Networking from the first cable to a working service

You enter `http://book.lab.test:8080/` on a laptop. The browser waits. A colleague says the network is up. What did they actually test?

A **network** is a group of devices that can exchange information. **Networking** is the work of connecting them, choosing paths and keeping those exchanges working. This book follows one request and its reply. By the end you can point to the first missing piece of evidence.

[One Markdown file on GitHub](https://github.com/ajettesla/infra-handbook/blob/main/03-networking/overview/docs/00-index.md) · [Raw text for offline reading](https://raw.githubusercontent.com/ajettesla/infra-handbook/main/03-networking/overview/docs/00-index.md)

## Contents

| Part | Question | What you will be able to do |
|---|---|---|
| [1 · Connect](#part-1-connect) | Who talks to whom? | Draw the local and remote path |
| [2 · Address](#part-2-address) | Which devices are neighbours? | Calculate an address range and choose the next stop |
| [3 · Communicate](#part-3-communicate) | How does a name become a page? | Follow the address lease, lookup, connection and response |
| [4 · Build](#part-4-build) | Can I prove this on one computer? | Run a private lab, break its return route and repair it |
| [5 · Switch](#part-5-switch) | Which devices share a local network? | Configure separate networks on a switch and connect them |
| [6 · Route](#part-6-route) | How does a router choose and replace a path? | Compare static routes, routing protocols and gateway failover |
| [7 · Control](#part-7-control) | Why can one connection pass while another fails? | Check filtering, address changes and firewall decisions |
| [8 · Tunnel](#part-8-tunnel) | How do two sites communicate over another network? | Separate reachability, tunnelling and protection |
| [9 · Operate](#part-9-operate) | How do I know what happened? | Collect time, access, traffic and device evidence |
| [10 · Investigate](#part-10-investigate) | Where did the request stop? | Diagnose a broken service from both ends |

[Quick glossary](#quick-glossary) · [Choose a path through the book](#106-use-the-book-again)

**First reading.** Start with Parts 1–3. Only the exercises require a lab. The names and addresses here are examples. Nothing on the public internet should answer for `book.lab.test`.

**Practice.** Use your own disconnected lab. Never paste the whole book into a device. Each experiment names the place to run commands. Save the original settings and keep a way back through the local console [direct device controls].

## Part 1 Connect

### 1.1 One request and two jobs

A **client** [program asking for something] sends a **request** [message asking for work]. A **server** [program answering requests] returns a **response** [its answer]. The work it provides is a **service**. People also call the computer running that program a server.

A laptop can be a client when browsing a site and a server when sharing a file. These words describe roles.

| Part of the address | Meaning in this example |
|---|---|
| `http` | The rules the browser and web service use to exchange messages |
| `book.lab.test` | A name the laptop must turn into a network address |
| `8080` | A port number [number selecting a receiving service for the chosen transport] |
| `/` | The resource requested from the web service |

The server can be powered on while the web service is stopped. A connection can open while the requested resource is missing. Each observation answers a narrower question than “is the network up?”

### 1.2 The pieces on the desk

A **host** is a device that sends or receives data. An **interface** is its connection point. The cable or radio path between devices is a **link**. A device can have many interfaces.

| Device | What it does | What you can observe |
|---|---|---|
| Network interface card, NIC | Converts between host data and signals on the link | Link state, speed, bytes and errors |
| Switch | Connects devices on a local network and selects an outgoing port | Which device address it learned on each port |
| Wireless access point, AP | Lets wireless stations join a network and usually bridges traffic into a wired network | Joined stations, signal and retries |
| Router | Moves data between different networks | Routes [instructions for reaching destinations] and interface counters |
| Firewall | Applies rules deciding which traffic may pass | Matching rule, decision and sometimes a connection record |

A physical switch port is where a cable connects. A service port such as 8080 is a number in a message. Changing the cable does not change that number.

A **LAN** [local area network] connects nearby devices under common administration. A **WAN** [wide area network] connects sites across a provider or private links. One home appliance can contain a switch, router, firewall and wireless access point.

#### The running example

A **gateway** is the router a host uses to reach another network. A **network address** identifies where to send data. We will calculate these addresses in Part 2.

```mermaid
flowchart TD
    A["Laptop A · users"] --- S["Switch"]
    B["Laptop B · users"] --- S
    S --- R["Router R · users side"]
    R --- T["Router R · servers side"]
    T --- W["Web server W"]
```

The two router labels describe two sides of **one router**. A can talk to B through the switch. A must use R to reach W. The reply also needs a working path. Later we will carry both networks over a single cable.

### 1.3 Bits, frames and packets

A **bit** is a zero or one. Eight bits make a **byte**. A **protocol** is an agreement about message format and behaviour. Each protocol can add a **header** [control information before the data]. The data it carries is its **payload**.

Imagine sending a letter across several delivery depots. The letter has a final address. Each depot also needs instructions for the next leg.

**TCP** [Transmission Control Protocol] provides an ordered stream of bytes. **UDP** [User Datagram Protocol] carries individual messages. Section 3.3 compares their behaviour.

A **segment** carries part of a TCP stream. A UDP **datagram** carries one message. A **packet** wraps transport data for travel between networks. A **frame** carries that packet over one local link.

| As the request leaves A | Unit | Information added |
|---|---|---|
| Application [program doing the work] | Message | Which page to request |
| Transport [communication between programs] | TCP segment or UDP datagram | Source and destination service ports |
| Internet Protocol, IP [addressing across networks] | Packet | Source and destination IP addresses |
| Ethernet [common wired link protocol] | Frame | Local sender and next receiver addresses, plus an error check at the end |
| Physical link | Bits carried by signals | Electrical, optical or radio signals |

Wrapping data inside successive units is **encapsulation**. At W the receiver removes the layers and hands the request to the right program. Wi-Fi uses its own frame format. The IP packet can cross both wired and wireless links.

#### Two models of the same work

The **OSI model** [seven ways of describing communication tasks] is a vocabulary for discussing problems. The **TCP/IP model** groups the work around the protocols commonly used by hosts.

| OSI layer | Question | TCP/IP grouping |
|---|---|---|
| 7 Application | Did the web service understand the request? | Application |
| 6 Presentation | Did both sides understand the data format? | Application |
| 5 Session | Can they keep track of a conversation? | Application |
| 4 Transport | Did the right programs exchange data? | Transport |
| 3 Network | Is there a path to the destination network? | Internet |
| 2 Data link | Can the next device receive a frame? | Link |
| 1 Physical | Is there a usable signal? | Link |

Real software can combine several tasks. A “Layer 3 switch” can both switch frames and route IP packets. A web error from a proxy [intermediate program answering on behalf of another] proves a reply from that proxy. The origin server may still be unreachable.

### 1.4 Speed, delay and loss

**Bandwidth** is a link's capacity. **Throughput** is the rate actually delivered. **Goodput** counts useful application data. **Latency** is delay. **Round-trip time (RTT)** measures a request and its return. **Jitter** describes how delay varies. **Loss** counts data units that fail to arrive.

Suppose a file contains 100 million bytes. A 100 megabit per second link can carry 100 million bits each second. Multiplying the file size by eight gives 800 million bits. The theoretical minimum is eight seconds. Headers, other users and retries add time.

A fast link can still feel slow. Ten dependent requests at 80 milliseconds per round trip spend 800 milliseconds waiting before counting processing or transfer time.

| Observation | Explanation worth testing | Evidence |
|---|---|---|
| Link repeatedly drops | Cable, optic or radio fault | Link transition times on both ends |
| Link stays up with increasing damaged frames | Signal quality or hardware issue | Error counters before and after the test |
| Large transfers coincide with slow calls | Waiting in queues [places packets wait to be sent] | Delay, traffic rate and drops measured together |
| Good file speed but choppy voice | Uneven delivery or loss | Delay variation and missing packets over time |

**Check yourself.** The switch reports an active port. Has the web page loaded? You know a link is present. You still need the address, route, connection and response.

**Read further** · [Internet host communication layers](https://www.rfc-editor.org/rfc/rfc1122.html) · [HTTP message meaning](https://www.rfc-editor.org/rfc/rfc9110.html)

[Contents](#contents)

## Part 2 Address

### 2.1 Two kinds of address

A **MAC address** [link-layer address used for local delivery] often looks like `02:00:00:00:10:0a`. An **IPv4 address** [32-bit Internet Protocol address] looks like `10.77.10.10`. A router uses the destination IP address to select a path. A switch uses the destination MAC address to forward the local frame.

| Name | Interface | IPv4 address | Purpose |
|---|---|---|---|
| A | eth0 | `10.77.10.10/24` | Browser |
| B | eth0 | `10.77.10.20/24` | Local neighbour in the diagram |
| R | Users side | `10.77.10.1/24` | Gateway for A and B |
| R | Servers side | `10.77.20.1/24` | Gateway for W |
| W | eth0 | `10.77.20.10/24` | Web service on port 8080 |

The slash tells you how many address bits describe the network. The next section explains exactly how to read it.

### 2.2 Calculate a subnet by hand

A **subnet** is a range of addresses sharing the same starting bits. Those bits are the **prefix**. **CIDR** [Classless Inter-Domain Routing] writes the prefix length after a slash. A **mask** expresses the same boundary in bits.

IPv4 uses four groups of eight bits. Each group is an **octet**. The eight positions have values 128, 64, 32, 16, 8, 4, 2 and 1. Add the positions containing a one.

| Mask in the last octet | Decimal | Prefix when the first three octets are all ones | Block size |
|---|---|---|---|
| `00000000` | 0 | /24 | 256 |
| `10000000` | 128 | /25 | 128 |
| `11000000` | 192 | /26 | 64 |
| `11100000` | 224 | /27 | 32 |
| `11110000` | 240 | /28 | 16 |
| `11111100` | 252 | /30 | 4 |

**Worked example.** Is `10.77.10.94/26` a neighbour of `10.77.10.130/26`?

1. The mask is `255.255.255.192`. The first 26 bits are fixed.
2. Six bits remain. Two to the power of six gives 64 addresses per block.
3. The final octet boundaries are 0, 64, 128 and 192. The value 94 belongs to the block starting at 64.
4. The **network address** is `10.77.10.64`. The **broadcast** [address for all hosts in this IPv4 subnet] is `10.77.10.127`.
5. Ordinary host addresses run from 65 to 126. The value 130 falls in the next subnet. A router is needed.

The same answer follows from a **bitwise AND** [keep a one only where both bits are one]. The last octet of 94 is `01011110`. The mask is `11000000`. Keeping the shared ones gives `01000000`, which is 64.

A /31 on a supported two-endpoint link uses both addresses. A /32 describes a single address. The familiar “subtract two” rule has exceptions.

#### Plan different sizes without overlap

**VLSM** [variable-length subnet masks] lets different groups take different amounts of space. Allocate the largest requirement first. This example uses a separate network from the main lab.

| Need including gateway | Allocation | Usable range | Last address |
|---|---|---|---|
| 100 hosts | `10.77.30.0/25` | .1–.126 | .127 |
| 50 hosts | `10.77.30.128/26` | .129–.190 | .191 |
| 20 hosts | `10.77.30.192/27` | .193–.222 | .223 |
| Reserve | `10.77.30.224/27` | .225–.254 | .255 |

**Check the boundary.** A /23 uses `255.255.254.0`. The third octet advances by two. `10.77.11.200/23` belongs to `10.77.10.0/23` and its broadcast is `10.77.11.255`.

### 2.3 Local delivery and ARP

A host keeps a **routing table** [list of destinations and how to reach them]. A **connected route** describes a network on a local interface. A **default route** is the least specific match, used when no more specific route wins. A **next hop** is the next device receiving the packet.

On a simple host A, the table looks like this.

```text
10.77.10.0/24 dev eth0
default via 10.77.10.1 dev eth0
```

**ARP** [Address Resolution Protocol] finds the MAC address of an IPv4 neighbour. A **cache** is a saved answer used again until it becomes stale.

```mermaid
flowchart TD
    A["A looks up the destination IP"] --> B{"Which route wins?"}
    B -->|"Local network"| C["Next hop is the destination"]
    B -->|"Via router"| D["Next hop is the gateway"]
    B -->|"No route"| X["Stop and report the missing path"]
    C --> E{"Neighbour entry usable?"}
    D --> E
    E -->|"Yes"| F["Send a frame to that MAC"]
    E -->|"No"| G["Ask for the next hop with ARP"]
    G -->|"Reply"| F
    G -->|"No reply"| H["Local delivery fails"]
```

1. A wants B. The connected route wins. A asks “Who has 10.77.10.20?” on the local network.
2. The switch learns A's MAC from the **source** field and sends the broadcast to the other eligible ports.
3. B normally replies directly. The switch learns B's MAC. A saves the answer.
4. For W, A selects its gateway. A asks about `10.77.10.1`, even though the IP destination is `10.77.20.10`.

A switch keeps a **MAC table** linking addresses to ports. A host keeps a **neighbour table** linking nearby IP addresses to link addresses. A router keeps **routes** linking prefixes to paths. Looking in the wrong table is a common reason a healthy network appears broken.

#### What changes at the router?

Assume ordinary Ethernet and routing with no address translation. **TTL** [time to live] limits how many router hops a packet can survive.

| Observation | A sends to R | R sends to W |
|---|---|---|
| Source MAC | A | R's servers interface |
| Destination MAC | R's users interface | W |
| Source IP | 10.77.10.10 | 10.77.10.10 |
| Destination IP | 10.77.20.10 | 10.77.20.10 |
| Example TTL | 64 | 63 |

R removes the incoming frame, checks the route, decreases TTL and updates the IPv4 header check. It builds a new frame for W. W performs a fresh route lookup for its reply.

**A useful failure.** Give A a /16 by mistake. It now sees W as local and asks for W directly. The normal router does not forward that broadcast. Look for unanswered ARP on A before changing the firewall. A router answering on behalf of W can hide this mistake.

### 2.4 IPv4 address families and longest match

| Range or address | Meaning |
|---|---|
| `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16` | Private ranges that separate organisations can reuse |
| `127.0.0.0/8` | Loopback [traffic to this host], commonly `127.0.0.1` |
| `169.254.0.0/16` | Link-local [usable on this link], sometimes chosen when automatic assignment fails |
| `100.64.0.0/10` | Shared space often used by service providers |
| `192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24` | Documentation examples used in this book |
| `0.0.0.0/0` | Route covering every IPv4 destination |

Suppose a router has a default through R9, `10.77.0.0/16` through R2 and `10.77.20.0/24` through R3. A packet for W matches all three. The **longest matching prefix** wins, so R3 receives it. For `10.77.30.10` R2 wins. Route cost matters when selecting among candidate paths for the same prefix.

### 2.5 IPv6 and neighbour discovery

**IPv6** uses 128-bit addresses. Eight groups contain up to four hexadecimal digits [digits 0–9 and letters a–f]. Leading zeros can be omitted. A single `::` replaces a run of all-zero groups.

`2001:0db8:0077:0010:0000:0000:0000:0010` becomes `2001:db8:77:10::10`. The example belongs to the documentation range. On a typical LAN, /64 leaves 64 bits for the interface portion.

| Purpose | IPv4 example | IPv6 example |
|---|---|---|
| Local host | `127.0.0.1` | `::1` |
| Local link | `169.254.0.0/16` | `fe80::/10` |
| Default route | `0.0.0.0/0` | `::/0` |
| Neighbour address lookup | ARP | Neighbour Solicitation and Advertisement |
| Limit forwarding | TTL | Hop Limit |

IPv6 uses **ICMPv6** [control messages for IPv6] for **Neighbour Discovery**. It uses multicast [delivery to a selected group] instead of an IPv4-style broadcast.

1. A new interface prepares a link-local address and checks whether another host already uses it.
2. A **Router Advertisement** can announce a default router, a prefix, lifetimes and configuration options.
3. **SLAAC** [stateless address autoconfiguration] can let the host form an address from an advertised prefix. DHCPv6 [a service providing IPv6 settings] can provide addresses or other settings.
4. The host learns the normal default router from advertisements. An address alone cannot establish a usable route.
5. A link-local next hop needs an interface because the same address can appear on multiple links.

**Check yourself.** A can reach W using IPv4. Does that prove IPv6 works? Each family needs its own usable addresses, routes and policy. Test them separately. Blocking all ICMPv6 can break neighbour discovery and packet sizing.

**Read further** · [ARP](https://www.rfc-editor.org/rfc/rfc826.html) · [Private IPv4](https://www.rfc-editor.org/rfc/rfc1918.html) · [CIDR](https://www.rfc-editor.org/rfc/rfc4632.html) · [Point-to-point /31](https://www.rfc-editor.org/rfc/rfc3021.html) · [IPv6 addressing](https://www.rfc-editor.org/rfc/rfc4291.html) · [Neighbour Discovery](https://www.rfc-editor.org/rfc/rfc4861.html) · [SLAAC](https://www.rfc-editor.org/rfc/rfc4862.html)

[Contents](#contents)

## Part 3 Communicate

### 3.1 How a new device gets its settings

A **static address** is one you configure yourself. **DHCP** [Dynamic Host Configuration Protocol] lets a server lend settings to a client. That agreement is a **lease**. Its **scope** is the pool of addresses and settings for a network.

A already has a static address. Imagine another laptop D joining the users network. For an initial IPv4 lease, four messages are common.

| Step | Sender | What happens |
|---|---|---|
| Discover | D | Asks for servers, normally broadcasting from `0.0.0.0` to `255.255.255.255` |
| Offer | Server | Proposes an address such as `10.77.10.100` with a lifetime and settings |
| Request | D | Identifies the selected server and requested address |
| Acknowledgement, ACK | Selected server | Confirms the lease and options [additional settings] |

The four initial messages are often called **DORA** [Discover, Offer, Request, Acknowledgement].

Look for option 1 [mask], 3 [router], 6 [name servers], 51 [lease time] and 54 [server identity]. DHCP uses UDP port 67 at the server and 68 at the client. Renewals may need only a request and acknowledgement.

A **relay** [router service forwarding selected messages] can pass a local DHCP request to a distant server. The server uses information about the incoming network to select the pool. An incorrect relay address can produce a valid lease for the wrong network.

**Test it.** On Windows use `ipconfig /all`. On Linux with NetworkManager use `nmcli device show`. Compare the assigned address, mask, route and name server. Do not release your current management connection. A static host may show no lease at all.

### 3.2 How a name becomes an address

**DNS** [Domain Name System] stores typed records for names. A **resolver** asks DNS questions. A **recursive resolver** can follow referrals [directions to other servers] and cache answers. An **authoritative server** publishes answers for a zone [part of the name tree].

A normally asks its configured resolver instead of contacting each level itself. For a public name, a cold resolver may ask a root server, a top-level domain server and the server responsible for the domain. In the lab our local DNS service already knows `book.lab.test`.

| Record | Job | Example |
|---|---|---|
| A | IPv4 address | `book.lab.test. → 10.77.20.10` |
| AAAA | IPv6 address | `book.lab.test. → 2001:db8:77:20::10` |
| CNAME | Alias pointing at another name | `manual.lab.test. → book.lab.test.` |
| PTR | Reverse lookup, usually address to name | `10.20.77.10.in-addr.arpa.` |
| MX | Server receiving mail for a domain | Preference and mail server name |
| NS and SOA | Zone servers and management information | Check delegation and zone serial [revision number] |
| TXT | Text used by particular services | Ownership or mail policy information |
| SRV | Location of a named service | Priority, weight, port and host |

DNS **TTL** describes how long an answer may be cached in seconds. Packet TTL limits router hops. Same letters, different measurements. Negative answers may also be cached.

Run the Linux lookups from client A, using the commands in 4.2 to enter its private network. The Windows examples require a Windows client attached to a matching lab. A normal lookup also needs that client to use the lab resolver.

```bash
dig @10.77.10.1 book.lab.test. A +noall +answer +comments
dig @10.77.10.1 book.lab.test. A +tcp
getent ahostsv4 book.lab.test
```

```powershell
Resolve-DnsName book.lab.test -Type A -Server 10.77.10.1
Resolve-DnsName book.lab.test -Type A
```

**Read the outcome.** A direct result of `10.77.20.10` proves this server returned an address. The operating system can use a different resolver, a hosts file or a cached answer. Some browsers choose their own encrypted DNS service.

| Observation | First question |
|---|---|
| NXDOMAIN | Was the name spelled correctly in the correct zone? |
| NOERROR without the requested data | Does the name have this record type? |
| SERVFAIL | Did a dependency or validation step fail? |
| Timeout | Was the query sent, and did either transport receive a reply? |
| Small replies work, large lookups fail | Can the resolver use TCP as well as UDP on port 53? |

### 3.3 How two programs communicate

A **socket** is the operating system's endpoint for a program's network communication. A server **listens** on an address and port. A client normally chooses a temporary source port. Five values identify a flow [related traffic in one direction].

| Protocol | Source IP | Source port | Destination IP | Destination port |
|---|---|---|---|---|
| TCP | 10.77.10.10 | 51514 | 10.77.20.10 | 8080 |

The reply reverses both addresses and ports before any translation. The actual temporary port changes between connections.

#### Build a TCP connection

1. A sends **SYN** [request to start] with an initial sequence number, say 100.
2. W returns **SYN, ACK** with its own number 500 and acknowledgement 101.
3. A sends **ACK** with acknowledgement 501. The connection can carry data.
4. Suppose A sends 120 bytes starting at 101. A receiver with all those bytes can acknowledge 221, the next byte expected.
5. A normal close uses **FIN** [finished sending] and acknowledgements. **RST** [reset] ends a connection abruptly.

TCP can resend missing bytes. A receiver advertises available space with a **receive window**. The sender also limits traffic when it detects congestion [more traffic than a path can carry]. A successful connection alone cannot establish that the application handled a request.

UDP sends separate messages with no built-in connection setup, acknowledgement or resend. A program can implement these features itself. **QUIC** [a secure transport built over UDP] provides reliable streams for HTTP/3. A UDP application can work while a TCP-only check fails.

### 3.4 Follow a complete web request

**HTTP** [Hypertext Transfer Protocol] specifies requests and replies. **HTTPS** protects HTTP using **TLS** [Transport Layer Security]. A **certificate** is a signed statement connecting an identity with a public key. Clients check the requested name, valid dates and trust chain [the issuers leading to a trusted authority].

The private lab uses plain HTTP so the example is readable. Never enter a real password into it. A new HTTPS connection over TCP would negotiate TLS before exchanging protected HTTP data.

```mermaid
sequenceDiagram
    participant A as Laptop A
    participant D as Resolver on R
    participant G as Gateway R
    participant W as Server W
    A->>D: Address for book.lab.test
    D-->>A: 10.77.20.10
    A->>G: Frame carrying TCP SYN for W
    G->>W: Forward SYN
    W-->>G: SYN and ACK
    G-->>A: Forward reply
    A->>W: ACK through R
    A->>W: GET / through R
    W-->>A: HTTP 200 and page through R
```

The resolver and gateway are two jobs on the same lab router. The diagram omits local neighbour lookups and some acknowledgements. A cached answer or a reused connection can remove steps.

| Result | Evidence you have | Next check |
|---|---|---|
| Name cannot be resolved | The application lacks an address | Resolver, record type and cache |
| Repeated SYN without reply | A tried to connect | Observe W, firewall and return path |
| Immediate reset | A device rejected or ended the connection | Listening process and rejecting device |
| Certificate warning | A TLS peer answered | Clock, requested name, issuer and trust |
| HTTP 403 | A web component refused access | Application identity and policy |
| HTTP 404 | A component reports the resource missing | Requested host and path |
| HTTP 502 or 504 | A gateway reports trouble with an upstream server | Backend reachability, response and timing |

### 3.5 Test in order from a real host

**ICMP** [Internet Control Message Protocol] carries network feedback. `ping` tests an echo request and reply. `traceroute` varies hop limits to elicit replies along a path. A missing hop can reflect a router declining to answer while still forwarding data.

These examples assume a client attached to the lab and configured to use its resolver. Part 4 isolates the lab from your main system. Use 4.2 there. The first three commands on each platform are local inspection.

```bash
ip -br address
ip route get 10.77.20.10
ip neigh show
ping -c 2 10.77.10.1
ping -c 2 10.77.20.10
traceroute -n 10.77.20.10
curl --noproxy '*' --max-time 5 -v http://book.lab.test:8080/
```

```powershell
Get-NetIPConfiguration
Find-NetRoute -RemoteIPAddress 10.77.20.10
Get-NetNeighbor -AddressFamily IPv4
Test-Connection 10.77.10.1 -Count 2
tracert.exe -d 10.77.20.10
Test-NetConnection 10.77.20.10 -Port 8080
curl.exe --noproxy "*" --max-time 5 -v http://book.lab.test:8080/
```

A typical Linux route result contains `via 10.77.10.1 dev eth0 src 10.77.10.10`. That predicts the outgoing interface, gateway and source address. It cannot prove the packet arrived. `TcpTestSucceeded : True` on Windows proves a TCP connection opened to that port at that time.

**Check yourself.** Your browser receives 404 while ping times out. The HTTP service or an intermediary replied. Investigate the requested path and which server answered. ICMP may be filtered separately.

**Read further** · [DHCP](https://www.rfc-editor.org/rfc/rfc2131.html) · [DHCP options](https://www.rfc-editor.org/rfc/rfc2132.html) · [DNS concepts](https://www.rfc-editor.org/rfc/rfc1034.html) · [DNS over TCP](https://www.rfc-editor.org/rfc/rfc7766.html) · [TCP](https://www.rfc-editor.org/rfc/rfc9293.html) · [UDP](https://www.rfc-editor.org/rfc/rfc768.html) · [QUIC](https://www.rfc-editor.org/rfc/rfc9000.html) · [HTTP](https://www.rfc-editor.org/rfc/rfc9110.html)

[Contents](#contents)

## Part 4 Build

### 4.1 Make a private network on one Linux machine

**Goal.** Get `network-book-ok` from W. Remove W's path back to A. Prove DNS still answers and the page fails. Repair that one route.

A **network namespace** is a separate set of interfaces, addresses, routes and sockets inside Linux. A **veth pair** is a virtual cable with two ends. A **bridge** is a software switch. A **VLAN** [virtual LAN] separates a switch into distinct local networks.

An **access port** connects one ordinary device to one VLAN in our lab. A **trunk** carries several VLANs. A **tag** is a number added to the frame to identify its VLAN on the trunk. A router **subinterface** handles one tagged network on a shared interface.

```mermaid
flowchart TD
    A["A · static browser"] -->|"pa · VLAN 10"| S["SW · Linux bridge"]
    D["D · lease test"] -->|"pd · VLAN 10"| S
    W["W · web server"] -->|"pw · VLAN 20"| S
    S <-->|"pr · tagged 10 and 20"| R["R · one router"]
    R --- X["eth0.10 · DNS and DHCP"]
    R --- Y["eth0.20 · server gateway"]
```

A and W share a physical design but belong to different local networks. Frames cross the router link twice, first on VLAN 10 and then on VLAN 20. D replaces the spare local laptop in Part 1 and exercises DHCP separately.

#### Run the exercise

Use a disposable Ubuntu virtual machine with administrator access. Run from the top of a downloaded [infra-handbook](https://github.com/ajettesla/infra-handbook) checkout [local copy]. The package installation changes that VM. The [lab script](https://github.com/ajettesla/infra-handbook/blob/main/03-networking/labs/scripts/path-lab.sh) creates its own virtual links and never connects them to a physical port.

```bash
sudo apt-get update
sudo apt-get install iproute2 iputils-ping dnsmasq-base dnsutils busybox curl python3 procps
sudo bash 03-networking/labs/scripts/path-lab.sh --inspect
```

Read the file before running it. Without `--inspect` the script checks the results and cleans up immediately. With it, the script pauses **after recovery**. A separate terminal lets you inspect the running network.

| Stage | Action and expected evidence |
|---|---|
| Connect | Access ports belong to 10 or 20. Port pr lists both tagged networks |
| Route | A selects `10.77.10.1` and receives a ping reply from W |
| Look up | DNS returns `10.77.20.10` over UDP and TCP |
| Transfer | The web body equals `network-book-ok` |
| Lease | D obtains an address in .100–.150 with router and resolver `10.77.10.1` |
| Fault | W loses its default route. A can still resolve the name, but a new web request fails |
| Recovery | W's route returns. A new web request succeeds |

The script captures the offered settings on D after the acknowledgement. Its test hook [program called when the lease arrives] leaves the host resolver untouched. It checks the answer with `dig` and supplies that address directly to `curl --resolve`. This tests DNS and HTTP separately. It does not test the host's automatic DNS configuration.

### 4.2 Inspect the working path

Copy the printed assignment line beginning `A=hbnet-...` into the second terminal. Use your actual line. The following commands need its variables.

```bash
sudo ip netns exec "$SW" bridge vlan show
sudo ip netns exec "$SW" bridge fdb show br br0
sudo ip -n "$A" route get 10.77.20.10
sudo ip -n "$A" neigh show
sudo ip -n "$R" -br address
sudo ip -n "$W" route get 10.77.10.10
sudo ip netns exec "$W" ss -lnt
sudo ip netns exec "$A" dig @10.77.10.1 book.lab.test. A +short
sudo ip netns exec "$A" curl --noproxy '*' --max-time 4 --resolve book.lab.test:8080:10.77.20.10 http://book.lab.test:8080/
```

`ip -n` chooses a namespace for an IP command. `ip netns exec` runs another program there. `fdb` is the forwarding database [MAC-to-port table]. `ss -lnt` shows listening TCP sockets using numbers.

A shortened example follows. Use the field values to check your result.

```text
A   10.77.20.10 via 10.77.10.1 dev eth0 src 10.77.10.10
W   10.77.10.10 via 10.77.20.1 dev eth0 src 10.77.20.10
DNS 10.77.20.10
HTTP network-book-ok
```

A should learn the router's MAC. If you expect W's MAC in A's neighbour table, revisit the route decision. On the switch, A's address belongs to VLAN 10 on pa. W's belongs to VLAN 20 on pw.

### 4.3 Repeat one failure by hand

Only use the labels printed by this running exercise. These route commands target W's private namespace. Keep the first terminal open.

**Step 1.** Confirm the page loads. Record the two route lookups above.

**Step 2.** Remove W's default. Repeat the lookup from W. The second command should report no path.

```bash
sudo ip -n "$W" route del default via 10.77.20.1
sudo ip -n "$W" route get 10.77.10.10
```

**Step 3.** Repeat A's DNS and web tests. The name still resolves. The server lacks a route to the client. Changing the DNS record would leave this fault in place.

**Step 4.** Restore the saved route and repeat the page request.

```bash
sudo ip -n "$W" route add default via 10.77.20.1
sudo ip -n "$W" route get 10.77.10.10
sudo ip netns exec "$A" curl --noproxy '*' --max-time 4 --resolve book.lab.test:8080:10.77.20.10 http://book.lab.test:8080/
```

**Step 5.** Close any extra commands running inside the lab. Press Enter in the original terminal. Check `ip netns list`. Only the five names printed by this run should disappear. Package removal is outside the script.

| Problem | First check |
|---|---|
| Permission denied creating namespaces | Use a full Linux VM that permits network administration |
| DHCP test fails | Check VLAN 10 on pd and pr, the running DNS/DHCP process and the installed BusyBox client |
| No DNS answer | Query `10.77.10.1` explicitly from A. The host resolver sits outside the lab |
| No local listener | On W check `ss -lnt` and the server process before investigating routing |

### 4.4 Rebuild the diagram in GNS3

**GNS3** lets you connect virtual devices on a canvas. Start with an isolated project and no external cloud link. Use images you are licensed to run. Built-in switches and vendor images support different features.

1. Add a switch with VLAN support, one router and two Linux hosts. Add a DHCP client when ready.
2. Connect A and D to user ports, W to the server port, and R to the trunk. Label each cable with both interface names.
3. Set A and W to the static values in Part 2. Use the matching router side for each default gateway.
4. Apply Part 5's switch and router settings. Check both local gateways before attempting cross-network traffic.
5. On W create an empty private test folder containing only `index.html` with the text `network-book-ok`. In that folder run `python3 -m http.server 8080 --bind 10.77.20.10`. Test by IP first.
6. Use a lab DNS service with the A record above or the explicit `curl --resolve` test. The Cisco router example supplies DHCP. Configure DNS separately before expecting name resolution.
7. Capture the same request on A's cable, the trunk and W's cable. Predict the MAC addresses and tags before opening each capture.
8. Stop the server with Ctrl+C. Return the project to its saved state. Keep the diagram and sanitised results [private details removed].

**Check yourself.** If A can ping R and R can ping W from its server-side address, is A guaranteed access to W? No. Neither test needs W's return route to the users network.

**Read further** · [Linux bridges](https://man7.org/linux/man-pages/man8/bridge.8.html) · [IP links](https://man7.org/linux/man-pages/man8/ip-link.8.html) · [Routing](https://man7.org/linux/man-pages/man8/ip-route.8.html) · [dnsmasq](https://thekelleys.org.uk/dnsmasq/docs/dnsmasq-man.html) · [curl options](https://curl.se/docs/manpage.html) · [GNS3 gateway lab](../../../01-linux/networking/docs/17-gns3.md)

[Contents](#contents)

## Part 5 Switch

### 5.1 Read a Cisco device before changing it

**IOS and IOS XE** are Cisco network operating systems. A switch image may lack router features. Port labels such as `Gi1/0/10` abbreviate `GigabitEthernet1/0/10`. Confirm the real names. The configuration files in this book are reviewable lab templates. They need a compatible image, matching interfaces and any indicated private values.

| Prompt | Meaning | How you arrive |
|---|---|---|
| `SW1>` | Basic inspection | Start a console session |
| `SW1#` | Privileged commands [administrative control] | `enable` with authorised access |
| `SW1(config)#` | Device-wide changes | `configure terminal` |
| `SW1(config-if)#` | One interface | `interface GigabitEthernet1/0/10` |
| `SW1#` | Back to inspection | `end` from configuration mode |

Most IOS changes affect the **running configuration** immediately. The **startup configuration** is used at boot. `exit` backs out one level. It does not undo a change.

On a spare switch, record the following before making changes. Preserve any full configuration backup privately. It can contain sensitive data.

```ios
show version
show interfaces status
show ip interface brief
show vlan brief
show interfaces trunk
show running-config interface GigabitEthernet1/0/10
```

A router may lack the switch commands. `administratively down` means the interface has been disabled in configuration. `down/down` suggests checking the physical or virtual link. `up/up` means the interface and line protocol are active. It cannot guarantee end-to-end connectivity.

**Recovery.** Take a lab snapshot [saved state] before each independent exercise. Check the difference against the original configuration and test the change before saving. `copy running-config startup-config` saves the **entire** running state. Do not issue it automatically. To undo the exercise restore the original interface values or return the isolated project to its snapshot.

### 5.2 Learn, flood and forward

A switch learns the source MAC, incoming port and VLAN. A known local destination usually leaves on one port. An unknown unicast [frame addressed to one device] normally floods the remaining eligible ports in that VLAN. Broadcasts also reach the other eligible ports. Entries expire if the source stays quiet.

| Frame entering SW1 | Learned entry | Forwarding decision |
|---|---|---|
| A broadcasts an ARP request on port 10 | A → port 10, VLAN 10 | Other forwarding ports in VLAN 10 including the trunk |
| R replies on the trunk tagged 10 | R → trunk, VLAN 10 | Port 10 only, assuming A is known |
| W broadcasts on port 20 | W → port 20, VLAN 20 | VLAN 20 only, excluding A |

**802.1Q** is the common Ethernet tagging standard. An access port assigns untagged traffic to its VLAN. A trunk can carry several tagged VLANs. The **native VLAN** is normally the VLAN for untagged traffic on a Cisco trunk. Both ends must agree. Our users and server traffic always use tags on the trunk.

### 5.3 Build the access switch and trunk

Use the [switch configuration](https://github.com/ajettesla/infra-handbook/blob/main/03-networking/cisco-ios/config/switch-baseline.cfg) on a fresh switch. Its port map matches the running example.

1. Create VLAN 10 for A and D, and 20 for W.
2. Give each endpoint an access port. A uses 10, D uses 11 and W uses 20.
3. Make port 1 a trunk to R. Permit only 10 and 20 in this exercise.
4. Inspect membership, active trunk VLANs and learned MAC addresses after traffic.

```ios
configure terminal
vlan 10
 name USERS
exit
vlan 20
 name SERVERS
exit
interface range GigabitEthernet1/0/10 - 11
 switchport mode access
 switchport access vlan 10
 no shutdown
exit
interface GigabitEthernet1/0/20
 switchport mode access
 switchport access vlan 20
 no shutdown
exit
interface GigabitEthernet1/0/1
 switchport mode trunk
 switchport trunk allowed vlan 10,20
 no shutdown
end
show vlan brief
show interfaces trunk
show interfaces GigabitEthernet1/0/10 switchport
show mac address-table dynamic vlan 10
```

Some older switches require choosing dot1q trunk encapsulation first. A fixed dot1q platform may reject that additional command. The allowed list above replaces the previous list. Use a new lab port and keep management traffic separate.

**Expected.** VLAN 10 lists ports 10 and 11. VLAN 20 lists port 20. Use the trunk command to verify port 1. An access-port listing alone can omit trunks.

### 5.4 Route between VLANs

**Router on a stick** means one physical router interface carries several tagged networks. Use [the paired router template](https://github.com/ajettesla/infra-handbook/blob/main/03-networking/cisco-ios/config/router-on-a-stick.cfg). The parent interface is up and unnumbered. Each subinterface owns a gateway.

```ios
configure terminal
interface GigabitEthernet0/0
 no shutdown
exit
interface GigabitEthernet0/0.10
 encapsulation dot1Q 10
 ip address 10.77.10.1 255.255.255.0
exit
interface GigabitEthernet0/0.20
 encapsulation dot1Q 20
 ip address 10.77.20.1 255.255.255.0
end
show ip interface brief
show ip route connected
show ip arp
```

The number after the dot is a local label. The `encapsulation dot1Q` value selects the actual VLAN. Expect two connected /24 routes when the interfaces are operational.

A **switched virtual interface (SVI)** is a switch's logical interface for a VLAN. A multilayer switch can instead put the two gateway addresses on `interface Vlan10` and `interface Vlan20` with `ip routing` enabled. Use one gateway design at a time. A typical SVI needs an active VLAN and a forwarding member port.

**One controlled fault.** On the isolated trunk remove VLAN 20 with `switchport trunk allowed vlan remove 20`. A may still reach its own gateway. W loses its router. Restore VLAN 20 with `switchport trunk allowed vlan add 20` and check both gateways and HTTP again. The subinterface on R may stay up during this failure.

### 5.5 Prevent loops and combine links

Two independent links between switches can form a **loop** [a path a frame can follow repeatedly]. Ordinary Ethernet frames have no router TTL. Broadcast copies can circulate and a source address can appear to move between ports.

**Spanning Tree Protocol (STP)** elects a root switch, calculates preferred paths and keeps redundant paths from forwarding in a loop. Switches exchange **BPDUs** [control frames describing the tree]. A lower bridge identifier wins the root election. Prefer a deliberate root near the intended centre of the network.

- A root port is a non-root switch's preferred path toward the root.
- A designated port forwards for a segment. An alternate path can remain blocked until needed.
- Rapid STP can transition more quickly when the topology permits.
- **PortFast** speeds initial forwarding on endpoint ports. **BPDU Guard** can disable such a port if it receives a BPDU. The full switch template applies these protections to the three host ports only.

**EtherChannel** combines compatible links into a single logical port. **LACP** [Link Aggregation Control Protocol] negotiates a bundle. Active initiates negotiation. Passive waits. Two passive ends do not initiate. Cisco's **PAgP** uses desirable and auto for similar roles.

On two fresh switches, create VLANs 10 and 20 as in 5.3. Use two matching unused ports on **both** ends. Start with the links disconnected. Set the same speed, trunk settings and VLANs, then connect them after both ends are ready.

```ios
configure terminal
interface range GigabitEthernet1/0/23 - 24
 switchport mode trunk
 switchport trunk allowed vlan 10,20
 channel-group 5 mode active
exit
interface Port-channel5
 switchport mode trunk
 switchport trunk allowed vlan 10,20
end
show etherchannel summary
show lacp neighbor
show spanning-tree vlan 10
show spanning-tree vlan 20
```

Expect the port channel in use with both members bundled. STP should see one logical path. One flow often stays on one member because the switch selects a link from packet fields. A single transfer may see no speed increase.

**Recover.** If members suspend, compare mode, VLANs and channel parameters. Disconnect the spare links before removing a bundle. Do not disable STP to make a blocked cable forward.

### 5.6 Assign addresses and trust DHCP replies

The main router template excludes .1–.99 and .151–.254 so D can receive .100–.150. A static host such as A must stay outside the pool. A DHCP server does not automatically provide DNS.

```ios
configure terminal
ip dhcp excluded-address 10.77.10.1 10.77.10.99
ip dhcp excluded-address 10.77.10.151 10.77.10.254
ip dhcp pool BOOK-USERS
 network 10.77.10.0 255.255.255.0
 default-router 10.77.10.1
end
show ip dhcp pool
show ip dhcp binding
show ip dhcp conflict
```

For a distant server, use a separate design. Configure `ip helper-address` with the actual server IP on the client-facing gateway. Confirm the server has a matching pool and a return route. Avoid two uncoordinated servers answering the same clients. Review which additional UDP services the platform relays.

**DHCP snooping** lets a switch distinguish expected DHCP server links from client links. A **binding** associates a lease with the client, VLAN and port. Trust only the direction from which authorised server replies arrive.

The [separate snooping lab](https://github.com/ajettesla/infra-handbook/tree/main/03-networking/cisco-ios/dhcp-snooping/config) uses VLAN 1 on an isolated switch. The router at `192.168.1.1` supplies the pool. Fa0/2 connects to it. A test client uses Fa0/1. These names and addresses belong only to this exercise.

```ios
configure terminal
ip dhcp snooping
ip dhcp snooping vlan 1
no ip dhcp snooping information option
interface FastEthernet0/2
 ip dhcp snooping trust
end
show ip dhcp snooping
show ip dhcp snooping binding
```

**Option 82** adds relay information such as the client circuit. Some directly attached server designs reject inserted information. The separate direct-server sample suppresses insertion. Check server requirements before making that choice. On a managed switch this can affect other VLANs.

Renew only the test client's lease. Compare its address, the router lease and the switch binding. A static IP normally has no learned DHCP lease. If no binding appears, confirm the acknowledgement crossed the switch in the correct VLAN.

### 5.7 Wireless access and endpoint controls

A Wi-Fi **SSID** is a network name. A **BSSID** identifies one access point radio's network instance. Association joins a station to that wireless network. Authentication checks identity. A successful join still needs a usable address, route and DNS.

| Observation | Check |
|---|---|
| Network name visible but join fails | Security mode, identity method, client certificate and time |
| Joined but no address | Mapping from wireless network to VLAN and the DHCP path |
| Works near one AP only | Signal quality, channel use, retries and the second AP's VLAN |
| Good signal with slow applications | Shared airtime, competing users, upstream congestion and service delay |

**RSSI** is a received signal reading. **SNR** compares signal with noise. A strong signal on a busy channel can perform poorly. Roaming moves a station between access points. Check the BSSID and time before assuming a user changed networks.

On a wired test port, **port security** can limit learned source MAC addresses. A phone plus a computer may legitimately use several addresses. Record normal use before setting a limit. **802.1X** authenticates a user or device through the access device and an identity server. MAC limits alone cannot establish a person's identity.

#### Check one wired access port

Use a fresh switch snapshot with A as the only device on GigabitEthernet1/0/10. Verify the access VLAN and record the current port settings. Use the console.

```ios
configure terminal
interface GigabitEthernet1/0/10
 switchport mode access
 switchport port-security
 switchport port-security maximum 1
 switchport port-security violation restrict
 end
show port-security interface GigabitEthernet1/0/10
show port-security address
```

Send one ping from A to its gateway. Expect a secure MAC entry for A and a maximum of one. In restrict mode the switch discards traffic from new disallowed sources and counts violations. An already permitted source can keep working.

A phone, a virtual switch or a dock can introduce more addresses than expected. Compare the learned entries with the cable diagram. Restore the snapshot and verify normal access. See [Cisco port security commands](https://www.cisco.com/c/en/us/td/docs/switches/lan/catalyst9300/software/release/17-18/command_reference/b_1718_9300_cr.pdf#page=2023).

**Check yourself.** W can contact its gateway. A can contact its gateway. Both fail to reach each other. Next inspect routing and filtering in both directions. Recreating the VLANs would discard useful evidence.

**Read further** · [Switch loop protection](https://www.cisco.com/c/en/us/td/docs/switches/lan/catalyst9600/software/release/26-x/configuration_guide/lyr2/b_26x_lyr2_9600_cg.pdf#page=79) · [EtherChannel](https://www.cisco.com/c/en/us/td/docs/switches/lan/c9000/lyr2-fwd/etherchannel/etherchannel-configuration-guide/etherchannels.html) · [DHCP snooping](https://www.cisco.com/c/en/us/td/docs/routers/asr920/configuration/guide/ipaddr-dhcp/17-1-1/b-dhcp-xe-17-1-asr920.pdf#page=133) · [Wireless roaming](https://www.cisco.com/c/en/us/support/docs/wireless/catalyst-9800-series-wireless-controllers/221671-understand-802-11r-11k-11v-fast-roams-on.html)

[Contents](#contents)

## Part 6 Route

### 6.1 Give a packet a way back

The router in Part 5 knew both networks because both were attached to it. Put another router in the middle. How will each learn about the far side?

Start a **separate** project. Use two routers with two routed Ethernet ports each. Reuse A and W from Part 4. Keep their addresses and gateways. Start W's web service again. Leave D and DNS out of this experiment.

```mermaid
flowchart TD
    A["A · 10.77.10.10/24"] --- R1["R1 · LAN gateway 10.77.10.1"]
    R1 -->|"10.77.12.1 to 10.77.12.2"| R2["R2 · LAN gateway 10.77.20.1"]
    R2 --> W["W · 10.77.20.10/24"]
    W -. "Reply via 10.77.20.1" .-> R2
    R2 -. "Needs a route to 10.77.10.0/24" .-> R1
```

A **transit network** [link used between routers] carries traffic for other networks. Here `10.77.12.0/30` has exactly two ordinary host addresses.

1. From each console, enter configuration mode. Apply the matching column below with `interface`, `ip address` and `no shutdown`.
2. Use `show ip interface brief`. Both interfaces should report `up/up`. From R1 ping `10.77.12.2`.
3. Use `show ip route` on R1. Find both connected networks. Predict whether R1 can forward to W.

| Port | R1 address and mask | R2 address and mask |
|---|---|---|
| GigabitEthernet0/0 | `10.77.10.1 255.255.255.0` | `10.77.20.1 255.255.255.0` |
| GigabitEthernet0/1 | `10.77.12.1 255.255.255.252` | `10.77.12.2 255.255.255.252` |

A **static route** is an instruction you enter yourself. Its three values below are the destination network, mask and next router's address.

Apply on R1 in global configuration mode.

```text
ip route 10.77.20.0 255.255.255.0 10.77.12.2
```

From A request `http://10.77.20.10:8080/`. The request may arrive at W. Its reply stops at R2. Add the following on R2.

```text
ip route 10.77.10.0 255.255.255.0 10.77.12.1
```

Repeat the request. Expect `network-book-ok`. Save this working project as a separate snapshot [restorable copy]. To remove a route, repeat its line with `no ` in front.

A default route uses `0.0.0.0 0.0.0.0`. Use it when one neighbour really can handle otherwise unknown destinations. Two routers pointing their defaults at each other can bounce packets until their TTL expires.

### 6.2 Read the decision in the table

Study this sample from R1.

```text
C    10.77.12.0/30 is directly connected, GigabitEthernet0/1
L    10.77.12.1/32 is directly connected, GigabitEthernet0/1
S    10.77.20.0/24 [1/0] via 10.77.12.2
```

`C` means attached network. `L` means an address owned by this router. `S` marks the static route. The pair `[1/0]` gives distance and metric.

| Decision | Where it happens | Example |
|---|---|---|
| Which paths does a protocol prefer? | Each routing protocol compares its own **metric** [path score] or rules | A lower OSPF cost wins between otherwise equivalent paths |
| Which source supplies the same prefix? | The routing table, also called the RIB [routing information base], compares **administrative distance** [local trust rank] | On ordinary IOS settings a static route at 1 beats an OSPF route at 110 |
| Which installed prefix matches this packet? | The FIB [forwarding information base] provides a quick lookup | A matching `/25` wins over a `/24`, even if its distance is higher |
| Where can the frame go? | Resolve the outgoing interface and neighbour | R1 needs R2's local MAC on Ethernet |

Equal paths can share traffic. Many platforms choose a path per flow [related packets belonging to one conversation]. Two tests using different ports can follow different paths.

Check `show ip route 10.77.20.10` and, where supported, `show ip cef 10.77.20.10 detail`. **CEF** [Cisco Express Forwarding] shows the forwarding view. A selected route can still have an unresolved neighbour.

For each following routing experiment, start with the connected interfaces from 6.1. Remove both static routes. Restore that clean copy between protocols.

### 6.3 Let routers exchange paths with OSPF

**Open Shortest Path First** (OSPF) lets routers describe their links. Each builds a map and computes paths from its own position. An **area** limits which routers share detailed maps. Area 0 is the backbone [central area].

A **hello** is a periodic message that discovers a neighbour. An **adjacency** is a relationship for exchanging routing information. A **passive interface** advertises its network here while keeping neighbour discovery off that port.

On R1 enter the following. The process number `10` is local. The router ID must identify exactly one router.

```text
router ospf 10
 router-id 10.255.0.1
 passive-interface default
 no passive-interface GigabitEthernet0/1
 exit
interface GigabitEthernet0/0
 ip ospf 10 area 0
 exit
interface GigabitEthernet0/1
 ip ospf 10 area 0
 end
```

On R2 use the same block with router ID `10.255.0.2`. Only the transit link should exchange hellos.

1. Run `show ip ospf interface brief` on both routers. Confirm area 0 on both ports.
2. Run `show ip ospf neighbor`. Expect one `FULL` neighbour on each router after they exchange maps.
3. Run `show ip ospf database`. Find both router IDs. Check `show ip route ospf` for the remote LAN marked `O`.
4. Request the page from A. Shut only R2's lab LAN interface. Watch the route disappear on R1 while the neighbour stays up.
5. Run `no shutdown` on that interface. Wait for the route and repeat the page request. Restore the clean copy.

| Symptom | Inspect first |
|---|---|
| No neighbour | Link, subnet, passive setting, area, timers and authentication on the transit ports |
| `2WAY` | On shared Ethernet, two ordinary routers may exchange full maps only with the designated router and its backup. Check the elected roles |
| Stuck at `EXSTART` or `EXCHANGE` | Compare the largest packet sizes each link supports and both router IDs |
| `FULL` but no route in `show ip route ospf` | Check that the far LAN participates. Look for an existing lower-distance route |

### 6.4 Compare EIGRP

**Enhanced Interior Gateway Routing Protocol** (EIGRP) learns distances reported by neighbours. Its DUAL algorithm [rules for selecting loop-free paths] can keep a safe backup. Without one it may ask neighbours for another path.

A **wildcard mask** marks which address bits can vary. A zero requires a match. `0.0.0.3` allows the last two bits to vary. The `network` command here picks local interfaces.

On R1 apply this example. On R2 replace `10.77.10.0` with `10.77.20.0`. Keep the same EIGRP group number `10` on both.

```text
router eigrp 10
 passive-interface default
 no passive-interface GigabitEthernet0/1
 network 10.77.10.0 0.0.0.255
 network 10.77.12.0 0.0.0.3
 end
```

Check `show ip eigrp neighbors`, `show ip eigrp topology` and `show ip route eigrp` in that order. Expect one peer [neighbour speaking the protocol] and a `D` route to the other LAN.

The usual metric uses the lowest configured bandwidth and cumulative delay. A **successor** is a chosen next hop. A **feasible successor** meets the safety test for a backup path. This two-router lab has only one transit path. Removing that link should interrupt the service.

### 6.5 Exchange only agreed routes with BGP

An **autonomous system** (AS) is a network under one routing policy. **Border Gateway Protocol** (BGP) exchanges reachability and path information. Operators set import and export rules at each boundary. Use two private AS numbers inside this disconnected project.

BGP first needs a working TCP connection on port 179. A **prefix list** accepts or rejects advertised networks. Without length modifiers, the entries below match only the stated lengths.

On R1 use these commands.

```text
ip prefix-list FROM-R2 permit 10.77.20.0/24
ip prefix-list TO-R2 permit 10.77.10.0/24
router bgp 65001
 bgp router-id 10.255.0.1
 neighbor 10.77.12.2 remote-as 65002
 address-family ipv4
  neighbor 10.77.12.2 activate
  neighbor 10.77.12.2 prefix-list FROM-R2 in
  neighbor 10.77.12.2 prefix-list TO-R2 out
  network 10.77.10.0 mask 255.255.255.0
 exit-address-family
end
```

On R2 use the reverse policy.

```text
ip prefix-list FROM-R1 permit 10.77.10.0/24
ip prefix-list TO-R1 permit 10.77.20.0/24
router bgp 65002
 bgp router-id 10.255.0.2
 neighbor 10.77.12.1 remote-as 65001
 address-family ipv4
  neighbor 10.77.12.1 activate
  neighbor 10.77.12.1 prefix-list FROM-R1 in
  neighbor 10.77.12.1 prefix-list TO-R1 out
  network 10.77.20.0 mask 255.255.255.0
 exit-address-family
end
```

| Check on R1 | Healthy evidence | If missing |
|---|---|---|
| `show ip bgp summary` | A numeric received count of 1 | `Idle` or `Active` calls for checking the neighbour address, TCP and AS numbers |
| `show ip bgp neighbors 10.77.12.2 advertised-routes` | Only the users network | Check the exact connected prefix required by `network` and the export list |
| `show ip bgp 10.77.20.0` | A usable path through AS 65002 | Compare R2 export and R1 import lists |
| `show ip route 10.77.20.10` | `B` route with reachable next hop | Check competing routes, then test the reply direction |

An established session with zero prefixes is possible. BGP can favour a business policy over a shorter AS path. Do not compare its path length with an OSPF cost. Restore the clean project.

### 6.6 Check which routing table applies

**Virtual routing and forwarding** (VRF) gives one device separate routing tables. Two customers can both use `10.77.10.0/24`. Their incoming interfaces identify the correct table. **Route leaking** means intentionally sharing specific routes between tables.

**Policy-based routing** (PBR) can steer matching incoming packets toward a chosen next hop. A router's own ping may miss that policy entirely.

On a device with these features, read `show vrf`, `show ip route vrf BLUE 10.77.20.10`, `show ip policy` and `show route-map`. Use the actual table name. Compare a real client request with the router test before changing any route.

### 6.7 Keep one gateway address with HSRP

Two routers can know the remote network while a laptop knows only one gateway. **Hot Standby Router Protocol** (HSRP) gives the laptop a shared virtual IP address. The active router forwards. A standby router can take over. **Preemption** [taking the role back when preferred] controls recovery.

Use the separate [four-router HSRP files](https://github.com/ajettesla/infra-handbook/tree/main/03-networking/cisco-ios/hsrp/config). Start from empty lab devices with compatible serial interfaces. Set clocking on the cable end supplying it if your image requires that.

| Core R1 interface | Other end, Serial2/0 | LAN address on FastEthernet0/0 | Priority |
|---|---|---|---|
| Serial2/1 `192.168.3.1` | R2 `192.168.3.2` | `192.168.4.2` | 130 |
| Serial2/2 `192.168.2.1` | R3 `192.168.2.2` | `192.168.4.3` | 120 |
| Serial2/3 `192.168.1.1` | R4 `192.168.1.2` | `192.168.4.4` | 110 |

1. Use `/24` on the numbered physical networks. Join all three LAN ports to one switch. Give the test host `192.168.4.10/24` and gateway `192.168.4.1`. R2 excludes this host address from its DHCP pool.
2. Load the matching files. Check the upstream EIGRP neighbours. R1 owns test address `192.0.2.53/32` on a loopback [software interface].
3. Read `show standby brief`. Expect R2 active and R3 standby after the election.
4. On R2 inspect `show ip sla statistics 10` and `show track 10`. IP SLA [a scheduled service test] sends echo requests every five seconds. A host route keeps them on R2's own uplink.
5. Shut R2's **upstream** lab port. Watch the tracking state, priority, role and client pings. A decrement of 11 changes 130 to 119. A healthy R3 at 120 can take over.
6. Restore the port. Wait for a successful probe and check which device resumes forwarding. Restore the original snapshot.

A shared test target can fail for everyone. Compare all three results before blaming an uplink. Gateway takeover alone cannot copy firewall sessions or renew an address lease.

### 6.8 Share gateway work with GLBP

**Gateway Load Balancing Protocol** (GLBP) gives several routers forwarding work behind one IP. The active virtual gateway (AVG) answers ARP. Each active virtual forwarder (AVF) handles traffic for a virtual MAC address.

Use the separate [GLBP files](https://github.com/ajettesla/infra-handbook/tree/main/03-networking/cisco-ios/glbp/config). R4 is the core here. Match each serial pair by subnet. R1, R2 and R3 share the LAN on `192.168.4.4`, `.2` and `.3`. Clients use `192.168.4.1`.

1. Check `show glbp brief`. The preferred AVG is R1 at priority 130.
2. Start several clients with empty neighbour caches. Compare their ARP entries for the same gateway IP. Round-robin selection rotates the MAC addresses returned.
3. Compare `show glbp` forwarder roles and packet counters. One busy client can still put most traffic on one router.
4. Disconnect one forwarder's LAN port. Observe ownership transfer, restore the port and return to the snapshot.

These files do not track upstream health. A broken uplink with a healthy LAN needs a separate tracking design.

### 6.9 Decide what waits when a link fills

**Quality of service** (QoS) sets rules for sharing a busy link. A **queue** holds packets waiting to leave. **Shaping** delays excess traffic. **Policing** drops or marks traffic above a limit. A mark by itself reserves no capacity.

Use the [two QoS files](https://github.com/ajettesla/infra-handbook/tree/main/03-networking/cisco-ios/qos/config). Connect the two GigabitEthernet0/0/0 ports across `192.0.2.0/24`. R1 faces `192.168.1.0/24`. R2 faces `198.51.100.0/24`. Confirm the return route first.

| Traffic class | R1 outbound DSCP [six-bit treatment label] | R1 scheduling example | R2 inbound precedence [three high bits] |
|---|---|---|---|
| RTP [real-time media] | EF 46 | Priority 56 kb/s | 5 |
| HTTP | AF31 26 | Bandwidth 50 kb/s | 1 |
| ICMP | AF11 10 | Bandwidth 25 kb/s | 0 |

Generate one ping and one plain HTTP request between lab hosts. Use `show policy-map interface GigabitEthernet0/0/0` on both ends. Compare each class counter before and after. R2 deliberately rewrites the high bits. An encrypted web request may miss the plain HTTP class.

Priority and bandwidth affect scheduling during congestion. These small lab rates need platform support. Remove each `service-policy` from its own direction before removing its policy, or restore the snapshot.

**Check yourself.** A gateway changes owners and new web requests work. Must an existing session survive? No. Its return path and any stored connection state must survive too.

**Read further** · [OSPF](https://www.cisco.com/c/en/us/td/docs/routers/ios/config/17-x/ip-routing/b-ip-routing.pdf#page=242) · [EIGRP](https://www.cisco.com/c/en/us/support/docs/ip/enhanced-interior-gateway-routing-protocol-eigrp/13669-1.html) · [BGP](https://www.cisco.com/c/en/us/td/docs/routers/ios-xe/ip-routing/b-ip-routing/m_irg-basic-net-0.html) · [BGP filtering](https://www.rfc-editor.org/rfc/rfc8212.html) · [VRF](https://www.cisco.com/c/en/us/td/docs/routers/ios-xe/ip-routing/b-ip-routing/m_iro-vrf-lite-pe-ce.html) · [HSRP tracking](https://www.cisco.com/c/en/us/support/docs/ip/hot-standby-router-protocol-hsrp/9281-3.html) · [GLBP](https://www.cisco.com/c/en/us/td/docs/routers/ios/config/17-x/ntw-servs/b-network-services/m_fhp-glbp-0.html) · [QoS marking](https://www.cisco.com/c/en/us/td/docs/routers/ios/config/17-x/qos/b-quality-of-service/m_qos-mrkg.html)

[Contents](#contents)

## Part 7 Control

### 7.1 Decide which conversations are allowed

Return to the single-router project from Part 5. A should open W's page. A should have no other access to the server network. We need a test for each half of that statement.

A **firewall** applies rules to traffic crossing a boundary. A **zone** groups interfaces with similar trust. An **access control list** (ACL) is an ordered set of matching rules. The first match wins in the IOS list below.

A **stateless** check examines one packet. A **stateful** firewall also keeps a session record. That lets it recognise replies to a permitted request. Both directions usually need to reach the same state or a synchronised copy.

| Field in the first packet | Example | Why record it? |
|---|---|---|
| Source IP and port | `10.77.10.10:51342` | Distinguish simultaneous clients and requests |
| Destination IP and port | `10.77.20.10:8080` | Identify the requested endpoint |
| Protocol | TCP | Distinguish TCP 8080 from UDP 8080 |

Together these five values form the **five-tuple** [short description of one direction of a conversation]. Reversed addresses and ports describe the reply before any address changes.

### 7.2 Test one rule and its boundary

Use R's local console. Verify W serves HTTP and answers a ping from A before changing anything. Record `show ip interface GigabitEthernet0/0.10`. If it already has an incoming list, use a clean project.

Apply this IPv4 list only on the **users** subinterface. Incoming means entering R from the client.

```ios
configure terminal
ip access-list extended BOOK-USERS
 10 permit tcp 10.77.10.0 0.0.0.255 host 10.77.20.10 eq 8080
 20 deny ip 10.77.10.0 0.0.0.255 10.77.20.0 0.0.0.255 log
 30 permit ip any any
 exit
interface GigabitEthernet0/0.10
 ip access-group BOOK-USERS in
 end
show ip access-lists BOOK-USERS
```

Line 30 leaves unrelated lab traffic alone. Without it the list ends in an implicit denial [an unwritten final block]. A production boundary needs explicit permissions for required services. IPv6 needs separate controls.

1. From A run `curl --noproxy '*' --max-time 4 http://10.77.20.10:8080/`. Expect the page. Check the match count on line 10.
2. Run `ping -c 2 10.77.20.10` from A. Expect no echo replies and more matches on line 20.
3. Compare `show logging` with the counters. Logging may combine or limit repeated messages. One message need not represent one packet.
4. Remove the attachment before deleting the list. Verify ping and HTTP again.

```ios
configure terminal
interface GigabitEthernet0/0.10
 no ip access-group BOOK-USERS in
 exit
no ip access-list extended BOOK-USERS
end
```

This proves two outcomes for one source network. The rule does not control traffic switched inside a VLAN. A reply enters a different interface.

### 7.3 Follow addresses before and after NAT

**Network address translation** (NAT) rewrites addresses as traffic crosses a boundary. **Source NAT** changes who appears to send the packet. **Destination NAT** changes where it goes. **Port address translation** (PAT) also uses port numbers so several clients can share an address.

Imagine two clients choosing the same source port. A translating router can give one connection a different outside port. It uses the stored mapping to send replies back.

| Observation point | Source | Destination |
|---|---|---|
| Before source translation | `10.77.10.10:51342` | `198.51.100.8:443` |
| After source translation | `192.0.2.9:61001` | `198.51.100.8:443` |
| Reply outside | `198.51.100.8:443` | `192.0.2.9:61001` |
| Reply inside | `198.51.100.8:443` | `10.77.10.10:51342` |

These are illustrative values. `192.0.2.0/24`, `198.51.100.0/24` and `203.0.113.0/24` are documentation ranges. Keep them inside the lab.

#### Try PAT on a fresh router

Use A on GigabitEthernet0/0. Put a lab host `192.0.2.8/24` directly on GigabitEthernet0/1. Use `192.0.2.9` as its gateway. Start Part 4's web server there with `--bind 192.0.2.8`.

```ios
configure terminal
interface GigabitEthernet0/0
 ip address 10.77.10.1 255.255.255.0
 ip nat inside
 no shutdown
 exit
interface GigabitEthernet0/1
 ip address 192.0.2.9 255.255.255.0
 ip nat outside
 no shutdown
 exit
ip access-list standard BOOK-SOURCES
 permit 10.77.10.0 0.0.0.255
 exit
ip nat inside source list BOOK-SOURCES interface GigabitEthernet0/1 overload
end
```

Request `http://192.0.2.8:8080/` from A. Check `show ip nat translations` and `show ip nat statistics` promptly. The web log should record `192.0.2.9` as its peer. The selected outside port might equal the original port.

The list here selects addresses for translation. A failure to match can leave traffic untranslated. It does not establish a filtering policy. Restore the clean router snapshot after checking both sides.

#### Join two sites that picked the same address range

Use the separate [overlapping-address files](https://github.com/ajettesla/infra-handbook/tree/main/03-networking/cisco-ios/nat/config). Both LANs use `192.168.1.0/24`. If PC1 tried the real PC2 address, it would ask for a neighbour on the wrong LAN.

| Device | Inside or left side | Outside or right side |
|---|---|---|
| PC1 and R1 | PC1 `192.168.1.20`, gateway `192.168.1.1` | R1 `192.0.2.2` |
| R2 | `192.0.2.1` marked inside | `198.51.100.1` marked outside |
| R3 and PC2 | R3 `198.51.100.2` | PC2 `192.168.1.10`, gateway `192.168.1.3` |

1. Use `/24` on the links. Connect R2 Serial2/0 to R1 and Serial2/1 to R3. Apply each file to its named router.
2. On R2 check routes for `10.10.10.10` and `192.168.1.10` toward R3. Check `192.168.1.20` toward R1. Host routes distinguish those two real addresses.
3. From PC1 ping **`10.10.10.10`**, the alias [substitute address] for PC2. Allow echo replies on the lab endpoints.
4. Compare the four columns in `show ip nat translations` with the table. Capture each LAN separately. Restore the project afterwards.

| IOS label | Value | Whose address is this? |
|---|---|---|
| Inside local | `192.168.1.20` | PC1 as seen at home |
| Inside global | `203.0.113.20` | PC1 as seen by PC2 |
| Outside local | `10.10.10.10` | PC2 as seen by PC1 |
| Outside global | `192.168.1.10` | PC2 as seen at home |

This mapping handles the named hosts. It cannot distinguish two identical real destinations using one ordinary routing table. Larger overlaps call for separate routing tables or renumbering.

### 7.4 Trace a connection through a firewall

Suppose a lab firewall publishes `192.0.2.80:8080` to W at `10.77.20.10:8080`. A test client uses `192.0.2.50`. The outside address must reach the firewall first. W must send the reply through it.

A **policy** states the allowed traffic. A **session log** records a decision or the result. A **proxy** [program accepting one connection and opening another] creates two distinct connections. Use its request identifier to join them when available.

| Platform | How to inspect this example | Evidence to save |
|---|---|---|
| Cisco ASA | Inspect `show nat detail`, `show access-list` and `show route`. On modern ASA, an access rule for the published server refers to its real address | Compare `show xlate` mappings with `show conn` connections and rule hit counts |
| Cisco Secure Firewall Threat Defense | Find the matching access control rule. Enable connection logging at the end for final totals. Select the destination, save and deploy to the lab device | Compare rule identity, action, address fields, bytes and ending time in Connection Events |
| FortiGate | Check the incoming interface, virtual IP [destination mapping], outgoing interface and matching firewall policy. Select logging for all accepted sessions on that test rule where needed | In Forward Traffic compare policy ID, original destination, translated destination, ports and action. Check deny logging separately |
| Palo Alto PAN-OS | Check NAT rules in order. For destination NAT, security policy uses original addresses and the destination zone after translation. Enable session-end logging and commit to the lab device | Use Monitor → Traffic. Compare rule, zones, NAT fields, action and session end reason |

On an ASA with the outside interface named `outside`, this command models one packet.

```text
packet-tracer input outside tcp 192.0.2.50 51342 192.0.2.80 8080 detailed
```

Read each phase and final action. A simulated allow cannot prove W is listening. Send one actual request. Compare the client result, firewall record and W's access log.

For every temporary logging change, save the previous rule settings first. Restore and deploy those settings after the test. Restrict log access. Names, URLs and address mappings can identify a person.

### 7.5 Read a decision without guessing

An example, using common field names, might look like this.

```text
time=14:02:07Z action=allow rule=book-web protocol=tcp
src=192.0.2.50:51342 dst=192.0.2.80:8080 translated_dst=10.77.20.10:8080
client_bytes=420 server_bytes=0 end=timeout
```

The firewall allowed the session and counted no returning bytes in this record. Check whether W received the request. If it did, check its local firewall, listener and gateway. A different return path may hide replies from this firewall.

**Check yourself.** If no deny event appears, did the firewall allow the packet? The packet might never have arrived. Also check the logging setting, time window and collection path.

**Read further** · [Traditional NAT](https://www.rfc-editor.org/rfc/rfc3022.html) · [IOS translation](https://www.cisco.com/c/en/us/support/docs/ip/network-address-translation-nat/26704-nat-faq-00.html) · [ASA access rules](https://www.cisco.com/c/en/us/td/docs/security/asa/asa920/configuration/firewall/asa-920-firewall-config/access-acls.pdf#page=4) · [Threat Defense logging](https://docs.manage.security.cisco.com/t_logging-settings-in-an-ftd-access-control-rule.html) · [FortiGate policies](https://docs.fortinet.com/document/fortigate/7.4.3/cli-reference/333889629/config-firewall-policy) · [PAN-OS rules](https://docs.paloaltonetworks.com/ngfw/networking/nat/nat-policy-rules)

[Contents](#contents)

## Part 8 Tunnel

### 8.1 Carry one packet inside another

Two offices want their private networks to communicate. The routers between them know only the outside addresses. A **tunnel** gives the offices a virtual link across that network.

The **underlay** is the existing path between tunnel endpoints. The **overlay** is the logical network carried inside it. **Encapsulation** adds an outer header. The far end removes that header before forwarding the original packet.

```mermaid
flowchart TD
    A["Office A host"] --> L["Left router"]
    L -->|"Outer packet"| T["Transit routers"]
    T --> R["Right router"]
    R --> B["Office B host"]
    L -. "Virtual link carrying the original packet" .-> R
```

| Mechanism | What it carries | What provides protection? |
|---|---|---|
| Linux TUN | IP packets exchanged with a program | The program must provide any required protection |
| Linux TAP | Ethernet frames, including broadcasts | The program and network design determine protection |
| GRE [Generic Routing Encapsulation] | A packet inside another packet | Plain GRE has no built-in secrecy |
| IPsec [IP security] | IP traffic selected by policy or routed into a protected interface | Negotiated security settings can authenticate and encrypt traffic |

Use a routed link when only IP connectivity is required. Bridging distant LANs extends broadcast traffic and possible loops. Try the separate Linux [bridge lab](../../../01-linux/networking/docs/06-bridges.md) and [TUN and TAP lab](../../../01-linux/networking/docs/07-tun-tap.md) for the host view.

### 8.2 Build and observe a GRE link

Use [the four GRE routers](https://github.com/ajettesla/infra-handbook/tree/main/03-networking/cisco-ios/gre-tunnel/config) in a new project. Connect R0, R1, R2 and R3 in order. The transit links use `10.1.1.0/24`, `10.1.2.0/24` and `10.1.3.0/24`.

1. Apply the physical interface blocks and EIGRP 10 first. R0 must reach `10.1.3.2` from `10.1.1.1`. Check the reverse direction from R3.
2. Add the Tunnel0 sections. R0 uses `192.0.2.2/30` and R3 uses `192.0.2.1/30`. Each destination is the other router's **outer** address.
3. On R0 run `show interface Tunnel0` and `ping 192.0.2.1 source 192.0.2.2`. An up interface alone cannot prove that the far router decapsulates [removes the wrapper].
4. Add EIGRP 100 on the endpoints. `network 192.0.2.0 0.0.0.3` selects the tunnel. Only the tunnel should exchange hellos for this group.
5. Expect `show ip route 192.168.2.0` on R0 to use Tunnel0. Expect `show ip route 10.1.3.2` to keep using the physical network.
6. Test between LAN hosts `192.168.1.10/24` and `192.168.2.10/24` using each LAN's `.1` gateway. Observe a transit link and a LAN link. Then restore the snapshot.

On the middle link, look for IP protocol **47**, the GRE number. It has no TCP or UDP port. If the route to the outer endpoint points back into the tunnel, delivery depends on the very link being built. Correct that route first.

### 8.3 Choose a protected site connection

A **virtual private network** (VPN) connects users or sites across another network. These examples use **IKEv2** [Internet Key Exchange version 2] to authenticate peers and agree protection settings.

A **security association** (SA) holds agreed state. The IKE SA protects negotiation. A pair of IPsec SAs carries traffic in opposite directions. **ESP** [Encapsulating Security Payload] protects those data packets in these examples.

Choose **one** row for a fresh project. The folders contain alternative designs.

| Files | What selects the traffic? | What to check |
|---|---|---|
| [Policy-based site-to-site IPsec](https://github.com/ajettesla/infra-handbook/tree/main/03-networking/vpn/site-to-site-ipsec/config) | A crypto map [protection policy attached to an interface] matches the two LANs | Opposite selectors at the peers, physical exit route and map attachment |
| [GRE protected by IPsec](https://github.com/ajettesla/infra-handbook/tree/main/03-networking/vpn/ipsec-over-gre/config) | A route selects a GRE tunnel. A protection profile secures its packets | `tunnel mode gre ip` with transport mode. The older folder name describes the layers in reverse |
| [Route-based IPsec](https://github.com/ajettesla/infra-handbook/tree/main/03-networking/vpn/route-based/config) | A route selects a VTI [virtual tunnel interface] | `tunnel mode ipsec ipv4` with tunnel mode. There is no GRE layer |

**Transport mode** here protects the GRE content using the existing outer IP header. **Tunnel mode** protects a complete inner IP packet under another header. A policy selector identifies traffic for protection. Review firewall rules separately.

### 8.4 Bring up one design in stages

Use compatible IOS XE lab images with the required security features. These files are configuration examples. Check interface names, licensing and supported proposals in your image before use.

| Node | Local side | Transit side |
|---|---|---|
| R1 | `192.168.1.1/24` | `10.1.1.1/24` toward R2 |
| R2 | `10.1.1.2/24` toward R1 | `10.1.2.2/24` toward R3 |
| R3 | `192.168.2.1/24` | `10.1.2.1/24` toward R2 |

1. Connect two LAN hosts using the same addresses as 8.2. Attach only the three routers in this table. Start with the physical interfaces and host routes to the other peer.
2. From R1 ping `10.1.2.1` using source `10.1.1.1`. Repeat from R3 in reverse. R2 needs only the transit networks.
3. Review each peer identity and proposal [list of acceptable protection settings]. Replace `<LAB_PAIR_SECRET>` privately with the same unique lab secret at both ends. Keep filled copies, command history and captures private.
4. Apply the IKEv2 blocks, IPsec settings and the selected attachment on both endpoints. Check intermediate firewalls for UDP 500, UDP 4500 when using NAT traversal, and ESP protocol 50 when carried directly.
5. Apply the remote LAN route. In the map design it points toward R2. In the interface designs Tunnel0 uses `192.0.2.1/30` on R1 and `192.0.2.2/30` on R3.
6. Start a request from one LAN host to the other. A router ping sourced from a transit address can miss the map selectors.
7. Run the checks below on both ends. Repeat the request and compare the counter changes.

```text
show ip route 10.1.2.1
show ip route 192.168.2.10
show crypto ikev2 sa
show crypto ipsec sa
```

Those route destinations are for R1. On R3 use `10.1.1.1` and `192.168.1.10`. Expect an established IKE session. For a successful two-way request, encapsulated and decapsulated counts should grow at both ends.

| First missing evidence | Check next |
|---|---|
| No peer reachability | Physical routes, source address and transit interfaces |
| No IKE session after traffic | Peer identity, matching proposals, shared secret and UDP reachability |
| IKE established but no protected packets | Matching LAN selectors, translation before selection, tunnel profile and remote LAN route |
| Outbound counters only | Opposite peer counters, reverse policy and destination gateway |
| Small exchanges work, large ones hang | Packet size and control messages in 8.5 |

Stop the hosts and restore all three routers from clean snapshots. Remove private working copies and retire the test secret. Keep only redacted [private values removed] results.

### 8.5 Understand a size failure

The **maximum transmission unit** (MTU) limits the packet size a link can carry. The smallest limit along a path is its **path MTU**. Extra headers consume part of that allowance.

With an outer IPv4 limit of 1,500 bytes, a basic 20-byte IPv4 header and 4-byte GRE header leave 1,476 bytes. Additional options and IPsec change that number. A TCP **maximum segment size** (MSS) describes TCP data bytes. It excludes the IP and TCP headers.

On a Linux lab host in 8.2, compare these requests.

```bash
ping -4 -c 2 -M do -s 1200 192.168.2.10
ping -4 -c 2 -M do -s 1448 192.168.2.10
ping -4 -c 2 -M do -s 1449 192.168.2.10
```

The payload plus eight ICMP bytes and twenty IPv4 bytes totals 1,476 bytes for the second test. The next adds one byte. Actual outcomes depend on tunnel MTU and outer fragmentation [splitting a packet into pieces].

Check for IPv4 “fragmentation needed” or IPv6 “Packet Too Big” messages. Blocking these can hide a lower limit. TCP MSS adjustment helps TCP only. Measure the path before changing a setting.

### 8.6 Recognise remote access problems

A remote-user VPN gives one device a path into a private network. A **split tunnel** sends selected networks through it. A **full tunnel** usually installs routes for general traffic too. DNS decisions can differ by name.

Compare the route and resolver before and after connection. On Windows use `Get-NetRoute` and `Get-DnsClientServerAddress`. On Linux use `ip route get` with the internal destination and `resolvectl status` where available. Check the VPN's assigned address, gateway, allowed routes and login record.

#### Read a Cisco Secure Client connection

The AnyConnect VPN module can use TLS [protected transport used by HTTPS] or IPsec, depending on the gateway and profile. The login page and the tunnel can use different transports. Check the connected session itself.

1. On a Windows lab client, record `Get-NetIPConfiguration` and `Get-DnsClientServerAddress` before connecting.
2. Connect to your configured lab gateway. Open the gear icon, then **Advanced Window → Statistics → AnyConnect VPN**. Control names vary across releases.
3. Record the assigned VPN address, gateway and transport when shown. Use **Export Stats** for a before-and-after comparison. Avoid resetting counters during an investigation.
4. For one approved internal service, compare `Resolve-DnsName` with `Find-NetRoute -RemoteIPAddress` followed by the returned IP. Check the interface chosen for that destination.
5. Make one application request and compare the byte counters. Background traffic can increase them too. Match the time and source with the gateway record.
6. Disconnect and verify that temporary routes and resolver settings disappear. Keep exports private. Diagnostic bundles can contain names, addresses and detailed logs.

See [Cisco Secure Client diagnostics](https://www.cisco.com/c/en/us/td/docs/security/vpn_client/anyconnect/Cisco-Secure-Client-5/admin/guide/b-cisco-secure-client-admin-guide-5-0/troubleshoot-anyconnect.pdf#page=1).

**Check yourself.** The public login page works, but an internal name fails. First compare the selected resolver and its route. A successful login proves little about internal DNS.

### 8.7 Test two WireGuard peers on Linux

**WireGuard** creates a protected IP link between peers. Each peer has a private key that stays local. The other peer receives only its public key. An **endpoint** here is the outside IP address and UDP port where a peer receives protected traffic.

The **AllowedIPs** list has two jobs. For outgoing packets, it selects a peer using the inner destination. For incoming packets, it checks which inner source addresses that peer may send. The operating system must also send the packet to the WireGuard interface.

| Setting | Left host | Right host |
|---|---|---|
| Outer address | `192.0.2.10/24` on under0 | `192.0.2.20/24` on under1 |
| Inner address | `10.88.0.1/24` on book0 | `10.88.0.2/24` on book0 |
| Remote endpoint | `192.0.2.20:51820` | `192.0.2.10:51820` |
| Allowed remote address | `10.88.0.2/32` | `10.88.0.1/32` |

Use an Ubuntu lab VM with kernel support for WireGuard. Read [the complete exercise](https://github.com/ajettesla/infra-handbook/blob/main/03-networking/labs/scripts/wireguard-lab.sh) first. Run these commands from the repository root.

```bash
sudo apt-get update
sudo apt-get install iproute2 iputils-ping wireguard-tools
sudo bash 03-networking/labs/scripts/wireguard-lab.sh
```

Follow the script from top to bottom.

1. Two namespaces share a private virtual cable. An ordinary ping proves the outer path before a tunnel exists.
2. Each namespace creates its own `book0` interface. `wg genkey` supplies a new private key directly to `wg set`. The script reads only the public keys back.
3. Each side receives its address, the other peer's public key, an endpoint and one allowed inner address.
4. The left route lookup should show `10.88.0.2 dev book0 src 10.88.0.1`. An inner ping triggers the handshake [exchange that establishes a protected session].
5. `wg show book0 latest-handshakes` gives a peer key and time in seconds since 1970 UTC. `wg show book0 transfer` gives received and sent bytes. The script runs both commands inside the left namespace.
6. The right peer temporarily expects `10.88.0.3/32`. The actual inner source is `10.88.0.1`. The outer ping still works, but the inner request fails.
7. The script restores `10.88.0.1/32`, verifies recovery and removes the two namespaces. The temporary interfaces and keys disappear with them. Installed packages remain.

Expect these checkpoints among the output.

```text
PASS WireGuard outer network
PASS WireGuard inner request and reply
PASS outer path still works while the inner source is excluded
PASS restored WireGuard peer policy
```

| Problem | First check |
|---|---|
| Cannot add a WireGuard interface | Kernel support and permission to create links in a namespace |
| No handshake after a request | Public key pairing, outer addresses, UDP ports and route to the endpoint |
| Recent handshake but missing inner reply | Inner route, remote allowed source, local allowed destination and host filtering |
| Peer ping works but a network behind the peer fails | Routing, forwarding, permissions and return path on that additional network |

This lab ends at the two peers. It does not enable forwarding to another LAN or change the VM's default route. See [WireGuard Quick Start](https://www.wireguard.com/quickstart/).

**Read further** · [GRE](https://www.rfc-editor.org/rfc/rfc2784.html) · [IPsec](https://www.rfc-editor.org/rfc/rfc4301.html) · [IKEv2](https://www.rfc-editor.org/rfc/rfc7296.html) · [Virtual tunnel interfaces](https://www.cisco.com/c/en/us/td/docs/routers/ios-xe/security-vpn/security-vpn/m_sec-ipsec-virt-tunnl-0.html) · [GRE sizing](https://www.cisco.com/c/en/us/support/docs/ip/generic-routing-encapsulation-gre/25885-pmtud-ipfrag.html) · [IPv6 path MTU](https://www.rfc-editor.org/rfc/rfc8201.html)

[Contents](#contents)

## Part 9 Operate

### 9.1 Match clocks before matching events

A **log** is a record of something that happened. If two clocks disagree, a reply can appear earlier than its request. Save each device's time, time zone and clock status before building a timeline.

**Network Time Protocol** (NTP) estimates clock differences by exchanging timestamps. A **stratum** is a level in the time-source hierarchy. A low number alone cannot prove the clock is correct.

Use [the three time examples](https://github.com/ajettesla/infra-handbook/tree/main/03-networking/cisco-ios/ntp/config). This exercise uses static routes. It has no external clock.

1. Join R1 `192.168.3.2` to R2 `192.168.3.1`. Join R2 `192.168.4.1` to R3 `192.168.4.2`. Use `/24` links.
2. Apply the matching files. R3 provides its own lab clock at `192.0.2.3` using `ntp master 10`. Use approved independent time sources for real systems.
3. Ping `192.0.2.3` from R1. Check R3's return route to `192.168.3.0/24`. The clients send from their outgoing interfaces here.
4. Wait several polling intervals. Compare `show clock detail`, `show ntp associations` and `show ntp status` on R1 and R2.
5. Look for a selected source, often marked `*`, and a synchronised clock. If reachable but unselected, inspect UDP 123, reported clock status and offset [estimated time difference]. Restore the snapshot.

Use UTC [a shared world time standard] when comparing devices. Preserve the original time zone. Record collection time separately from the time reported by the device.

### 9.2 Control who can manage the network

The **management plane** handles administrator access. The **control plane** learns paths and neighbours. The **data plane** forwards ordinary traffic. One can fail while others work.

**SSH** [Secure Shell] protects an interactive remote session. A host key identifies the device. Verify its fingerprint [short key identifier] through the console before trusting a new connection.

**AAA** separates three questions.

| Function | Question | Evidence |
|---|---|---|
| Authentication | Who signed in? | Accepted or rejected login |
| Authorisation | What may this identity do? | Role or command decision |
| Accounting | What activity did the system record? | Start, stop or command record where enabled |

Use [the AAA examples](https://github.com/ajettesla/infra-handbook/tree/main/03-networking/cisco-ios/aaa/config) separately. R1 uses TACACS+ [central device administration protocol] over TCP 49. R2 uses RADIUS [network access protocol] with UDP 1812 for login and 1813 for accounting. The server at `10.1.1.10` must run the matching service.

#### Prepare local recovery first

Keep the console open on an isolated device. Save its state somewhere private. Check `show line` for all virtual terminal (VTY) lines [remote login slots]. The example covers lines 0–4. Review any remaining ranges too.

For a fresh compatible IOS XE image, set a unique hostname, domain, local recovery account and SSH host key. Replace placeholders privately. Never replace existing keys as a routine test.

```ios
configure terminal
hostname R1
ip domain name lab.test
username labadmin privilege 15 secret <LOCAL_SECRET>
crypto key generate rsa modulus 3072
ip ssh version 2
line vty 0 4
 transport input ssh
 login local
 exit
end
show ip ssh
```

Privilege 15 gives full administration on typical IOS devices. Restrict this recovery account and the management network. Set the interface address from the selected file. From the authorised lab client verify a second SSH session using `ssh labadmin@10.1.1.2` for R1. Check the host key first.

#### Limit an unattended session

A login banner [message before sign-in] identifies the access conditions. An idle timeout closes an abandoned session. Save the current settings first. On the same isolated router, apply the timeout to the prepared lines only.

```ios
configure terminal
banner login #Authorised lab access only.#
line vty 0 4
 exec-timeout 10 0
 end
show running-config | section line vty
```

The two values mean ten minutes and zero seconds. Open a second session and confirm the message and timeout. Keep the console open. Review every VTY range and use your organisation's approved notice for real devices. The recovery snapshot below also restores these settings.

See [IOS XE line settings](https://netascode.cisco.com/docs/data_models/iosxe/device/line) and [banner settings](https://netascode.cisco.com/docs/data_models/iosxe/device/banner/).

#### Move one test login to the server

1. Register the router as a client on the server. Match the actual request source, `10.1.1.2` for R1 or `10.1.1.1` for R2. Give each device its own shared secret.
2. Create a named lab identity with limited rights. Confirm the server can route replies. Keep the console available throughout.
3. Apply the selected server and AAA blocks. Replace both placeholders privately. `aaa new-model` can change existing login behaviour. Use a disposable image.
4. Read the named method list `LAB-LOGIN`. Its server group comes first. Local recovery is tried when that method returns an error, such as an unreachable server. An explicit rejection normally ends the attempt.
5. The attachment is intentionally commented in the files. On the prepared lab lines apply `login authentication LAB-LOGIN` under `line vty 0 4`. Keep `transport input ssh`.
6. Start a fresh SSH connection with the authorised identity. Compare `show users`, `show aaa servers` where supported and the server's matching login record.
7. Restore the lab snapshot from the console. Confirm the original login works. Retire the lab accounts and secrets.

The examples enable login authentication. Specifying an accounting port alone will produce no command history. Authorisation and accounting require their own method lists, server policy and tests. Test recovery before expanding access controls.

### 9.3 Collect counters with SNMPv3

**Simple Network Management Protocol** (SNMP) lets a manager ask a device's agent [local monitoring service] for named values. An **object identifier** (OID) is a numeric path to a value. A **MIB** [management information base] explains its name, units and type.

A **poll** asks for a value, usually on UDP 161. A **trap** sends a notification, commonly to UDP 162. An **inform** requests an acknowledgement. Polling may miss a brief outage. A notification may be lost. Combine the two when an outage matters.

Use [the SNMPv3 files](https://github.com/ajettesla/infra-handbook/tree/main/03-networking/cisco-ios/snmp/config). R0, R1 and switch S0 use `192.168.1.1`, `.2` and `.3` on one `/24`. Connect the lab manager as `192.168.1.50`. Ensure the switch management VLAN has an active port.

1. Apply the read-only view, the `BOOK-MANAGER` source list and group `BOOK`. The lab view includes a broad tree. Limit it to needed objects before deployment.
2. Create a private user in that group. On supported images use the pattern below. Check `snmp-server user ?` for supported authentication and privacy options. Match both settings in the manager.
3. Verify `show snmp group`, `show snmp user` and `show access-lists BOOK-MANAGER`. Configure the manager for `authPriv` [authenticated and encrypted messages].
4. Read `sysUpTime.0` at `1.3.6.1.2.1.1.3.0` twice, ten seconds apart. Expect an increase near 1,000 hundredths of a second unless the management service restarted.
5. Request a single interface counter. Confirm the interface name before comparing samples. Restore the test devices and delete the manager's lab credentials.

```text
snmp-server user bookreader BOOK v3 auth sha-2 256 <AUTH_SECRET> priv aes 128 <PRIV_SECRET>
```

Use different private values. This syntax requires an image supporting SHA-2 for SNMP. Avoid exposing credentials in command histories or screenshots. A configured group alone cannot respond as a user.

**Calculate a rate.** An octet is eight bits. Suppose a 64-bit input counter rises from 1,000,000 to 1,750,000 octets in 10 seconds. The mean input rate is `(1,750,000 − 1,000,000) × 8 ÷ 10 = 600,000 bit/s`. Check for a reset or counter rollover before interpreting a negative change.

### 9.4 Send events to a collector

A **collector** receives records from other devices. **Syslog** is a common message format and delivery method. A local buffer [limited memory for recent messages] can fill or disappear when a device restarts.

| Number | Severity | Typical use |
|---|---|---|
| 0–2 | Emergency, alert, critical | Severe service failure |
| 3–4 | Error, warning | Failed operation or a condition needing attention |
| 5–6 | Notice, informational | State changes and routine activity |
| 7 | Debug | Detailed temporary diagnosis |

A threshold of 6 includes levels 0 through 6. A **facility** labels the message family. In standard syslog the priority number combines facility and severity. For example, `<165>` means facility 20 and severity 5 because `20 × 8 + 5 = 165`.

#### Prove delivery with one known event

Use an isolated router and a test collector `192.168.1.50` on the management LAN. Enable a UDP 514 listener on that collector for this exercise. Limit accepted sources to the router. Save the router's existing logging configuration.

```ios
configure terminal
service timestamps log datetime msec show-timezone
logging buffered 32768 informational
logging host 192.168.1.50 transport udp port 514
logging trap informational
logging on
end
show logging
```

1. Check the clock and route to the collector. Record the router's actual source address.
2. Create an unused lab `interface Loopback77`, enter `shutdown` and then `no shutdown`. Look for its state changes locally. Choose an unused number and leave the management path alone.
3. Compare the local line with the collector's raw message [original received text]. Search for the interface name and the device identity.
4. In the search platform, compare device time, receipt time and field values. Save one example without secrets.
5. Remove only the loopback you created. Restore previous logging settings, stop the temporary listener and remove its temporary permission.

An illustrative IOS message is `%LINEPROTO-5-UPDOWN: Line protocol on Interface Loopback77, changed state to up`. The middle number gives severity. Exact wording and available events depend on the device.

UDP syslog provides no delivery acknowledgement or confidentiality. Use a supported protected transport, such as syslog over TLS, outside this closed exercise. Verify the peer identity, buffering behaviour and how the collector handles an outage.

| Missing copy | Next observation |
|---|---|
| No local event | Event setting, actual change, severity and buffer rollover |
| Local only | Source interface, route, filtering, chosen transport and listening port |
| Received but absent from search | Collector queue, destination, parsing errors and search time range |
| Present but wrong fields | Compare the original line with the extracted hostname, timestamp and message ID |

### 9.5 Choose the right type of evidence

A **flow record** summarises packets observed together over time. **IPFIX** [IP Flow Information Export] lets an exporter describe the fields to a collector using a template. A missing template can leave later records unreadable.

| Evidence | Good question | Limitation |
|---|---|---|
| Interface counters | Did errors or usage increase? | Cannot name the request |
| DHCP lease | Which client held an address at this time? | Address reuse makes a current lease insufficient |
| Resolver log | Which name did that resolver receive? | A cache or different resolver can hide lookups |
| Flow or firewall record | Which endpoints communicated and how many bytes passed? | Sampling, direction and NAT can change the picture |
| Packet capture | Which message crossed this observation point? | Encryption and capture loss limit visibility |
| Application log | How did the server handle the request? | A request stopped earlier may produce no entry |

One long connection can produce several flow records when an export timer expires. Two observation points may describe the same bytes. Preserve the observation point, direction, sampling settings, original addresses and time range before summing.

**Plan storage.** At 100 records per second and 500 bytes each, one day contains `100 × 500 × 86,400 = 4,320,000,000` bytes, or 4.32 GB. Thirty days gives 129.6 GB before indexing, copies and compression. Measure peak periods too.

Collect only needed fields. Limit access and retention. Full packet contents may include credentials. Obtain permission and agree deletion times before capturing real traffic.

### 9.6 Copy traffic with SPAN

**Switched Port Analyzer** (SPAN) copies selected frames to an observation port. It lets an analyst see another port's traffic. A capture device attached to an ordinary switch port normally misses other hosts' unicast conversations.

Use [the switch and router files](https://github.com/ajettesla/infra-handbook/tree/main/03-networking/cisco-ios/span/config). Start with empty compatible switches. Keep the observation port dedicated.

1. Connect Ethernet0/0 and Ethernet0/1 across IOU1 and IOU2. The files use PAgP [Cisco link bundling protocol]. One end initiates with `desirable` and the other responds with `auto`.
2. Confirm `show etherchannel summary` reports Port-channel10 with two bundled members. Attach the DHCP server and client to IOU2 Ethernet0/2 and Ethernet0/3.
3. Attach the capture machine to IOU2 Ethernet1/0. Do not use this port for device management.
4. Verify `show monitor session 1`. Check both directions on each source and the dedicated destination. Begin a short authorised capture before starting the client.
5. Observe DHCP discovery, offer, request and acknowledgement. Compare the address with `show ip dhcp binding` on the server.
6. Stop capture and remove the lab session with `no monitor session 1`. Verify removal and restore the snapshot.

Both source ports can copy the same frame. A busy destination can drop copies. A duplicate or gap in this capture needs confirmation from another observation point.

### 9.7 Make a repeatable change

**Automation** repeats a defined task. Start with read-only facts. Inventory [the list of managed devices] should include platform, software version, management address and expected role. Keep credentials in a separate approved secret store.

1. Record a small baseline [working measurements] with interface state, routes, neighbours and one application test.
2. Render a proposed configuration [produce the actual commands]. Review the difference, including removals.
3. Apply to one disposable lab device. Keep a recovery console and a tested restore method.
4. Repeat the same checks. A successful tool exit alone cannot establish service health.
5. Run the automation again. An idempotent task [one that leaves an already correct system unchanged] should report no further change.
6. Save the reviewed change and redacted results in version control. Restore the snapshot and verify the original service too.

Continue with [Ansible](../../../05-infrastructure-automation/ansible/docs/00-index.md) and [Windows logging](../../../02-windows/logging/docs/logging.md) to connect device events with the workstation view.

**Check yourself.** A rule counter increased, but there is no record in search. What can you prove? The rule matched. Check whether logging was enabled, then locate the first missing copy in 9.4.

**Read further** · [Time](https://www.rfc-editor.org/rfc/rfc5905.html) · [SSH](https://www.cisco.com/c/en/us/td/docs/routers/ios-xe/security-vpn/security-vpn/m_sec-secure-shell-v2-0.html) · [AAA fallback](https://www.cisco.com/c/en/us/support/docs/security-vpn/terminal-access-controller-access-control-system-tacacs-/200606-aaa-authentication-login-default-local.html) · [SNMP](https://www.cisco.com/c/en/us/support/docs/ip/simple-network-management-protocol-snmp/20370-snmpsecurity-20370.html) · [SNMPv3 user syntax](https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/snmp/configuration/xe-17-x/snmp-xe-17-book.pdf#page=32) · [Syslog](https://www.rfc-editor.org/rfc/rfc5424.html) · [IPFIX](https://www.rfc-editor.org/rfc/rfc7011.html) · [SPAN](https://www.cisco.com/c/en/us/support/docs/switches/catalyst-6500-series-switches/10570-41.html)

[Contents](#contents)

## Part 10 Investigate

### 10.1 Find the first missing piece

Return to the opening question. The browser waits for `http://book.lab.test:8080/`. Another person can ping the gateway. Those observations can both be true.

Write down who tested, which address family they used, the destination name, port, location and UTC time. Record one successful comparison if available. Change one thing at a time.

```mermaid
flowchart TD
    A{"Usable link and address?"} -->|No| B["Check port, VLAN and lease"]
    A -->|Yes| C{"Expected DNS answer?"}
    C -->|No| D["Compare resolver and record"]
    C -->|Yes| E{"Route and next hop work?"}
    E -->|No| F["Check prefix, table and neighbour"]
    E -->|Yes| G{"Request seen at server?"}
    G -->|No| H["Trace forwarding, rules and NAT"]
    G -->|Yes| I{"Reply reaches client?"}
    I -->|No| J["Check listener and reverse path"]
    I -->|Yes| K["Read protocol and application result"]
```

For an IP-only test, skip the name step. For a proxy, repeat the path checks from the proxy toward the server. For a VPN, check both the outer path and the inner route.

### 10.2 Watch the same request from both ends

Use Part 4's `--inspect` mode. Install `tcpdump` [packet capture tool] on the disposable Ubuntu VM if needed. Copy the printed lab assignments into each terminal. Capture only this test. The count and timeout bound each observation.

In a second terminal watch W. In a third terminal repeat the command with `"$A"` instead of `"$W"`. Start both before making the request.

```bash
sudo ip netns exec "$W" timeout 25 tcpdump -ni eth0 -c 12 \
  'host 10.77.10.10 and host 10.77.20.10 and tcp port 8080'
```

In another terminal make one request. Keep the assignment line for this run.

```bash
sudo ip netns exec "$A" dig @10.77.10.1 book.lab.test. A +short
sudo ip netns exec "$A" curl --noproxy '*' --max-time 4 \
  --resolve book.lab.test:8080:10.77.20.10 http://book.lab.test:8080/
```

A shortened successful exchange could begin like this. The client's port will vary.

```text
10.77.10.10.51342 > 10.77.20.10.8080  Flags [S]
10.77.20.10.8080 > 10.77.10.10.51342  Flags [S.]
10.77.10.10.51342 > 10.77.20.10.8080  Flags [.]
```

`S` means SYN. The dot means ACK. The first three packets establish TCP. Only the later application exchange proves the page loaded.

1. Apply the single route removal from 4.3. Restart both observations. Repeat the same request.
2. Look for SYN packets at A and W. Check `sudo ip -n "$W" route get 10.77.10.10`. A missing route explains how a listening service can remain unreachable.
3. If a packet is visible on W's link, the host can still discard it locally. A capture alone does not prove delivery to the program.
4. Restore W's route using 4.3. Verify the lookup, TCP exchange and exact web body. Let both captures finish before closing the lab.

A bounded capture can end early or time out. If no packets appear, confirm the namespace, interface, filter and timing first. No capture files are written by these commands.

### 10.3 Separate similar symptoms

| What changed? | Compare | Evidence that narrows the fault |
|---|---|---|
| A new device has no lease | D and a working device on the same VLAN | Discovery on the access link but absent from the trunk points to local switching |
| A static client works but DHCP clients fail | Address, mask, gateway and resolver | A valid lease can contain the wrong gateway |
| The IP works but the name fails | Normal request and `curl --resolve` with the same hostname | Success with a pinned address narrows the problem to address selection or resolution |
| Only IPv6 fails | A and AAAA records, routes and neighbour entries | Working IPv4 leaves IPv6 router discovery and firewall rules untested |
| The gateway works but the page times out | A, R and W at the same time | A SYN arriving at W moves attention to W and the reply path |
| Only one VLAN fails | Access membership and trunk allowed list at both ends | An interface can stay up after a VLAN disappears from the trunk |
| An old connection fails after takeover | New request, active gateway and firewall state | A new connection can work while the old mapping is missing |
| Small replies pass but large ones stall | Tunnel sizes, error messages and repeated segments | A threshold suggests a size issue. Check for loss before changing MTU |
| The connection opens but HTTP returns 403 | Host header, request path and application identity | A web component returned a decision. Find which one |
| The device logged a change but search is empty | Buffer, collector and indexed copy | The first missing copy identifies where to investigate delivery |

#### Use a short IOS trace only when a counter is insufficient

A **debug trace** records detailed activity while the device is doing work. Output can consume CPU and expose addresses. Start with `show ip route`, `show ip arp`, `show interfaces` and `show logging`.

Use only a quiet disposable router from Part 5. Keep its console open. Run `show debugging` first. If any tracing is already active, leave it alone. Have the stop command ready.

1. Run `debug ip icmp` on the router console.
2. From A send a single `ping -c 1 10.77.10.1` to the router itself.
3. Immediately run `undebug all` on that dedicated lab router. Confirm with `show debugging` even if the ping failed.
4. Look for an echo reply involving the client and gateway. A forwarded packet can follow a different processing path. This trace cannot prove which transit frames crossed a switch.

If no message appears, check console logging and feature support. Use a short capture on the lab cable for the transit packet. See [Cisco ICMP debugging](https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/debug/command/db-i1-cr-book.pdf#page=166).

### 10.4 Write down a result someone else can repeat

| Item | Example from the return-route exercise |
|---|---|
| User impact | New connections from A to W on TCP 8080 timed out |
| Scope | The lab name still returned `10.77.20.10`. Other services were outside the test |
| Last confirmed step | A selected its gateway. W had a listening service |
| Decisive observation | W had no usable route to `10.77.10.10` |
| Single change | Restored W's default route through `10.77.20.1` |
| Proof of recovery | New request returned `network-book-ok` |
| Remaining limit | The request used a supplied address after a separate DNS query. Automatic resolver selection needs its own test |

For a real incident include times, device versions, relevant changes and the rollback result. Keep raw evidence in an access-controlled location. Put only safe excerpts in shared notes.

### 10.5 Check your understanding

Try each question before reading the answer.

| Question | Answer |
|---|---|
| A has `10.77.10.10/24`. Which MAC does it need to reach W? | The MAC for its next hop `10.77.10.1`. W is on another network |
| Which ordinary hosts fit in `10.77.12.0/30`? | `.1` and `.2`. The network is `.0` and broadcast is `.3` |
| A router knows a default route and a matching `/24`. Which wins? | The `/24` in the selected table under ordinary destination routing |
| Can a VLAN tag disappear without an error? | Yes. The switch normally strips the tag on an untagged access port |
| Why can a BGP neighbour be up with zero routes? | The session works independently of export policy, route availability and import policy |
| Does a translation entry prove a page loaded? | No. Check the reply and the application response |
| Why might a login fail despite a working local account? | The central server explicitly rejected the request. Ordinary error fallback did not run |
| What evidence distinguishes a lost event from a wrong search? | Find the original device line and the raw collector copy. Compare device time with receipt time |
| Which test would complete the opening story? | Use the client's normal resolver, request the original URL and verify the expected response |

#### Quick glossary

| Word | Plain meaning | Revisit |
|---|---|---|
| Address | A value used to identify where to deliver something | [Local and network addresses](#part-2-address) |
| Broadcast | A message to every eligible device on a local network | [Local delivery](#part-2-address) |
| Cache | A saved result that can expire | [Name lookup](#part-3-communicate) |
| Frame | A unit sent over one local link | [Layers](#part-1-connect) |
| Gateway | A next router that can take traffic beyond this network | [Paths](#part-2-address) |
| Interface | A physical or virtual connection on a device | [Devices](#part-1-connect) |
| Lease | Time-limited permission to use an address and related settings | [DHCP](#part-3-communicate) |
| Listener | A program waiting for incoming traffic on a local address and port | [Inspect the server](#part-4-build) |
| Neighbour | A device that can be reached directly on a link | [Local delivery](#part-2-address) |
| Packet | Data with addressing information for crossing networks | [Layers](#part-1-connect) |
| Port | A connection on a switch, or a transport number identifying a service | [Protocols](#part-3-communicate) |
| Prefix | A network described by its fixed leading address bits | [Subnet calculations](#part-2-address) |
| Route | A rule for reaching a destination network | [Forwarding](#part-6-route) |
| Session | Stored information about an ongoing exchange | [Firewalls](#part-7-control) |
| Trunk | A link that can carry several virtual LANs | [Switching](#part-5-switch) |
| Tunnel | A logical link carried across an existing path | [Site connections](#part-8-tunnel) |

### 10.6 Use the book again

| Goal | Start here | Stop when you can demonstrate |
|---|---|---|
| Learn networking from zero | [Connect](#part-1-connect), [Address](#part-2-address), [Communicate](#part-3-communicate) | Draw one request and its return path |
| Build a lab | [Build](#part-4-build), [Switch](#part-5-switch), [Route](#part-6-route) | Reproduce one failure and recover with one change |
| Manage a boundary | [Control](#part-7-control), [Tunnel](#part-8-tunnel) | Match the same connection on both sides |
| Investigate an alert | [Operate](#part-9-operate), [Investigate](#part-10-investigate) | Connect a device event to a client result and explain any missing evidence |

The [return-route exercise](https://github.com/ajettesla/infra-handbook/blob/main/03-networking/labs/scripts/path-lab.sh) and [WireGuard exercise](https://github.com/ajettesla/infra-handbook/blob/main/03-networking/labs/scripts/wireguard-lab.sh) run in the repository's automated checks. The Cisco, firewall and GNS3 examples are lab instructions. Verify each on its target platform before relying on it.

[Contents](#contents)
