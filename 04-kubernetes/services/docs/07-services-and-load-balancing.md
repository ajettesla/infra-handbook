# Services and Load Balancing

> **Status:** new · **Source:** Google Docs — "K8 guide" (Services, ClusterIP/NodePort/LoadBalancer/ExternalName, kube-proxy iptables/IPVS, Endpoints/NodePort) + repo ajettesla/k8 (`Network/Ingress/webserver-service.yaml`, `Volumes/initial_deployment.yaml` LoadBalancer Service) · **Last tested:** — · **Applies to:** Kubernetes (minikube; cloud/MetalLB notes)
> **Files:** `04-kubernetes/services/config/` (clusterip, nodeport, loadbalancer, externalname, headless, session-affinity), `04-kubernetes/ingress/config/ingress-nginx/03-app.yaml`

## Goal

Understand how Kubernetes load-balances traffic to Pods: why Services exist, how
kube-proxy/CNI programming works, all Service types (ClusterIP, NodePort,
LoadBalancer, ExternalName, Headless), how session affinity and traffic policies
work, and where Ingress/external load balancers fit. By the end you should be able
to pick the right exposure method and debug a broken Service from DNS to Pod.

## Why this matters

Pods are disposable: restarts and rollouts change names and IPs. Clients need a stable
address and a way to spread connections across healthy replicas. Kubernetes gives you
several layers that people constantly confuse:

| Need | Correct tool | Wrong tool people try |
|---|---|---|
| Stable internal address for Pods in the cluster | **ClusterIP Service** | hardcoded Pod IP |
| Direct Pod IPs / stable identity (StatefulSet) | **Headless Service** | ClusterIP round-robin |
| Expose TCP/UDP on every node | **NodePort Service** | `hostPort` on every Pod |
| L4 load balancer with an external IP | **LoadBalancer Service** (cloud/MetalLB) | assuming `LoadBalancer` magically works on bare metal |
| HTTP host/path routing + TLS termination | **Ingress** (L7) | one LoadBalancer Service per path |
| External DNS name alias | **ExternalName Service** | rewriting app config to a raw IP |
| One-off local debugging | `kubectl port-forward` | creating a Service for your laptop |

**Why not just use Pod IPs?** Pod IPs change on every recreate; clients cannot
discover Pods across nodes; readiness is ignored. A Service decouples stable virtual
identity from ephemeral Pod membership.

**What "load balancing" means at L4 vs L7:**

- **L4 (Transport):** TCP/UDP flows are distributed by IP/port. Service types
  ClusterIP/NodePort/LoadBalancer and kube-proxy operate here. They cannot inspect
  HTTP paths or terminate TLS cleanly (except proxy protocol/passthrough).
- **L7 (Application):** HTTP host/path/headers routing, TLS termination, retries,
  rewrite, canary weights — Ingress controllers, Gateway API, HAProxy/NGINX, service
  meshes. See [Ingress, TLS and Gateway API](../../ingress/docs/08-ingress-tls-gateway.md).

## Prerequisites

- A running cluster — see [Installation and cluster lifecycle](../../installation/docs/02-installation-and-cluster-lifecycle.md)
- Basic understanding of DNS, TCP/IP, ports and NAT
- Read [Networking: Pods, CNI, DNS, kube-proxy and NetworkPolicy](../../networking/docs/06-networking.md) first

## Core concepts: What and How

### The Service object

A Service selects Pods by label and publishes a virtual IP (`clusterIP`) and DNS name.
Key fields:

| Field | Meaning |
|---|---|
| `type` | `ClusterIP` (default), `NodePort`, `LoadBalancer`, `ExternalName` |
| `selector` | Label selector matching Pods (ignored for ExternalName / manual Endpoints) |
| `ports[].port` | Port clients use on the Service/ClusterIP or node |
| `ports[].targetPort` | Port the container listens on (name or number; defaults to `port`) |
| `ports[].nodePort` | Static port on every node for NodePort/LoadBalancer (30000–32767 by default) |
| `protocol` | TCP (default), UDP, or SCTP |
| `sessionAffinity` | `None` (default) or `ClientIP` |
| `clusterIP: None` | Headless Service — DNS returns Pod IPs directly |
| `externalName` | DNS CNAME target for ExternalName Services |
| `internalTrafficPolicy` | `Cluster` (default) or `Local` |
| `externalTrafficPolicy` | `Cluster` (default) or `Local` for NodePort/LoadBalancer |
| `publishNotReadyAddresses` | Publish unready Pods too (rare; StatefulSet DNS sometimes) |

