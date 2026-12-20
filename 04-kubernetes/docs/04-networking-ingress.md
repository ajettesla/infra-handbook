# Networking and Ingress

> **Status:** imported · **Source:** Google Docs — "K8 guide" · **Last tested:** — · **Applies to:** Kubernetes (minikube)
> **Files:** `04-kubernetes/configs/networking/` (NetworkPolicy, Ingress controller/RBAC, Ingress)

## Goal

Understand how packets get from a client to a container: the Linux primitives
(namespaces, bridges, veth pairs) that Pod networking is built from, then Services,
CNI, CoreDNS, kube-proxy, NetworkPolicies and finally an Ingress controller.

## Prerequisites

- A running cluster — see [Installation with Minikube](02-installation-minikube.md)
- `sudo` on a Linux host for the network-namespace lab (do this on a lab VM, not on
  anything you care about)
- Basic networking knowledge: switches, routers, IP addressing, subnets
- Docker installed if you want to run the container-namespace part of the lab

## Steps

### 1. The primitives: namespace, bridge, veth

To understand Kubernetes networking it helps to first see how Docker builds
networks, because the kubelet relies on container runtimes (containerd, Docker, …)
to set up Pod networking. Everything below is standard Linux networking that those
tools drive for you.

- A **network namespace** is a virtual computer from a networking point of view —
  its own interfaces, addresses, routes and firewall rules.
- A **bridge** is a software switch.
- A **veth pair** is a virtual Ethernet cable with two ends: one end can be plugged
  into a computer (namespace), the other into a switch (bridge).

Let's build one by hand: two namespaces (`blue` and `red`) connected through a bridge.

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
reach into it with `nsenter` and move interfaces around, which is exactly the kind of
plumbing a CNI plugin does for you.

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

### 4. Services

A Service gives a stable network endpoint for a set of Pods, hiding the Pod IPs that
come and go.

| Type | What it does |
|---|---|
| `ClusterIP` | Default. Exposes the Service on a cluster-internal virtual IP — reachable only from inside the cluster |
| `NodePort` | Also exposes the Service on a static port on **every** node's IP, so external clients can reach it |
| `LoadBalancer` | Asks an external load balancer (cloud provider) to expose the Service |
| `ExternalName` | Maps the Service to a DNS name outside the cluster |

A Service automatically gets an internal DNS name and a virtual IP for the Pods it
exposes, so clients use the Service name instead of an IP.

```bash
kubectl get services
kubectl describe service nginx-app-service
```

### 5. CNI (Container Network Interface)

Kubernetes delegates Pod networking to CNI plugins. The plugin sets up each Pod's
network namespace, assigns the Pod IP, and programs the routes so Pods can reach each
other across nodes.

- **CNI plugins** — Calico, Weave, Flannel, Cilium, and others. Each has its own
  implementation; Kubernetes just calls the plugin.
- **Network namespace** — each Pod gets its own, which is why each Pod has its own IP
  and network stack.

Everything you did by hand in step 1 is what these plugins do automatically.

Find out which plugin a node is using:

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

