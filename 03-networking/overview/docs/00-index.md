# Networking from the first cable to a working service

You enter `http://book.lab.test:8080/` on a laptop. The browser waits. A colleague says the network is up. What did they actually test?

A **network** is a group of devices that can exchange information. **Networking** is the work of connecting them, choosing paths and keeping those exchanges working. This book follows one request and its reply. By the end you can point to the first missing piece of evidence.

[One Markdown file on GitHub](https://github.com/ajettesla/infra-handbook/blob/main/03-networking/overview/docs/00-index.md) · [Raw text for offline reading](https://raw.githubusercontent.com/ajettesla/infra-handbook/main/03-networking/overview/docs/00-index.md)

## Contents

| Part | Question | What you will be able to do |
|---|---|---|
| 1 · Connect | Who talks to whom? | Draw the local and remote path |
| 2 · Address | Which devices are neighbours? | Calculate an address range and choose the next stop |
| 3 · Communicate | How does a name become a page? | Follow the address lease, lookup, connection and response |
| 4 · Build | Can I prove this on one computer? | Run a private lab, break its return route and repair it |
| 5 · Switch | Which devices share a local network? | Configure separate networks on a switch and connect them |
| 6 · Route | How does a router choose and replace a path? | Compare static routes, routing protocols and gateway failover |
| 7 · Control | Why can one connection pass while another fails? | Check filtering, address changes and firewall decisions |
| 8 · Tunnel | How do two sites communicate over another network? | Separate reachability, tunnelling and protection |
| 9 · Operate | How do I know what happened? | Collect time, access, traffic and device evidence |
| 10 · Investigate | Where did the request stop? | Diagnose a broken service from both ends |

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

| As the request leaves A | Unit | Information added |
|---|---|---|
| Application [program doing the work] | Message | Which page to request |
| Transport [communication between programs] | TCP segment or UDP datagram | Source and destination service ports |
| Internet Protocol, IP [addressing across networks] | Packet | Source and destination IP addresses |
| Ethernet [common wired link protocol] | Frame | Local sender and next receiver addresses, plus an error check at the end |
| Physical link | Bits carried by signals | Electrical, optical or radio signals |

**TCP** [Transmission Control Protocol] provides an ordered stream of bytes. **UDP** [User Datagram Protocol] carries individual messages. Section 3.3 compares their behaviour.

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
3. **SLAAC** [stateless address autoconfiguration] can let the host form an address from an advertised prefix. DHCPv6 can provide addresses or other settings.
4. The host learns the normal default router from advertisements. An address alone cannot establish a usable route.
5. A link-local next hop needs an interface because the same address can appear on multiple links.

**Check yourself.** A can reach W using IPv4. Does that prove IPv6 works? Each family needs its own usable addresses, routes and policy. Test them separately. Blocking all ICMPv6 can break neighbour discovery and packet sizing.

**Read further** · [ARP](https://www.rfc-editor.org/rfc/rfc826.html) · [Private IPv4](https://www.rfc-editor.org/rfc/rfc1918.html) · [CIDR](https://www.rfc-editor.org/rfc/rfc4632.html) · [Point-to-point /31](https://www.rfc-editor.org/rfc/rfc3021.html) · [IPv6 addressing](https://www.rfc-editor.org/rfc/rfc4291.html) · [Neighbour Discovery](https://www.rfc-editor.org/rfc/rfc4861.html) · [SLAAC](https://www.rfc-editor.org/rfc/rfc4862.html)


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

In the lab, ask the chosen server directly. These commands use installed DNS tools. Wait until Part 4 to run them on the lab network.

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

Use these examples inside your lab. Replace addresses only with systems you administer. The first three commands on each platform are local inspection.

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

A shortened example follows. Match the meaning rather than the spacing.

```text
A   10.77.20.10 via 10.77.10.1 dev eth0 src 10.77.10.10
W   10.77.10.10 via 10.77.20.1 dev eth0 src 10.77.20.10
DNS 10.77.20.10
HTTP network-book-ok
```

A should learn the router's MAC. If you expect W's MAC in A's neighbour table, revisit the route decision. On the switch, A's address belongs to VLAN 10 on pa. W's belongs to VLAN 20 on pw.

### 4.3 Repeat one failure by hand

Only use the labels printed by this running exercise. These route commands target W's private namespace. Keep the first terminal open.

1. Confirm the page loads. Record the two route lookups above.
2. Remove W's default. Repeat the lookup from W. The second command should report no path.

```bash
sudo ip -n "$W" route del default via 10.77.20.1
sudo ip -n "$W" route get 10.77.10.10
```

3. Repeat A's DNS and web tests. The name still resolves. The server lacks a route to the client. Changing the DNS record would leave this fault in place.
4. Restore the saved route and repeat the page request.

```bash
sudo ip -n "$W" route add default via 10.77.20.1
sudo ip -n "$W" route get 10.77.10.10
sudo ip netns exec "$A" curl --noproxy '*' --max-time 4 --resolve book.lab.test:8080:10.77.20.10 http://book.lab.test:8080/
```

5. Close any extra commands running inside the lab. Press Enter in the original terminal. Check `ip netns list`. Only the five names printed by this run should disappear. Package removal is outside the script.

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