**Why is `targetPort` separate from `port`?** The Service port is a stable client-facing
contract (e.g. port 80); the container may listen on 3000/5000/8080. Changing the app
port only changes `targetPort`. A named `targetPort` (e.g. `http`) is better when
changing container ports across deployments.

### How a connection reaches a Pod (data path)

```text
client Pod → DNS resolves my-app → 10.96.0.42 (ClusterIP)
           → node kernel rules (kube-proxy iptables/IPVS/nftables or CNI eBPF)
           → pick one ready Pod from EndpointSlice (10.244.1.17)
           → DNAT + forward → Pod's veth → container port
```

Important details:

1. **DNS is not in the data path** after resolution unless the app re-resolves every
   connection. Clients should resolve the Service DNS name on each connection.
2. **DNAT happens once per connection** in iptables mode; kube-proxy does not proxy
   packets in userspace. IPVS mode picks a backend when the connection starts.
3. **Only Ready Pods** are in EndpointSlices (unless readiness is ignored).
4. **ClusterIP is virtual**: no `eth0` has that address; `ping` may fail while TCP
   works.
5. **kube-proxy watches Services/EndpointSlices** via the API server and updates
   rules on every node. A connection is typically pinned to a backend for its
   lifetime; HTTP keep-alive keeps hitting the same Pod.

### kube-proxy load-balancing modes

| Mode | How it selects a backend | Strengths | Trade-offs |
|---|---|---|---|
| `iptables` | random probability across iptables DNAT rules | mature, simple, no extra kernel modules | O(N) rule chains with many Services/Endpoints; per-connection selection |
| `ipvs` | kernel IPVS scheduler (rr, lc, wrr, sh, etc.) | faster lookups, more algorithms | requires kernel modules; IPVS mode deprecated in recent Kubernetes |
| `nftables` | nftables maps/rules | modern replacement, better scale than iptables | requires newer kernel/tooling |
| CNI eBPF replacement | eBPF maps/programs (Cilium, etc.) | bypasses kube-proxy, high performance, rich policy | CNI-specific complexity |

Load-balancing algorithms available in IPVS (and some CNIs):
- **Round robin (`rr`)** — equal rotation across healthy Pods.
- **Least connections (`lc`)** — prefer the Pod with fewest active connections.
- **Weighted round robin (`wrr`)** — weights via annotations (CNI support varies).
- **Shortest expected delay / locality** — prefer nearby Pods for latency.

`iptables` mode does **not** support these algorithms; it uses random selection per
connection. If you need true algorithm choice, use IPVS/CNI features or an L7 proxy
(Ingress/service mesh).

### Service types in depth

#### ClusterIP (default)

Exposes the Service on a cluster-internal virtual IP. Reachable from Pods and nodes
(usually; node-to-ClusterIP works depending on routing), not from outside the cluster
without extra routing/VPN.

```yaml
apiVersion: v1
kind: Service
metadata:
  name: web-clusterip
spec:
  type: ClusterIP
  selector:
    app: my-app
  ports:
    - name: http
      port: 80
      targetPort: 80
```

Use for: internal microservice-to-microservice traffic, databases, anything behind
Ingress.

#### Headless Service (`clusterIP: None`)

No virtual IP. DNS returns one A/AAAA record per ready Pod (or Pod hostnames). Clients
choose a Pod themselves. Used with StatefulSet stable identities
(`pod-0.my-svc.namespace.svc.cluster.local`), peer discovery (databases, Kafka,
Elasticsearch) and custom client-side load balancing.

**Why not use a headless Service for normal stateless apps?** Clients must implement
discovery/failover themselves; DNS caching and lack of health-aware virtual IP make it
worse for simple HTTP services.

#### NodePort

Allocates a static port on **every** node; `kube-proxy` forwards it to Service backends.
The ClusterIP and DNS name also exist. Default range 30000–32767 (configurable).

- **Why:** simple lab/bare-metal exposure when no external LB exists.
- **Costs:** port range conflicts, firewall rules on every node, exposes node IPs,
  lack of health-aware LB across nodes (connections to a node whose local Pods are
  down may still be forwarded depending on policy).
- `externalTrafficPolicy: Local` preserves client source IP and only forwards to local
  Pods, but can drop traffic on nodes with no local Pods. `Cluster` (default) may SNAT.

#### LoadBalancer

Asks the cluster/cloud provider/MetalLB/kube-vip for an external L4 load balancer
that forwards to NodePort/Service pods.

- In **cloud** (EKS/GKE/AKS), a controller provisions an external LB and binds its IP
  to `status.loadBalancer.ingress`.
