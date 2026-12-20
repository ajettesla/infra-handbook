# Networking: Pods, CNI, DNS, kube-proxy and NetworkPolicy

> **Status:** imported + split/expanded · **Source:** Google Docs — "K8 guide" (network namespaces, bridge/veth, Pods and networking, Services, CNI, CoreDNS, kube-proxy iptables/IPVS, Endpoints, NodePort, NetworkPolicies) + repo ajettesla/k8 (`Network/NetworkPolicies/policy1.yaml`) · **Last tested:** — · **Applies to:** Kubernetes (minikube)
> **Files:** `04-kubernetes/networking/config/network-policy.yaml`, `04-kubernetes/networking/config/network-policy-deny-all.yaml`, `04-kubernetes/networking/config/network-policy-allow-dns.yaml`

## Goal

Practice the [Linux namespace](../../../01-linux/networking/docs/05-namespaces.md) and [software bridge](../../../01-linux/networking/docs/06-bridges.md) exercises before tracing a Pod connection.

Understand how packets move between Pods: the Linux primitives (namespaces, bridges,
veth pairs) that Pod networking is built from, then the Kubernetes layer — Pod IPs,
Services, CNI, CoreDNS, kube-proxy, Endpoints/EndpointSlices and NetworkPolicies.
Service types, load-balancing algorithms and Ingress build on this guide and are
covered in [Services and load balancing](../../services/docs/07-services-and-load-balancing.md) and
[Ingress, TLS and Gateway API](../../ingress/docs/08-ingress-tls-gateway.md).

## Why this matters

Most "Kubernetes is broken" incidents are actually networking misunderstandings:

- A Pod has an IP but another Pod cannot reach it — CNI, NetworkPolicy or namespace.
- A Service resolves in DNS but connections are refused — selector mismatch, no ready
  endpoints, or wrong `targetPort`.
- `ping` to a ClusterIP fails while `curl` works — ClusterIP is a virtual IP, not a
  real interface address.
- Traffic works after you delete a NetworkPolicy — policy selects Pods, and once
  selected, unspecified directions default to deny.
- DNS fails only in some namespaces — CoreDNS, `ndots`/search domains or egress
  NetworkPolicies blocking port 53.

**Why not just Docker bridge networking?** Docker creates a bridge per host and NATs
containers out. A cluster spans many nodes, so Pods need a flat, routable network
across nodes (the CNI contract), plus stable virtual Service IPs and policy control.
Kubernetes delegates the data plane to a CNI plugin and programs Service rules through
kube-proxy (or a CNI that replaces it).

## Prerequisites

- A running cluster — see [Installation and cluster lifecycle](../../installation/docs/02-installation-and-cluster-lifecycle.md)
- `sudo` on a Linux host for the network-namespace lab (do this on a lab VM, not on
  anything you care about)
- Basic networking knowledge: switches, routers, IP addressing, subnets
- Docker installed if you want to run the container-namespace part of the lab

## Core concepts: What and How

### The Kubernetes network model

Kubernetes defines three requirements for Pod networking:

1. Every Pod gets its own IP address.
2. Pods on any node can reach Pods on any node without NAT.
3. Containers inside a Pod share one network namespace and reach each other on
   `localhost`; node agents (kubelet, CNI, kube-proxy) can reach Pods too.

The **Pod network CIDR** (e.g. `10.244.0.0/16` in many setups) is separate from the
**Service CIDR** (e.g. `10.96.0.0/12`). Service IPs are virtual; Pod IPs are real
addresses configured inside each Pod's network namespace by the CNI plugin.

### Linux building blocks

- A **network namespace** is a virtual computer from a networking point of view —
  its own interfaces, addresses, routes and firewall rules.
- A **bridge** is a software switch.
- A **veth pair** is a virtual Ethernet cable with two ends: one end can be plugged
  into a computer (namespace), the other into a switch (bridge).

### Services in one paragraph

A Service selects Pods by label and gives them a stable virtual IP and DNS name. Each
node's kube-proxy watches Services and Endpoints, then programs DNAT/IPVS rules so
traffic to the virtual IP is forwarded to one ready Pod IP. The detailed Service
types (ClusterIP, NodePort, LoadBalancer, ExternalName, Headless), load-balancing
modes and session affinity are in [Services and load balancing](../../services/docs/07-services-and-load-balancing.md).