### 6. DNS (CoreDNS)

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
```

### 7. kube-proxy: iptables vs IPVS

kube-proxy maintains the network rules on each node that make Pod-to-Service traffic
work.

- It watches Services and Endpoints through the API server.
- It programs rules so traffic to a ClusterIP is redirected to a backend Pod IP.
- It implements this with **iptables** or **IPVS** (or, historically, userspace mode).

#### iptables

`iptables` is a user-space utility that configures the Linux kernel's firewall. Rules
match packets on conditions such as IP address, port or protocol, and take an action
(accept, reject, redirect…).

In Kubernetes, kube-proxy uses iptables to manage traffic routing for ClusterIP
Services: it writes rules on every node that DNAT traffic for a Service IP to one of
the Pod IPs behind it.

#### IPVS

IPVS (IP Virtual Server) is a kernel-level load balancer. When traffic arrives at a
node for a ClusterIP, IPVS routes it to a backend Pod — the same job as iptables, but
with a real load-balancing layer in front of it.

IPVS supports several load-balancing algorithms:

- **Round robin** — equal distribution across Pods
- **Least connections** — send to the Pod with the fewest active connections
- **Weighted round robin** — distribute according to assigned weights
- **Locality-based** — prefer Pods in the same region/zone for lower latency

It is more efficient than iptables because it operates lower in the kernel, with
faster connection tracking and optimised lookups.

Advantages of IPVS:

- **Higher performance** — scales to far more Services and Pods than iptables rule
  chains
- **Advanced load balancing** — algorithms iptables simply does not have
- **Faster routing** — less per-packet overhead on high-traffic clusters

When to use IPVS:

- Large clusters with many Services and Pods
- A need for weighted balancing, locality routing or better session persistence
- High-throughput or low-latency workloads

Check the mode on your cluster:

```bash
kubectl logs -n kube-system -l k8s-app=kube-proxy | grep -i "Using.*Proxier"
kubectl get configmap kube-proxy -n kube-system -o yaml | grep mode
```

### 8. Endpoints and the packet path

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

### 9. NodePort vs Docker port binding

NodePort looks a lot like Docker's `-p`, but the routing is different.

Docker port binding:

```bash
# Host port 8080 → container port 80, on this host only
docker run -p 8080:80 nginx
```

- Traffic to the host port is forwarded directly to the container running on that
  host.

NodePort:

```bash
kubectl expose pod mypod --type=NodePort --name=my-service --port=80 --target-port=8080
```

- The Service is exposed on a static port on **every** node in the cluster.
- Traffic sent to any node's IP on that port is forwarded to the Pods behind the
  Service, via kube-proxy.
- It does not matter which node the Pod runs on — the Service routing takes care of
  it.

In the example above the container listens on `8080`, the Service port is `80`, and
the NodePort is assigned automatically from the default range `30000-32767` (for
example `30001`). You can then reach the Pod through any node's IP on `30001`.

```bash
kubectl get service my-service
# NAME         TYPE       CLUSTER-IP     EXTERNAL-IP   PORT(S)        AGE
# my-service   NodePort   10.96.x.x      <none>        80:30001/TCP   ...
```

### 10. Network policies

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
kubectl apply -f network-policy.yaml
kubectl get networkpolicy
kubectl describe networkpolicy example-network-policy
```

### 11. Ingress

Ingress manages external HTTP and HTTPS traffic and routes it to Services inside the
cluster. Think of it as an internal DNS plus load balancer driven by rules you define:
host, path, or even headers.

The rules do nothing on their own — the **Ingress Controller** interprets and
implements them. Popular controllers are NGINX, HAProxy and Traefik; they act as
reverse proxies and load balancers in front of your Services.

The usual shape of the setup:

1. A Deployment running the controller inside the cluster.
2. A Service (`NodePort` or `LoadBalancer`) exposing that Deployment outside.
3. A ServiceAccount plus RBAC so the controller can watch Pods/Services/Endpoints.
4. Your application Deployment and Service.
5. Ingress rules that map hosts/paths to Services.

#### Step 1 — Deployment for the Ingress Controller

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: nginx-ingress-controller
spec:
  replicas: 1
  selector:
    matchLabels:
      app: nginx-ingress-controller
  template:
    metadata:
      labels:
        app: nginx-ingress-controller
    spec:
      containers:
      - name: nginx-ingress-controller
        image: nginx-ingress-controller:latest
```

> **Note:** `nginx-ingress-controller:latest` is a placeholder from the notes. A real
> controller image is published by the project (for ingress-nginx:
> `registry.k8s.io/ingress-nginx/controller`). In practice you install the controller
> from its official manifest or Helm chart, which also creates the ServiceAccount and
> RBAC shown below.

#### Step 2 — Expose the controller

Expose the Deployment with a Service so traffic can reach it from outside:

- `NodePort` — reachable on a port on every node
- `LoadBalancer` — on a cloud provider, provisions an external IP

```yaml
apiVersion: v1
kind: Service
metadata:
  name: nginx-ingress-service
spec:
  type: LoadBalancer
  selector:
    app: nginx-ingress-controller
  ports:
    - protocol: TCP
      port: 80
      targetPort: 80
```

#### Step 3 — ServiceAccount for the controller

The controller needs permissions to watch cluster resources, so it runs under its own
identity:

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: nginx-ingress-sa
```

#### Step 4 — Roles and RoleBindings for that ServiceAccount

Grant the controller exactly what it needs: to see which Pods exist, and the Services
and Endpoints that tell it where to send traffic.

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  namespace: default
  name: nginx-ingress-role