- On **bare metal/minikube**, `EXTERNAL-IP` usually stays `<pending>` until you install
  something like **MetalLB** (or run `minikube tunnel`, which gives a LB IP on
  localhost/network).
- **Why not expose every Service as LoadBalancer?** Each one may cost money/consume a
  public IP; use one Ingress controller LoadBalancer for HTTP(S) and ClusterIP for
  internal services.

**Minikube lab:** `minikube tunnel` (separate terminal, needs sudo) makes
`LoadBalancer` Service EXTERNAL-IP reachable. `minikube service <svc> --url` is the
quick NodePort-style shortcut.

#### ExternalName

Returns a DNS CNAME to an external name. No selector, no Endpoints, no proxying, no
load balancing. The client resolves the name and connects directly. Useful for
migrating external services to cluster DNS naming, but TLS/hostname choices and DNS
TTL matter.

#### Services without selectors (manual Endpoints/EndpointSlices)

You can point a Service at external IPs (e.g. an external database) by defining a
Service without selector and a matching EndpointSlice/Endpoints object. Useful for
hybrid setups; you own health and updates.

### Session affinity and traffic policies

- `sessionAffinity: ClientIP` — same client IP goes to same Pod for
  `timeoutSeconds` (default 10800 s). Works only at L4; breaks with NAT/proxies that
  hide client IP.
- `internalTrafficPolicy: Local` — keep in-cluster traffic on the node's local Pods
  (testing/performance, but nodes without local Pods drop traffic).
- `externalTrafficPolicy: Local` — keep external source IP, skip second hop; requires
  external LB health checks / node-local endpoints.
- `topologyKeys`/topology-aware routing historically preferred same-zone endpoints;
  behavior depends on version/feature gates. Mentioned for awareness; use EndpointSlice
  zone hints where supported.

### External load-balancer options on bare metal

| Option | What it does | When to use |
|---|---|---|
| Cloud controller | provisions cloud LB per LoadBalancer Service | managed cloud clusters |
| MetalLB | ARP/NDP or BGP advertises LB IPs from a pool to nodes | bare metal/minikube lab |
| kube-vip | VIP for control plane and Services | HA on-prem clusters |
| HAProxy/Keepalived | external LB forwarding to NodePorts | traditional on-prem edge |
| Ingress controller Service | one LoadBalancer/NodePort in front of many HTTP Services | default for HTTP(S) apps |
| Gateway API | next-generation L4/L7 routing with role separation | new ingress/LB designs |

### Load balancing is not only "round robin across Pods"

A request may pass through several independent layers:

1. **DNS** — returns one ClusterIP (or multiple Pod IPs for headless); no LB by itself.
2. **L4 Service (kube-proxy/CNI/cloud LB)** — per-connection selection across Pods.
3. **Ingress/L7 proxy** — per-request balancing across backends, health checks, retries.
4. **Application/client** — client-side LB, gRPC/HTTP2 multiplexing over one TCP
   connection (a single connection can pin to one Pod; L7 proxy may rebalance better).
5. **CNI/service mesh** — optional L4/L7 policy, mTLS, traffic shifting.

**Why does HTTP keep-alive defeat Pod balancing?** Each TCP connection is pinned to one
backend by L4 rules. With keep-alive, a client opens one connection and sends all
requests to the same Pod. To spread per-request load, use an L7 proxy (Ingress) or
disable long-lived connections/use connection rotation.

## Steps

### 1. Deploy a backend

```bash
kubectl apply -f 04-kubernetes/ingress/config/ingress-nginx/03-app.yaml
kubectl get deploy,svc,pods -l app=my-app
```

(Any Deployment with label `app: my-app` and container port 80 works; `nginx-app`
from [Workloads and controllers](../../workloads/docs/03-workloads-and-controllers.md) is also suitable.)

### 2. Create and test ClusterIP

```bash
kubectl apply -f 04-kubernetes/services/config/clusterip.yaml
kubectl get svc web-clusterip
kubectl get endpointslices -l kubernetes.io/service-name=web-clusterip
kubectl run curl --image=curlimages/curl:8.10.1 --rm -it --restart=Never -- \
  curl -sS http://web-clusterip
```

Expected: EndpointSlice lists ready Pod IPs; `curl` returns nginx's default page.

### 3. Test NodePort and port-forward

```bash
kubectl apply -f 04-kubernetes/services/config/nodeport.yaml
kubectl get svc web-nodeport
minikube service web-nodeport --url
# or: curl http://$(minikube ip):30080
```

NodePort is reachable on any node IP; in Minikube it may need the Docker driver's
network routing. `kubectl port-forward svc/web-clusterip 8080:80` is for debugging
your local machine only — it is not a production exposure method.