### CNI: Container Network Interface

Kubernetes does not implement Pod networking itself. The kubelet calls a **CNI
plugin** whenever a Pod sandbox is created or deleted. The plugin:

1. creates the Pod's network namespace / veth pair,
2. assigns an IP from the Pod CIDR,
3. programs routes or overlay tunnels so Pods across nodes can communicate,
4. optionally enforces NetworkPolicies (if the plugin supports it).

Common CNIs:

| CNI | Model | NetworkPolicy | Notes |
|---|---|---|---|
| Calico | BGP routing or IPIP/VXLAN overlay | Yes | common in production, rich policy |
| Cilium | eBPF data plane, optional kube-proxy replacement | Yes (extended) | high performance, L7 policy, observability |
| Flannel | VXLAN overlay | No by default | simple; pair with another policy engine |
| Weave Net | Overlay mesh | Yes | legacy/simpler |
| kindnet / Minikube default | simple bridge/overlay | varies | good for labs |

**Why so many CNIs?** They trade off simplicity, routing model, performance, policy
features and observability. Kubernetes only standardizes the CNI interface, not the
data plane.

### CoreDNS

CoreDNS is a Deployment in `kube-system` behind the `kube-dns` Service. It answers
cluster DNS names by watching Services and EndpointSlices:

- `my-svc` → Service in same namespace
- `my-svc.default` → Service in namespace `default`
- `my-svc.default.svc` → short form
- `my-svc.default.svc.cluster.local` → FQDN
- Headless Service (`clusterIP: None`) → returns individual Pod IPs (see 07)
- External names are forwarded to the node/upstream resolvers (configurable in CoreDNS Corefile)

Pod `/etc/resolv.conf` uses the cluster DNS nameserver (`kube-dns` ClusterIP), a
default search path (`<namespace>.svc.cluster.local svc.cluster.local cluster.local`)
and `ndots:5`, which is why a name with 5+ dots may be tried as an absolute name
first. External names need trailing dot or enough dots to skip search domains.

### kube-proxy

kube-proxy runs on each node (often as a DaemonSet) and implements the Service data
plane without a userspace proxy:

| Mode | Mechanism | How it balances | Weak point |
|---|---|---|---|
| `iptables` | DNAT rules in kernel netfilter chains | random selection among endpoints per connection | many rules = slower sync/performance |
| `ipvs` (historically) | kernel IPVS virtual servers + real servers | round robin, least connections, weighted, locality etc. | needs kernel modules; IPVS mode deprecated in newer Kubernetes releases |
| `nftables` | nftables rules | random/stateless DNAT | newer replacement for iptables mode |

Modern clusters may run a CNI in **kube-proxy replacement** mode (e.g. Cilium eBPF)
to avoid kube-proxy altogether. Check your cluster:

```bash
kubectl get configmap kube-proxy -n kube-system -o yaml | grep mode
kubectl logs -n kube-system -l k8s-app=kube-proxy | grep -i "Using.*Proxier" || true
```

### Endpoints and EndpointSlices

The **Endpoint** / **EndpointSlice** controller watches Services and Pods. A Service
with a selector gets EndpointSlices containing every matching Pod IP that is in
`Ready` condition (unless `publishNotReadyAddresses: true`). kube-proxy and Ingress
controllers consume these objects.

**Why not send traffic directly to Pod IPs?** Pods are replaced with new IPs. A
Service's ClusterIP and DNS name stay stable while the EndpointSlice membership
changes. Readiness gating is why a crash-looping Pod is removed from traffic.

### NetworkPolicy

NetworkPolicy is a namespaced firewall for Pods. By default all Pods can talk to all
Pods. When a policy selects a Pod for a direction (`Ingress` or `Egress`), only the
listed traffic is allowed in that direction. Policies are additive (there is no
"deny" rule priority); what is not allowed by any policy is denied.

Important consequences:

- Policies are **not stateful** in the way security groups are: you must allow both
  return/related traffic as needed, and allow DNS egress if you default-deny egress.