rules:
- apiGroups: [""]
  resources: ["pods", "services", "endpoints"]
  verbs: ["get", "list", "watch"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: nginx-ingress-rolebinding
  namespace: default
subjects:
- kind: ServiceAccount
  name: nginx-ingress-sa
  namespace: default
roleRef:
  kind: Role
  name: nginx-ingress-role
  apiGroup: rbac.authorization.k8s.io
```

Why these permissions:

- **Pods** — the controller must know which Pods are running to know where to forward
  requests.
- **Services** — Services are the routing targets.
- **Endpoints** — the actual Pod IPs behind each Service are what the controller
  programs.
- **Security** — RBAC keeps the controller's access to the minimum it needs (least
  privilege). Use a `ClusterRole`/`ClusterRoleBinding` only if it must watch the whole
  cluster.

#### Step 5 — A test application

Deploy the sample app and Service from
[Workloads — step 5](03-workloads.md#5-move-to-a-declarative-workload): the
`nginx-app` Deployment (2 replicas) and the `nginx-app-service` ClusterIP Service.
Confirm it is healthy before adding Ingress:

```bash
kubectl get deployment nginx-app
kubectl get endpoints nginx-app-service
```

#### Step 6 — Ingress rules

Now map a host and path to the Service. `ingressClassName` ties the object to the
controller you installed, which is how you can run several controllers side by side
(for example one for HTTP, one for HTTPS).

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: my-ingress
  annotations:
    nginx.ingress.kubernetes.io/rewrite-target: /
spec:
  ingressClassName: nginx
  rules:
  - host: myapp.example.com
    http:
      paths:
      - path: /app
        pathType: Prefix
        backend:
          service:
            name: nginx-app-service
            port:
              number: 80
```

Read the rule as: a request for `myapp.example.com/app` goes to
`nginx-app-service:80`. `pathType: Prefix` matches `/app` and everything under it;
the `rewrite-target` annotation strips the prefix before it reaches the backend.

```bash
kubectl apply -f ingress.yaml
kubectl get ingress
kubectl describe ingress my-ingress
```

## Verify

```bash
# Services have ClusterIPs, and backends are registered
kubectl get services
kubectl get endpoints
kubectl get endpointslices

# In-cluster DNS resolves the Service name
kubectl run dnstest --image=busybox:1.28 --rm -it --restart=Never -- \
  nslookup nginx-app-service

# NetworkPolicies and Ingress are accepted
kubectl get networkpolicy
kubectl get ingress

# NodePort reachability (Minikube)
minikube service nginx-app-service --url
```

Expected result: `nslookup` returns the Service's ClusterIP, `kubectl get endpoints`
lists one or more Pod IPs, and `kubectl describe ingress` shows the backend Service
resolving to its endpoints. With a NodePort Service, `curl http://<node-ip>:<nodeport>`
returns the application's response.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Pods get no IP / stay `ContainerCreating` | CNI plugin not installed or not ready | Check `/etc/cni/net.d/`, `kubectl get pods -n kube-system` |
| `nslookup` fails inside a Pod | CoreDNS Pods unhealthy, or wrong `/etc/resolv.conf` | `kubectl get pods -n kube-system -l k8s-app=kube-dns`, `kubectl logs -n kube-system <coredns-pod>` |
| Service name resolves but connection refused | No ready endpoints, or wrong `targetPort` | `kubectl get endpoints <svc>`, compare with `containerPort` |
| NodePort unreachable from your machine | Firewall, or you used a node IP that is not routable | Try another node IP; on Minikube use `minikube service --url` |
| Ingress returns 404 | Host/path does not match, or no controller is running | `kubectl describe ingress`, `kubectl get pods` in the controller namespace |
| Ingress returns 503 | Controller cannot find endpoints for the backend Service | Check Service selector and `kubectl get endpoints` |
| NetworkPolicy blocks traffic unexpectedly | Policy selects the Pod and denies by default | `kubectl get networkpolicy`, add the missing `ingress`/`egress` rule |
| ClusterIP ping fails but `curl` works | ClusterIP is a virtual IP for TCP/UDP, not an address you can ping | Test with `curl`/`wget`/`nc`, not `ping` |

## References

- Official docs: [Cluster networking](https://kubernetes.io/docs/concepts/cluster-administration/networking/)
- Official docs: [Services, load balancing and networking](https://kubernetes.io/docs/concepts/services-networking/)
- Official docs: [Service](https://kubernetes.io/docs/concepts/services-networking/service/)
- Official docs: [Network Policies](https://kubernetes.io/docs/concepts/services-networking/network-policies/)
- Official docs: [Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress/)
- Official docs: [Ingress controllers](https://kubernetes.io/docs/concepts/services-networking/ingress-controllers/)
- Official docs: [DNS for Services and Pods](https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/)
- Official docs: [Virtual IPs and service proxies](https://kubernetes.io/docs/reference/networking/virtual-ips/)
- Official docs: [kube-proxy](https://kubernetes.io/docs/reference/command-line-tools-reference/kube-proxy/)
- Related guide: [Workloads](03-workloads.md) · [Scheduling](07-scheduling.md)