### 4. Test LoadBalancer and Minikube tunnel

```bash
kubectl apply -f 04-kubernetes/services/config/loadbalancer.yaml
kubectl get svc web-loadbalancer
# In a separate terminal (requires sudo):
# minikube tunnel
kubectl get svc web-loadbalancer   # EXTERNAL-IP should become an IP, e.g. 10.x/127.0.0.1
```

If `EXTERNAL-IP` stays `<pending>`, no LoadBalancer controller is running. That is
expected on plain Minikube until `minikube tunnel` starts; on bare metal install
MetalLB.

### 5. Test Headless Service and DNS

```bash
kubectl apply -f 04-kubernetes/services/config/headless.yaml
kubectl get svc web-headless          # CLUSTER-IP should be None
kubectl run dnstest --image=busybox:1.28 --rm -it --restart=Never -- \
  nslookup web-headless
```

Expected: DNS returns Pod IPs directly instead of a single ClusterIP. Compare with
`nslookup web-clusterip` (returns ClusterIP). Test `web-clusterip.default.svc.cluster.local`
from another namespace too.

### 6. Test session affinity

```bash
kubectl apply -f 04-kubernetes/services/config/session-affinity.yaml
kubectl get svc web-sticky -o jsonpath='{.spec.sessionAffinity}{"\n"}'
```

`ClientIP` affinity means repeated connections from the same client IP hit the same
backend for the timeout period. Test from a Pod and inspect which Pod logs the
request (nginx access logs) — note that different source Pods have different IPs.

### 7. Test ExternalName DNS

```bash
kubectl apply -f 04-kubernetes/services/config/externalname.yaml
kubectl run dnstest --image=busybox:1.28 --rm -it --restart=Never -- \
  nslookup external-db
```

Expected: CNAME to `db.example.com`; no Endpoints are created. `curl external-db`
fails until the target DNS name exists and resolves.

### 8. See the rules on a node

```bash
# iptables mode example (rule chains are kube-proxy generated)
minikube ssh -- sudo iptables -t nat -L KUBE-SERVICES -n | head -20
# IPVS mode (only if the cluster uses IPVS)
minikube ssh -- sudo ipvsadm -Ln 2>/dev/null | head -20 || true
```

### 9. Clean up

```bash
kubectl delete svc web-clusterip web-nodeport web-loadbalancer web-headless web-sticky external-db 2>/dev/null || true
```

## Skeptical Q&A

**Why is a ClusterIP not enough for external users?**
ClusterIPs are only routable inside the cluster network. Even though nodes can often
reach ClusterIPs, external clients cannot. Use NodePort/LoadBalancer/Ingress as the
edge.

**Why does `LoadBalancer` stay `<pending>` on Minikube/bare metal?**
`LoadBalancer` is a request to a cloud/provider controller. Without one, nobody
assigns an external IP. Run `minikube tunnel` on Minikube or install MetalLB/kube-vip
on bare metal.

**Why does kube-proxy use random selection instead of round robin?**
iptables mode picks a random endpoint per connection to keep the data plane in the
kernel without per-connection state. That is statistically balanced over many
connections but not deterministic; IPVS/CNI modes support real algorithms. Round-robin
per-request isn't possible at L4 anyway without a proxy.

**Why does my application see client IPs as the node IP?**
With `externalTrafficPolicy: Cluster`, traffic from a NodePort/LoadBalancer may be
SNATed as it crosses to the destination node. Use `Local` to preserve source IP (and
accept that only nodes with local Pods receive traffic), or use PROXY protocol/L7
proxy. Cloud LBs often preserve or forward client IP via their own mechanisms.

**Why do all requests from a browser go to the same Pod?**
HTTP keep-alive reuses one TCP connection; L4 DNAT pins a connection to one Pod. An L7
Ingress/proxy can rebalance per HTTP request (and can close/limit idle connections).

**Why not create one LoadBalancer Service per microservice?**
Each may get its own external IP/cost and bypass L7 features (host/path routing, TLS,
retries). Prefer one Ingress/Gateway entry point and ClusterIPs for internal services.

**Why use a Headless Service instead of ClusterIP for a database?**
Databases need stable per-instance identities, direct peer connections and often
client-side leader routing. A headless Service returns individual Pod IPs/DNS names;
StatefulSets add stable names and PVCs per replica.

**Why does NodePort work on a node where the Pod is not running?**
By default kube-proxy forwards NodePort traffic to any ready Pod in the cluster
(adding a hop / possible SNAT). `externalTrafficPolicy: Local` changes that to only
local Pods — useful for preserving source IP, but requires LB health checks or
external awareness.