- Enforcement depends on the CNI. Minikube's default CNI may or may not enforce
  policies; check with a test curl, and use Calico/Cilium on a real cluster.
- A policy only applies within its namespace; use `namespaceSelector` to allow
  traffic from other namespaces (matched by namespace labels such as
  `kubernetes.io/metadata.name`).
- Empty `podSelector: {}` selects every Pod in the namespace (used for default-deny).

## Steps

### 1. The primitives: namespace, bridge, veth

Build it by hand: two namespaces (`blue` and `red`) connected through a bridge.

```bash
# 1. Two network namespaces
sudo ip netns add blue
sudo ip netns add red

# 2. A software switch
sudo ip link add switch1 type bridge
sudo ip link set switch1 up          # the bridge itself must be up to forward

# 3. Two veth pairs (each pair is one cable)
sudo ip link add blueveth type veth peer name switch1-blue
sudo ip link add redveth  type veth peer name switch1-red

# 4. Plug one end of each cable into its namespace
sudo ip link set blueveth netns blue
sudo ip link set redveth  netns red

# 5. Plug the other end into the switch
sudo ip link set switch1-blue master switch1
sudo ip link set switch1-red  master switch1

# 6. Bring the switch ports up
sudo ip link set switch1-blue up
sudo ip link set switch1-red  up

# 7. Give each namespace an address and bring its interface up
sudo ip netns exec blue ip addr add 192.168.1.1/24 dev blueveth
sudo ip netns exec blue ip link set blueveth up
sudo ip netns exec red  ip addr add 192.168.1.2/24 dev redveth
sudo ip netns exec red  ip link set redveth  up

# 8. Check connectivity
sudo ip netns exec blue ping 192.168.1.2
```

Both addresses are in `192.168.1.0/24`, so the namespaces have a directly connected
route to each other through the bridge. For anything else you add routing
information with `ip route`:

```bash
sudo ip netns exec blue ip route add 10.0.0.0/24 via 192.168.1.254
sudo ip netns exec blue ip route
```

Inspect what you built:

```bash
sudo ip netns list
sudo ip -n blue addr
sudo ip -n blue link
bridge link show
```

### 2. Put a container into a namespace

A running container already has a network namespace, at `/proc/<PID>/ns/net`. You can
reach into it with `nsenter` and move interfaces around, which is what the CNI
plumbing automates.

```bash
# Start a container and capture its PID
docker run -dit --name mycontainer --network none alpine sh
PID=$(docker inspect -f '{{.State.Pid}}' mycontainer)

# List the interfaces inside the container's network namespace
INTERFACE=$(sudo nsenter -t "$PID" -n ip link | grep -oP '^\d+: \K\w+')
echo "Container Interface: $INTERFACE"

# Move that interface into the blue namespace
sudo ip link set "$INTERFACE" netns blue

# Look at the container's addresses
docker exec -it mycontainer ip addr
```

> **Note:** with `--network none` the container has only the loopback interface
> (`lo`), so there is no veth/`eth0` to move. Start it on the default bridge network
> instead if you want a real interface to relocate. Moving `lo` out of the container
> will simply break its loopback.

### 3. Pods and networking

Pods are the smallest deployable units, and they must communicate with each other,
both on the same node and across nodes.

- **Pod IP** — each Pod gets its own unique IP. Containers inside the same Pod talk
  to each other over `localhost`, and other Pods reach it on that Pod IP.
- **Pod-to-Pod** — Kubernetes uses a **flat network model**: every Pod can talk to
  every other Pod in the cluster, regardless of which node it runs on.
- **Localhost inside a Pod** — containers in the same Pod share the network namespace,
  so they must not bind the same port.
- **Pod network namespace** — the pause/sandbox container owns it; app containers
  join it.

### 4. Discover the CNI

What you did by hand in step 1 is what the CNI plugin does automatically. Find out
which plugin a node is using:

```bash
# The active CNI configuration
ls /etc/cni/net.d/
cat /etc/cni/net.d/*.conflist

# The installed CNI binaries
ls /opt/cni/bin/
```

On Minikube, run those inside the node:

```bash
minikube ssh -- ls /etc/cni/net.d/
minikube ssh -- ls /opt/cni/bin/
```

### 5. DNS (CoreDNS)

CoreDNS provides DNS inside the cluster, so Pods and Services can find each other by
name.

- **Service discovery** — a Pod resolving another Service queries DNS for
  `myservice.mynamespace.svc.cluster.local` (or just `myservice` within the same
  namespace).
- **DNS resolution** — the cluster DNS server resolves internal Service names to
  their ClusterIPs. External names are forwarded upstream (and can be customised).

```bash
kubectl get pods -n kube-system -l k8s-app=kube-dns
kubectl get configmap coredns -n kube-system -o yaml
kubectl get svc -n kube-system kube-dns
```

Test from a Pod:

```bash
kubectl run dnstest --image=busybox:1.28 --rm -it --restart=Never -- \
  nslookup my-app.default.svc.cluster.local
```

### 6. kube-proxy: iptables vs IPVS (lab)

kube-proxy watches Services and Endpoints through the API server and programs rules
so traffic to a ClusterIP is redirected to a backend Pod IP.

`iptables` mode writes DNAT rules on every node. IPVS uses the kernel's IP Virtual
Server load balancer with selectable scheduling algorithms (round robin, least
connections, weighted, locality-based). Historically IPVS scaled better with many
Services, but IPVS mode has been deprecated in recent Kubernetes releases in favour
of nftables/iptables or CNI data planes. For a lab, inspect rules:

```bash
# Minikube node
minikube ssh -- sudo iptables-save | grep -i KUBE-SERVICES | head
minikube ssh -- sudo ipvsadm -Ln 2>/dev/null || true
```

### 7. Endpoints and the packet path

Why do we need Endpoints at all? Because CNI IPs belong to **Pods**, not to the
cluster. The ClusterIP is a virtual address. When a controller deletes a Pod and a new
one appears, the new Pod gets a new IP — so the ClusterIP forwarding has to be
updated. That tracking is what Endpoints do.

Endpoints matter because they:

- **Service discovery** — when a Service is created, an Endpoint object is created
  automatically to track the Pods matching the Service selector
- **Traffic routing** — they let kube-proxy route to the right Pods even as Pods are
  created and deleted
- **Pod-IP association** — they maintain the mapping between Pod IPs and the Service
- **Health** — only *ready* Pods appear, so traffic is not sent to unhealthy Pods

```bash
kubectl get endpoints
kubectl get endpointslices
kubectl get endpoints my-app -o yaml
```

What happens when a client connects to a Service:

1. **DNS resolution** — the Service name is resolved to the ClusterIP (if needed).
2. **Traffic interception** — kube-proxy's rules intercept traffic to the ClusterIP.
3. **Pod IP selection** — the iptables/IPVS rules pick a backend Pod IP from the
   Endpoints.
4. **Forwarding to the Pod** — the request is sent to a Pod IP assigned by the CNI
   plugin (for example `10.244.x.x`).
5. **Traffic handling** — the containerized application in the Pod processes the
   request.

### 8. Network policies

If you know security groups from a cloud provider, NetworkPolicies will feel familiar:
they control the flow of traffic, in two directions — **Ingress** (incoming) and
**Egress** (outgoing).

Key concepts:

- **Pod selector** — a label-based selector defining which Pods the policy applies
  to. It can select by label or namespace. If no pod selector is defined, the policy
  applies to all Pods in the namespace.
- **Ingress and egress rules** — what is allowed to enter, and what is allowed to
  leave, the selected Pods.
- **Deny by default** — by default Kubernetes allows all Pod-to-Pod communication.
  Once a policy selects a Pod, only the traffic defined in the policy is allowed and
  everything else is blocked.
- **The NetworkPolicy resource** — where the rules live.
- **CNI support** — NetworkPolicies require a CNI plugin that implements them.
  Calico, Weave and Cilium do; some simple plugins do not.

Example policy (same as `04-kubernetes/networking/config/network-policy.yaml`):

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: example-network-policy
spec:
  podSelector:
    matchLabels:
      app: my-app          # applies to pods labelled app=my-app

  policyTypes:
  - Ingress
  - Egress

  # Ingress rules (incoming traffic)
  ingress:
  - from:
    - podSelector:
        matchLabels:
          role: frontend          # allow pods labelled role=frontend
    - namespaceSelector:
        matchLabels:
          name: trusted-namespace # allow pods in namespace trusted-namespace
    - ipBlock:
        cidr: 192.168.0.0/24      # allow a specific range
        except:
        - 192.168.0.5/32          # except this address

  # Egress rules (outgoing traffic)
  egress:
  - to:
    - podSelector:
        matchLabels:
          role: backend           # allow pods labelled role=backend
    - namespaceSelector:
        matchLabels:
          name: other-namespace   # allow pods in namespace other-namespace
    - ipBlock:
        cidr: 10.0.0.0/16         # allow a specific range
        except:
        - 10.0.1.0/24             # except this range
```

Because the policy lists both `Ingress` and `Egress` in `policyTypes`, both directions
become default-deny for the selected Pods — only what is listed is allowed.

```bash
kubectl apply -f 04-kubernetes/networking/config/network-policy.yaml
kubectl get networkpolicy
kubectl describe networkpolicy example-network-policy
```

**Default-deny lab** (apply after deploying `my-app` from guide 07 or
`03-workloads-and-controllers`):

```bash
kubectl apply -f 04-kubernetes/networking/config/network-policy-deny-all.yaml
kubectl apply -f 04-kubernetes/networking/config/network-policy-allow-dns.yaml
# Test: DNS still resolves, but new incoming connections are blocked unless allowed
kubectl run nettest --image=busybox:1.28 --rm -it --restart=Never -- \
  sh -c 'nslookup kubernetes.default; wget -T 2 -qO- http://my-app || echo blocked'
kubectl delete networkpolicy default-deny-all allow-dns-egress
```

If `wget` still succeeds after default-deny on Minikube, your CNI is probably not
enforcing NetworkPolicies (common with some lab setups). That is a CNI property, not a
YAML error.

## Skeptical Q&A

**Why do Pods need one IP each instead of sharing the node IP with random ports?**
Every Pod can listen on standard ports (80, 5432) without collisions; the network
identity is the Pod, not the host port. This makes scheduling, service discovery and
failover simpler — any Pod can move to any node without port conflicts.

**Why is a Service ClusterIP not pingable?**
ClusterIP exists only in kube-proxy/CNI rules; no interface owns that address. ICMP
may be dropped or unhandled while TCP/UDP DNAT works. Test with `curl`/`wget`/`nc`,
never `ping`, when verifying a Service.

**Why does a Service sometimes have no Endpoints even though Pods are Running?**
The Service selector does not match Pod labels, the Pods are not Ready (readiness
probe failing), or they are in another namespace. Check
`kubectl get endpoints <svc> -o yaml` and `kubectl get pods --show-labels`.

**Why does DNS work for `my-svc` in the same namespace but not across namespaces?**
Short names resolve only inside the same namespace. Use `my-svc.<namespace>` or the
FQDN `my-svc.<namespace>.svc.cluster.local`. Cross-namespace NetworkPolicies may also
block port 53 if egress is default-denied.

**Why do I need to allow DNS egress when default-deny is enabled?**
DNS resolution happens over UDP/TCP port 53 to CoreDNS. If egress is denied and no
policy allows port 53 to the DNS pods/namespace, every name lookup times out, which
looks like a broken cluster but is a policy gap.

**Why do NetworkPolicies sometimes have no effect?**
They are enforced by the CNI, not by the API server. On a CNI without policy support
(or an unsupported Minikube setup), objects are accepted but not enforced. Verify the
CNI and run a connectivity test from a Pod.

**Why not use `hostNetwork: true` everywhere to avoid CNI problems?**
Host networking shares the node's network stack: port collisions, no Pod IP
isolation, weaker policy boundaries and scheduling constraints. It is useful for some
node agents (CNI/kube-proxy), not application Pods.

**Why does kube-proxy need EndpointSlices instead of reading Pods directly?**
Endpoints decouple Service selectors from Pod health and provide a stable, aggregated
object for data-plane programming. EndpointSlices scale better by splitting large
endpoint sets into chunks and add topology/readiness metadata.

**Why would a cluster use a kube-proxy replacement like Cilium?**
eBPF can implement Service load balancing directly in the kernel datapath, avoiding
iptables/IPVS rule chains, enabling faster updates and richer L3/L7 policy and
observability. Trade-off: more complexity and CNI-specific behavior.

## Verify

```bash
# Pods have IPs and can be inspected
kubectl get pods -o wide