**Why does my Service have Endpoints but connections still fail?**
Endpoints may be ready but `targetPort` wrong, app listening only on 127.0.0.1 inside
the container, NetworkPolicy blocking, or a readiness probe that passes before the app
actually serves traffic. Check from another Pod with `curl`/`nc` to the Pod IP and
port.

**Is IPVS still the recommended mode?**
Kubernetes has deprecated IPVS mode in recent releases in favour of nftables/iptables
or CNI data planes. Use it only when your version/platform still supports it and you
need its features; otherwise consider Cilium or nftables-based setups.

**What is the difference between kube-proxy and an Ingress controller?**
kube-proxy implements L4 Service VIP/NAT rules (ClusterIP/NodePort). An Ingress
controller is an L7 reverse proxy Deployment that watches Ingress objects and proxies
HTTP(S) to Services; it needs a Service/LoadBalancer to receive external traffic.

## Verify

```bash
kubectl get svc
kubectl get endpointslices
kubectl get pods -o wide
kubectl run curl --image=curlimages/curl:8.10.1 --rm -it --restart=Never -- \
  curl -sS -o /dev/null -w '%{http_code}\n' http://web-clusterip
```

Expected: the Service has a ClusterIP (unless headless), EndpointSlices list ready Pod
IPs, and HTTP returns 200 through the Service.

## Troubleshooting

| Symptom | Likely cause | Diagnose | Fix |
|---|---|---|---|
| Service has no endpoints | selector/label mismatch, Pods not Ready | `kubectl get endpoints <svc>`, `kubectl get pods --show-labels` | Fix selector or readiness probe |
| DNS resolves but connection refused | wrong `targetPort` or app bound to 127.0.0.1 | `kubectl exec` into Pod, `ss -lntp`; compare `targetPort`/`containerPort` | Fix port or app bind address |
| Connection times out | NetworkPolicy, firewall, wrong NodePort IP | `kubectl get networkpolicy`, test Pod-to-Pod IP directly | Allow traffic / fix routing |
| `LoadBalancer` EXTERNAL-IP pending | no LB controller | `kubectl get svc -o wide`, `kubectl get pods -A` | Start `minikube tunnel` or install MetalLB |
| NodePort unreachable | firewall/driver routing, wrong node IP | `minikube service --url`, `curl <node>:<port>` | Use reachable node IP/port; check firewall |
| Headless DNS returns nothing | Pods not Ready and `publishNotReadyAddresses` false | `kubectl get endpointslice <svc>`, Pod readiness | Fix readiness / set publishNotReadyAddresses if required |
| ExternalName does not connect | target DNS doesn't resolve or TLS host mismatch | `nslookup`, `curl -v` | Fix DNS name/TLS SAN |
| Traffic all to one Pod | keep-alive/one client connection, sessionAffinity | `kubectl logs` on each Pod, test new connections | L7 Ingress or connection rotation |

## Check yourself

1. Which Service type creates a virtual IP reachable only inside the cluster? — **ClusterIP**.
2. Which Service type asks a cloud/MetalLB controller for an external IP? — **LoadBalancer**.
3. What does `clusterIP: None` mean? — **Headless Service**; DNS returns Pod IPs.
4. Which Service type is only a DNS CNAME and has no Endpoints? — **ExternalName**.
5. Why doesn't a ClusterIP answer pings? — it is a virtual address only in packet rules.
6. What happens to traffic when a Pod's readiness probe fails? — it is removed from EndpointSlices and receives no new Service traffic.
7. Which Service field separates client port from container port? — `port` vs `targetPort`.
8. What does `externalTrafficPolicy: Local` do? — forwards only to node-local Pods and preserves client source IP.

## References

- Official docs: [Service](https://kubernetes.io/docs/concepts/services-networking/service/)
- Official docs: [Virtual IPs and service proxies](https://kubernetes.io/docs/reference/networking/virtual-ips/)
- Official docs: [EndpointSlices](https://kubernetes.io/docs/concepts/services-networking/endpoint-slices/)
- Official docs: [DNS for Services and Pods](https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/)
- Official docs: [Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress/)
- Official docs: [Gateway API](https://gateway-api.sigs.k8s.io/)
- MetalLB: [Concepts](https://metallb.universe.tf/concepts/)
- Related guide: [Networking core](../../networking/docs/06-networking.md) · [Ingress, TLS and Gateway API](../../ingress/docs/08-ingress-tls-gateway.md) · [Workloads and controllers](../../workloads/docs/03-workloads-and-controllers.md)