# Services have ClusterIPs, and backends are registered
kubectl get services
kubectl get endpoints
kubectl get endpointslices

# In-cluster DNS resolves the Service name
kubectl run dnstest --image=busybox:1.28 --rm -it --restart=Never -- \
  nslookup my-app

# NetworkPolicies are accepted
kubectl get networkpolicy
```

Expected result: `nslookup` returns the Service's ClusterIP, `kubectl get endpoints`
lists one or more ready Pod IPs, and test traffic from a Pod reaches the Service on
the expected port.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Pods get no IP / stay `ContainerCreating` | CNI plugin not installed or not ready | Check `/etc/cni/net.d/`, `kubectl get pods -n kube-system` |
| Pod-to-Pod ping fails across nodes | CNI routing/overlay issue or NetworkPolicy | Test same-node vs cross-node; inspect CNI pods/logs and policies |
| `nslookup` fails inside a Pod | CoreDNS Pods unhealthy, wrong `/etc/resolv.conf`, or egress policy blocks 53 | `kubectl get pods -n kube-system -l k8s-app=kube-dns`, `kubectl logs -n kube-system <coredns-pod>` |
| DNS works locally but not cross-namespace | Short name only resolves in same namespace | Use `svc.namespace` or FQDN |
| Service resolves but connection refused | No ready endpoints, or wrong `targetPort` | `kubectl get endpoints <svc>`, compare with `containerPort` |
| ClusterIP ping fails but `curl` works | ClusterIP is virtual, not an interface address | Test with `curl`/`wget`/`nc` |
| NetworkPolicy blocks traffic unexpectedly | Policy selects Pod and denies by default | `kubectl get networkpolicy -o yaml`, add missing ingress/egress or delete policy |
| NetworkPolicy seems ignored | CNI does not implement policy | Check CNI; test enforcement with a known deny policy |
| Service has `<none>` endpoints | Label mismatch or Pods not Ready | Compare Service selector with Pod labels; check readiness |

## Check yourself

1. Which object holds the current ready Pod IPs behind a Service? — **EndpointSlice** (and legacy Endpoints).
2. What does `clusterIP: None` create? — a **Headless Service** whose DNS returns Pod IPs directly.
3. Which component on each node programs Service DNAT/IPVS rules? — **kube-proxy** (or a CNI replacement).
4. Why does a ClusterIP not respond to `ping`? — it is a virtual IP translated by rules, not assigned to an interface.
5. What does a default-deny NetworkPolicy need added for DNS to work? — egress/ingress allowing **port 53** to CoreDNS.
6. What ensures failed Pods do not receive Service traffic? — **readiness probes** and EndpointSlice readiness filtering.
7. In which namespace does CoreDNS usually run? — **kube-system**.

## References

- Official docs: [Cluster networking](https://kubernetes.io/docs/concepts/cluster-administration/networking/)
- Official docs: [Services, load balancing and networking](https://kubernetes.io/docs/concepts/services-networking/)
- Official docs: [Network Policies](https://kubernetes.io/docs/concepts/services-networking/network-policies/)
- Official docs: [DNS for Services and Pods](https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/)
- Official docs: [Virtual IPs and service proxies](https://kubernetes.io/docs/reference/networking/virtual-ips/)
- Official docs: [kube-proxy](https://kubernetes.io/docs/reference/command-line-tools-reference/kube-proxy/)
- Related guide: [Services and load balancing](../../services/docs/07-services-and-load-balancing.md) · [Ingress, TLS and Gateway API](../../ingress/docs/08-ingress-tls-gateway.md) · [Workloads and controllers](../../workloads/docs/03-workloads-and-controllers.md)
