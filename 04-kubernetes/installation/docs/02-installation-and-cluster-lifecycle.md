# Installation and Cluster Lifecycle with Minikube

> **Status:** imported · **Source:** Google Docs — "K8 guide" · **Last tested:** — · **Applies to:** Kubernetes (minikube)
> **Files:** `04-kubernetes/workloads/config/pod.yaml`

## Goal

Have a working single-node Kubernetes cluster on Linux, a `kubectl` that talks to it,
and the habit of driving it declaratively — generate YAML, then `apply`, update and
delete it. Along the way, understand what the cluster is made of, how to choose
between the common ways of installing Kubernetes locally, and how to manage a
cluster's lifecycle: profiles, resources, add-ons, contexts, namespaces, version skew
and stop/start/delete.

## Why this matters

Kubernetes is not one binary. A cluster is a set of cooperating components: an API
server, a state store (etcd), a scheduler, controllers, a kubelet on every node, a
network proxy, a container runtime, DNS, and usually a storage provisioner. Installing
those by hand requires certificates, a network plugin, and correct configuration on
every node. Doing that once to learn is useful; doing it every time you want to test
a manifest is wasted effort.

A local cluster such as Minikube solves the "I need a real API server now" problem:

- It builds the control plane and a worker role for you in one disposable node.
- It configures `kubectl` through a kubeconfig context, so you can practice the same
  commands you will use against staging and production.
- It gives you a safe place to make mistakes: delete the wrong object, test a broken
  image, enable and disable add-ons.

Without this, you either never practice against a real API server or you experiment
directly on a shared cluster, where a bad `apply` or a mistaken context can affect
other people. Most "it worked on my laptop but the manifest failed in the cluster"
surprises come from skipping the local loop of `kubectl explain` → generate YAML →
`apply` → inspect → delete.

There are alternatives, and they are not interchangeable. Docker Compose is simpler
but has no scheduler, no reconciliation, no multi-node service discovery, and no
rolling updates. `kind` is faster and more CI-friendly but deliberately minimal. `k3s`
is a lightweight, certified distribution that fits edge and small production setups
but is not byte-for-byte upstream. `kubeadm` bootstraps real clusters but leaves
high availability, networking, storage and upgrades to you. Managed services (EKS,
GKE, AKS) are the normal production choice when a provider can operate the control
plane. Minikube is the best fit for this handbook's learning labs because it is
cross-platform, supports add-ons, and hides the bootstrap details while still running
real Kubernetes.

**Why not use Minikube in production?** It is designed as a single-developer cluster.
It is not an HA control plane, does not manage node upgrades or backups, and its
add-ons are convenience tooling, not hardened production components. Production
installation, high availability and upgrades are covered in guide 13,
Troubleshooting and Operations (`13-troubleshooting-and-operations.md`).

## Prerequisites

- Linux (x86_64) with `sudo`
- A container driver — Docker or Podman — or the `none` driver on a throwaway host
- A machine that meets Minikube's minimums (2 CPUs, 2 GB RAM, 20 GB disk); 4 CPUs and
  8 GB RAM make add-ons and multiple workloads comfortable
- Outbound internet access to pull images and binaries
- `curl`, `tar` and a shell (bash or zsh) for installation and completion
- No need for a pre-existing cluster: Minikube creates one

## Core concepts

### The jargon

| Term | Meaning in practice |
|---|---|
| **Cluster** | The whole control plane plus its worker nodes, addressed through one API server endpoint. |
| **Control plane** | The components that store cluster state and make decisions: API server, etcd, scheduler, controller manager. |
| **Worker node** | A machine (or container/VM) that runs `kubelet` and user Pods. |
| **kube-apiserver** | The only component that talks directly to etcd. Every `kubectl` command and every controller goes through it. |
| **etcd** | The consistent key-value store holding all cluster state and objects. Lose it without a backup and the cluster is gone. |
| **kube-scheduler** | Watches for Pods with no node assigned and picks a node for them. |
| **kube-controller-manager** | Runs the built-in control loops (Deployment, ReplicaSet, Node, Job controllers and more). |
| **kubelet** | Node agent. It receives Pod specs for its node and asks the container runtime to start the containers. |
| **kube-proxy** | Programs the node's packet forwarding rules so Service IPs reach Pods (iptables, IPVS or nftables mode). |
| **Container runtime** | containerd, CRI-O or similar; actually pulls images and runs containers. |
| **CNI** | Container Network Interface plugin that gives Pods IP addresses and connects them (for example Calico, Cilium, Flannel). |
| **CSI** | Container Storage Interface driver that provisions and attaches persistent volumes. |
| **Add-on** | An optional cluster component such as CoreDNS, metrics-server or a dashboard. |
| **kubeconfig** | A file (`~/.kube/config` by default) containing clusters, users and contexts. |
| **Context** | A named triple: which cluster, which user credentials, which default namespace. `kubectl` acts on the current context. |
| **Namespace** | A virtual partition inside one cluster for names and RBAC/quota scoping. Not a separate cluster. |
| **Profile** | Minikube's named cluster instance (default `minikube`). Each profile has its own VM/container, state and usually a matching kubectl context. |
| **Driver** | How Minikube hosts the node: Docker, Podman, KVM, Hyperkit, `none`, etc. |
| **Version skew** | How far apart component versions may be and still work. Upgrades move one minor version at a time. |

### What Minikube actually creates

With the default Docker driver, Minikube starts a container (podman/KVM work similarly
with a VM) that plays both control-plane and worker roles. Inside it, the control plane
runs as static Pods managed by the kubelet; you can see them with
`kubectl get pods -n kube-system`.

```text
Your machine
  kubectl  --(kubeconfig context "minikube", HTTPS to API server)-->  minikube node
                                                                        │
┌───────────────────────────── minikube profile ────────────────────────┴──────────┐
│ control plane (static Pods)                         worker role                   │
│   kube-apiserver   etcd   kube-scheduler            kubelet   kube-proxy          │
│   kube-controller-manager                           container runtime            │
│                                                                                  │
│ add-ons (optional): CoreDNS, storage-provisioner, metrics-server, dashboard, ... │
│ workload Pods: scheduled onto this same node in a single-node cluster            │
└──────────────────────────────────────────────────────────────────────────────────┘
```

A single-node cluster collapses the two roles, which is why it is cheap for learning
and useless as an HA design. `minikube start --nodes=2` creates a multi-node cluster
if you need to see scheduling and DaemonSets spread across nodes, but `kind` is
usually lighter for that.

### Local cluster options compared

| Option | What it is / how it runs | Why it exists / best for | When not to use / trade-offs |
|---|---|---|---|
| **Minikube** | Real Kubernetes in a container or VM; one driver per platform; built-in add-ons; supports multi-node. | Learning, local development, testing add-ons and dashboards, Windows/macOS/Linux parity. | Not production; heavier than kind; changing resources/version often means recreating the profile; some add-ons are dev conveniences. |
| **kind** (Kubernetes IN Docker) | Node containers inside Docker/Podman; starts in seconds; YAML config for multi-node and port mappings; used for upstream conformance and CI. | CI pipelines, fast disposable clusters, conformance testing, multi-node local labs. | No built-in ingress/storage/dashboard add-ons; ephemeral; image loading and persistence need extra steps; not production. |
| **k3s** | Lightweight, CNCF-certified distribution as a single binary; SQLite by default or embedded etcd for HA; bundled Traefik, ServiceLB, local-path storage. | Edge, IoT, ARM devices, low-resource servers, small production clusters, simple HA labs. | Stripped of legacy/alpha features and cloud-provider integrations; bundled defaults differ from upstream; not for labs that need exact upstream parity. |
| **kubeadm** | Upstream bootstrap tool. `kubeadm init` sets up certificates and static control-plane Pods; `kubeadm join` adds nodes. | Building a conformant cluster on Linux nodes, learning the real installation steps, a base for a production platform. | Not a full distribution: you choose and install CNI, CSI, ingress, monitoring, HA load balancer, backups and upgrade process. |
| **Managed (EKS, GKE, AKS)** | Provider runs the control plane and often integrates networking, storage, logging and upgrades. | Production workloads when a team does not want to operate the control plane. | Cost per cluster, less control, provider-specific integration and limits; still your job to design workloads and back up data. |

Rules of thumb:

- **Learning the API and objects:** Minikube (this guide).
- **CI or a quick multi-node test:** kind.
- **Tiny/edge deployment or a light VM:** k3s.
- **Real upstream cluster on your own servers:** kubeadm plus your own HA, CNI, CSI,
  backup and upgrade runbooks.
- **Production by default:** a managed offering, unless you have a specific reason and
  the staff to run the control plane.

### How kubectl reaches the cluster

```text
kubectl
  │ reads kubeconfig, selects current context (cluster + user + namespace)
  │ TLS: verifies API server CA, presents client cert or bearer token
  ▼
kube-apiserver
  │ authentication -> authorization (RBAC) -> admission plugins (defaults, validation)
  ▼
etcd  <-- state stored here; controllers watch and reconcile
```

If you have no kubeconfig, you would pass the connection and credential details on
every command:

```bash
kubectl get pods \
  --server https://my-kube-playground:6443 \
  --client-key admin.key \
  --client-certificate admin.crt \
  --certificate-authority ca.crt
```

With a kubeconfig, the same request becomes:

```bash
kubectl get pods --kubeconfig config
```

A kubeconfig is just a YAML file with three lists and a pointer:

```yaml
apiVersion: v1
kind: Config
clusters:      # API server URLs and CA bundles
  - name: minikube
    cluster:
      server: https://<api-server-ip>:8443
      certificate-authority-data: <base64-ca>
users:         # credentials: client cert/key, token, exec plugin
  - name: minikube
    user:
      client-certificate-data: <base64-cert>
      client-key-data: <base64-key>
contexts:      # named combinations of cluster + user + optional namespace
  - name: minikube
    context:
      cluster: minikube
      user: minikube
current-context: minikube
```

`~/.kube/config` (`$HOME/.kube/config`) is the default path. The `KUBECONFIG`
environment variable can point to another file or a colon-separated merge list. The
full certificate and RBAC flow is covered in
[RBAC, Service Accounts and kubeconfig](../../rbac/docs/10-rbac-service-accounts-certificates.md).

### Cluster lifecycle in one picture

```text
              minikube start                  minikube stop
  [absent] ───────────────────────> [running] ──────────────> [stopped]
      ▲                                 │  ▲                     │
      │                                 │  └──── minikube start ┘
      │                                 │        (same disk, same data)
      │        minikube delete          ▼
      └────────────────────────────── [deleted]
         (VM/container, volumes, images, state, context removed)
```

- `stop` releases CPU/RAM but keeps the disk, etcd data, images and kubeconfig.
- `delete` destroys the profile and its data. PersistentVolumes backed by the
  profile's disk, loaded images and cluster state are gone. The active kubeconfig
  context for that profile is removed or becomes stale.
- `pause`/`unpause` freeze the node container/VM rather than shutting Kubernetes
  down; use `stop` when you want the normal clean lifecycle.

### Profiles, resources and add-ons

A Minikube **profile** is a separate cluster with its own config, driver, node
resource settings, add-ons and kubeconfig context. The default profile is named
`minikube`. Use profiles to keep experiments isolated:

| Task | Command |
|---|---|
| List profiles | `minikube profile list` |
| Start a named profile | `minikube start -p lab` |
| Switch the active profile | `minikube profile lab` |
| Add a second node | `minikube start -p lab --nodes=2` |
| Size on creation | `minikube start -p lab --cpus=4 --memory=8192 --disk-size=40g` |
| Pin Kubernetes version on creation | `minikube start -p lab --kubernetes-version=v1.30.0` |
| Refresh kubeconfig after IP/port change | `minikube update-context` |
| Delete one profile | `minikube delete -p lab` |
| Delete every profile | `minikube delete --all` |

Resource and version flags are best treated as creation-time settings. If you need
different CPUs, memory, disk or Kubernetes version, delete the profile and create it
again; do not assume a running cluster was resized.

Add-ons are optional components managed per profile:

| Add-on | What it gives you | Notes |
|---|---|---|
| `metrics-server` | Metrics API used by `kubectl top` and HorizontalPodAutoscaler | Needs time to become ready; `kubectl top` fails until then. |
| `dashboard` | Web UI for browsing cluster objects | Local development aid; do not expose it publicly. `minikube dashboard` opens a local proxy. |
| `ingress` | Ingress controller (ingress-nginx in recent Minikube releases) | Used by [Ingress, TLS and Gateway API](../../ingress/docs/08-ingress-tls-gateway.md). |
| `storage-provisioner` / `default-storageclass` | Dynamically provisions hostPath PVs and marks a default StorageClass | Usually enabled by default; needed by StatefulSet volume claims. |
| `ingress-dns` | DNS entries for Ingress hosts on the host machine | Optional convenience. |

### Contexts, namespaces and completions

- **Context** chooses the cluster and user. `kubectl config get-contexts` lists them;
  `kubectl config use-context minikube` switches. Each profile normally maps to a
  context of the same name.
- **Namespace** partitions resources inside a cluster. `default` holds ordinary
  workloads; `kube-system` holds cluster add-ons. `kubectl config set-context --current
  --namespace=dev` changes the default namespace for the current context only. A
  namespace is not a security boundary by itself — pair it with RBAC and
  NetworkPolicies.
- **Completions** are client-side shell helpers. They make Tab completion work for
  resource names, flags and namespaces; they do not change what the API server does.

### Version skew and upgrades

Running mixed versions is normal during a rolling upgrade, but only within supported
limits. The API server is the reference version:

| Component | Supported relative to kube-apiserver |
|---|---|
| **kubectl** | Up to one minor newer or older than the API server. |
| **kubelet** | Up to three minor versions older; must not be newer than the API server. |
| **kube-proxy** | Same minor as kubelet; not newer than the API server; up to three minors older. |
| **kube-controller-manager, kube-scheduler** | Not newer than the API server; up to one minor older. |
| **etcd** | Version chosen and supported by the Kubernetes release; check release notes before changing independently. |

Why the limits exist: newer clients can use newer API fields, but older servers do
not know them; newer kubelets may expect API behaviour the older API server cannot
provide; and API storage/encoding must remain readable by all components during the
upgrade. Upgrade order in a real cluster is control plane first, then kubelets, while
`kubectl` can be updated within the allowed window. Minikube avoids most of this for
you by shipping a matched set of components per profile; when you want a different
Kubernetes version locally, create a profile with `--kubernetes-version` (or delete
and recreate).

## Steps

### 1. Understand why you need both tools

**What:** Minikube builds and runs the cluster; `kubectl` is the client you use to
operate it.

**Why:** Neither is useful alone. Without Minikube (or another distribution) there is
no API server to talk to; without `kubectl` you have no practical way to submit
manifests and inspect state.

**How:** In Kubernetes you must set up a master node with the key components — API
server, controller manager, scheduler and etcd — and on the worker nodes you must
configure the kubelet and kube-proxy.

**Minikube does all of that setup for you.** It creates a single-node cluster with
the control plane and a worker node in one.

Once the cluster exists, how do you connect to it? **kubectl** talks to the API
server. The comparison is SSH: you would SSH into a remote machine from your laptop
using a key, an IP address and a port; kubectl does the equivalent, except instead
of a shell it speaks the Kubernetes API to manage and configure the cluster.

### 2. Install kubectl

**What:** Install the official `kubectl` client binary.

**Why:** You will use it for every cluster interaction in this handbook, and
matching it to the cluster version matters (see version skew above).

**How:** Download the current stable release for your OS/architecture and place it
on `PATH`.

The official binary install:

```bash
# Download the latest stable kubectl for linux/amd64
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"

# Install it system-wide
sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl

# Clean up and check
rm kubectl
kubectl version --client
```

If you cannot install system-wide, `minikube kubectl --` provides a bundled kubectl:

```bash
# Use the kubectl that ships with minikube
minikube kubectl -- get pods

# Or alias it for the session
alias kubectl="minikube kubectl --"
```

Expected result: `kubectl version --client` prints a client version. If the cluster is
not running yet, `kubectl version` will print the client version and then fail to
reach the server — that is expected at this stage.

### 3. Install Minikube

**What:** Install the `minikube` CLI that creates and manages local clusters.

**Why:** It turns the multi-component installation into a single command per profile
and gives you lifecycle and add-on management.

**How:** Download the standalone binary (Linux amd64 shown; use your package manager
or architecture-specific binary otherwise).

```bash
# Download the latest minikube binary
curl -LO https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64

# Install it
sudo install minikube-linux-amd64 /usr/local/bin/minikube && rm minikube-linux-amd64

minikube version
```

Minikube's own [start guide](https://minikube.sigs.k8s.io/docs/start/) is the
authoritative source if your distribution needs a package instead of the binary.

Expected result: `minikube version` prints a version and a commit ID.

### 4. Start the cluster

**What:** Create the default profile and its node.

**Why:** This is the API server and kubeconfig entry that `kubectl` will use.

**How:** Minikube detects a driver (Docker by default on Linux when available),
starts a container or VM, bootstraps the control plane inside it (it uses kubeadm
internally), configures the node network and writes a context into `~/.kube/config`.

```bash
# Create the cluster using the detected driver (docker by default)
minikube start

# Be explicit if detection picks the wrong driver
minikube start --driver=docker

# Cluster and node status
minikube status
kubectl get nodes
```

Useful creation options:

```bash
# Give the node more room for several workloads and add-ons
minikube start --driver=docker --cpus=4 --memory=8192 --disk-size=40g

# Pin a specific Kubernetes version (example; use a version your Minikube supports)
minikube start --driver=docker --kubernetes-version=v1.30.0

# Start two nodes to observe scheduling and DaemonSets
minikube start --driver=docker --nodes=2 -p two-node
```

Expected result: one node named `minikube` in `Ready` state, and `kubectl` already
configured against it — Minikube writes the context into `~/.kube/config`.
`minikube status` shows the host, kubelet and apiserver as running.

### 5. Authenticate with the cluster

**What:** Understand how `kubectl` proves who it is and which cluster it is talking to.

**Why:** Almost every "kubectl cannot connect" or "forbidden" problem is a kubeconfig,
context or credential problem. Knowing the pieces prevents blindly copying
credentials or using the wrong cluster.

**How:** kubectl communicates with the cluster through the API server. Authentication is
handled with:

- **Certificates** (client certificates)
- **A kubeconfig file**

The kubeconfig file contains:

- cluster information (API server address, CA certificate)
- user credentials (client certificate/key, or a token)
- a context — which cluster plus which user (and namespace) to use

That combination is what allows secure communication with the API server. Minikube
sets this up for you; the full structure and the manual certificate flow are covered
in [RBAC, Service Accounts and kubeconfig](../../rbac/docs/10-rbac-service-accounts-certificates.md).

Without a kubeconfig you would pass the same details as flags on every command:

```bash
kubectl get pods \
  --server https://my-kube-playground:6443 \
  --client-key admin.key \
  --client-certificate admin.crt \
  --certificate-authority ca.crt
```

With a kubeconfig, the same request becomes:

```bash
kubectl get pods --kubeconfig config
```

`~/.kube/config` (`$HOME/.kube/config`) is the default path, so normally you just
run `kubectl get pods`.

Expected result: `kubectl config current-context` prints `minikube` (or your profile
name), and `kubectl get pods` succeeds without flags.

### 6. Get documentation from the cluster

**What:** Query the API server for the schema and field documentation of the exact
version it is serving.

**Why:** Manifests copied from the internet may use fields that do not exist in your
cluster version. `kubectl explain` reads the live API's OpenAPI schema, so it cannot
be out of date the way a blog post can.

**How:** Most of the time you copy configuration from the official documentation and
change the values for your setup. When you are unsure, check the
[Kubernetes documentation](https://kubernetes.io/docs/) — and ask the API server
itself, which knows the schema of every resource in *your* version:

```bash
# Full field reference for a Pod spec
kubectl explain pods.spec

# Drill into a nested field
kubectl explain pods.spec.containers

# Recursively expand everything
kubectl explain deployment --recursive
```

Expected result: field names, types and descriptions printed from the API server. For
example `kubectl explain pods.spec.restartPolicy` shows the allowed values and
default.

### 7. Generate YAML instead of typing it

**What:** Produce a valid skeleton manifest locally, then edit it.

**Why:** Indentation and required fields are easy to get wrong by hand. Generating a
starting point eliminates most syntax errors and teaches you the schema.

**How:** Kubernetes is a declarative system: you define the desired state in YAML and
Kubernetes ensures the system matches it. The fastest way to get valid YAML is to
generate it and edit it:

```bash
# Render a Pod manifest without creating anything
kubectl run nginx --image=nginx --dry-run=client -o yaml > pod.yaml

# Review, then edit
cat pod.yaml
```

`--dry-run=client` means "build the object locally, do not send it to the server".
`--dry-run=server` is different: it sends the object to the API server for
defaulting, admission and validation, but does not persist it.

Expected result: `pod.yaml` exists and contains `apiVersion: v1`, `kind: Pod`,
metadata and a container using the nginx image. Nothing has been created in the
cluster yet (`kubectl get pods` does not list it).

### 8. Create, apply, delete and recreate

**What:** The four verbs that cover object management.

**Why:** `create` and `apply` behave differently on existing objects; immutable fields
force delete-and-recreate. Confusing them causes failed pipelines and unexpected
outages.

**How:** `create` sends a POST and fails on duplicate names. `apply` creates the object
if absent and patches it if present, using the stored last-applied configuration or
the server-side field manager to work out the difference.

#### Create (imperative)

```bash
kubectl create -f pod.yaml
```

Creates the resource. It **fails if the resource already exists**.

#### Apply (declarative — best practice)

```bash
kubectl apply -f pod.yaml
```

Creates the resource if it does not exist, and updates it if it does (only the
fields that are allowed to change). This is the command to keep in your notes and
your pipelines.

#### Delete

```bash
kubectl delete -f pod.yaml
```

#### Recreate

```bash
kubectl delete -f pod.yaml
kubectl apply -f pod.yaml
```

Use this when a field you need to change is **immutable** — the API server rejects an
in-place update. Examples are a Service's `clusterIP`, a Deployment's `selector`, or
a Pod's `nodeName`. Delete and recreate is the way through.

The original notes list "CPU, ports" as examples of immutable fields. Be precise in
practice: CPU requests/limits on an existing Pod spec are generally mutable, whereas
fields such as a Pod's `nodeName`, a Service's `clusterIP`, a Deployment's
`selector`, a Job's `template` and a PVC's storage class are not. When an update is
rejected with an immutability error, delete and recreate (or, for controller-owned
workloads, let the controller create a new ReplicaSet/Pod).

A directory works the same way as a single file:

```bash
kubectl apply -f ./manifests/
kubectl delete -f ./manifests/
```

The repository includes a ready-made manifest you can use for this round trip:

```bash
kubectl apply -f 04-kubernetes/workloads/config/pod.yaml
kubectl get pods
kubectl delete -f 04-kubernetes/workloads/config/pod.yaml
```

Expected result: the Pod is created on the first `apply`, `get pods` shows it, and the
second `apply` succeeds instead of erroring with `AlreadyExists`. `delete` removes it.

### 9. Inspect what Minikube built

**What:** Look at the node, the control-plane Pods and API readiness.

**Why:** Seeing the components makes the architecture concrete and gives you a
baseline for diagnosing a broken cluster later.

**How:** The API server exposes control-plane objects like any other resource.

```bash
# Node details, including IPs, OS, runtime and taints
kubectl get nodes -o wide
kubectl describe node minikube

# Control-plane and add-on Pods
kubectl get pods -n kube-system

# API server and services
kubectl cluster-info

# API server readiness check (should return "ok")
kubectl get --raw='/readyz'

# Node IP known to Minikube
minikube ip
```

You can log into the node with `minikube ssh` (exit with `exit`). That drops you onto
the node filesystem and is useful for checking container logs or node-level
networking; do not edit cluster state from inside the node unless you are repairing
it.

Expected result: `kubectl get pods -n kube-system` lists control-plane Pods such as
`kube-apiserver-minikube`, `etcd-minikube`, `kube-scheduler-minikube` and
`kube-controller-manager-minikube`, plus `coredns-*`, `kube-proxy-*` and usually a
storage provisioner. `readyz` returns `ok`.

### 10. Use profiles and size the cluster

**What:** Create a second isolated cluster profile with explicit resources.

**Why:** Profiles prevent experiments from polluting your main cluster and show how
cluster identity maps to kubeconfig contexts. Explicit sizing prevents mysterious
OOM kills or unschedulable Pods.

**How:** `minikube start -p <name>` creates or starts that profile's node; resource
flags are applied when the node is created.

```bash
# See existing profiles and their driver/version/status
minikube profile list

# Create an isolated profile with 2 CPUs and 4 GB RAM
minikube start -p lab --driver=docker --cpus=2 --memory=4096 --disk-size=30g

# Make it the active Minikube profile, then check status
minikube profile lab
minikube status

# The matching kubectl context should also exist
kubectl config get-contexts
```

Switch between profiles with either `minikube profile <name>` or
`kubectl config use-context <name>`. Clean up the lab profile when finished:

```bash
minikube delete -p lab
```

Expected result: `minikube profile list` shows both `minikube` and `lab`; the `lab`
node is `Ready`; `kubectl config get-contexts` shows a `lab` context. After delete,
the `lab` profile is gone and its resources are freed.

### 11. Enable add-ons

**What:** Turn on optional cluster components through Minikube.

**Why:** `kubectl top` needs metrics-server; the dashboard gives a visual object
browser; Ingress labs need an ingress controller. Add-ons are a convenient way to
get these on a local cluster without writing your own installation manifests.

**How:** Minikube applies add-on-specific manifests into the cluster, usually into
`kube-system` or a dedicated namespace.

```bash
# List add-ons and see which are enabled
minikube addons list

# Metrics API for kubectl top
minikube addons enable metrics-server

# Wait for the metrics-server Pod to become Ready, then try it
kubectl get pods -n kube-system -l k8s-app=metrics-server
kubectl top nodes
kubectl top pods

# Dashboard (opens a local proxy and browser; Ctrl+C stops the proxy)
minikube addons enable dashboard
minikube dashboard

# Ingress controller for the networking guide
minikube addons enable ingress
kubectl get pods -n ingress-nginx
```

`minikube dashboard --url` prints the dashboard URL instead of opening a browser.
Use `minikube addons disable <name>` to turn an add-on off again.

Expected result: `kubectl top nodes` prints CPU and memory usage after metrics-server
is ready; `kubectl get pods -n ingress-nginx` shows a controller Pod. If `kubectl top`
reports `Metrics API not available`, the add-on is still starting or disabled.

### 12. Manage contexts and namespaces

**What:** Switch clusters and set the working namespace for a context.

**Why:** `kubectl` acts on the current context and namespace. A wrong context means
you mutate the wrong cluster; forgetting the namespace makes objects seem to vanish.

**How:** Contexts live in the kubeconfig; namespaces are objects inside the cluster.
Changing context namespace is a local kubeconfig edit and takes effect immediately for
subsequent commands.

```bash
# See where you are
kubectl config current-context
kubectl config get-contexts
kubectl config view --minify

# Switch to a specific context
kubectl config use-context minikube

# Create a namespace and make it the default for the current context
kubectl create namespace dev
kubectl config set-context --current --namespace=dev
kubectl get pods

# Still reach other namespaces explicitly
kubectl get pods -n default
kubectl get pods -A

# Return to default and clean up
kubectl config set-context --current --namespace=default
kubectl delete namespace dev
```

Expected result: with the context namespace set to `dev`, plain `kubectl get pods`
shows "No resources found in dev namespace" even if Pods exist in `default`.
`kubectl get pods -A` still shows all namespaces (and includes the control-plane Pods
in `kube-system`).

### 13. Enable autocomplete and shortcuts

**What:** Add shell completion for kubectl and optional aliases.

**Why:** Tab completion catches resource-name typos and documents flags. It is a
client convenience, not a cluster change.

**How:** `kubectl completion <shell>` prints a shell script; source it for the current
shell and add it to your shell startup file for future shells.

```bash
# bash: enable for this shell
source <(kubectl completion bash)

# bash: persist for new interactive shells
echo 'source <(kubectl completion bash)' >> ~/.bashrc

# Optional alias with completion wired to the kubectl completion function
alias k=kubectl
complete -o default -F __start_kubectl k

# zsh
source <(kubectl completion zsh)
echo 'source <(kubectl completion zsh)' >> ~/.zshrc

# minikube itself
source <(minikube completion bash)
```

For zsh, if you see `command not found: compdef`, add `autoload -Uz compinit &&
compinit` near the top of `~/.zshrc` before sourcing the completion script. Aliases
defined interactively vanish when the shell exits; put them in `~/.bashrc` or
`~/.zshrc` to keep them.

Expected result: typing `kubectl get po<Tab>` completes `pods`; after resources
exist, `kubectl logs <name><Tab>` completes Pod names and `kubectl get pods -n
kube-sys<Tab>` completes namespaces.

### 14. Stop, start and delete clusters

**What:** Pause work without losing data, resume it, and destroy it cleanly.

**Why:** Stopping frees CPU/RAM between sessions while keeping your cluster state.
Deleting is required when you want a clean slate or a different version/size, and it
is destructive.

**How:** `stop` halts the node container/VM; `start` boots the same disk and waits for
the API server; `delete` removes the node and associated data.

```bash
# Stop: frees resources, preserves data
minikube status
minikube stop
minikube status
# kubectl get nodes fails while stopped (connection refused)

# Start again: same cluster, same objects and volumes
minikube start
kubectl get nodes

# Optional: freeze/unfreeze the node without a full stop
minikube pause
minikube unpause

# Delete this profile and its data
minikube delete

# Delete every profile
# minikube delete --all
```

For a named profile, add `-p <name>` to `stop`, `start` and `delete`. If a cluster's
API server IP or port changed and `kubectl` points at the old endpoint, refresh the
kubeconfig with `minikube update-context` (or `minikube update-context -p <name>`).

Expected result: after `stop`, `minikube status` reports the host as stopped and
`kubectl` cannot connect; after `start`, the node is `Ready` again and previously
created objects are still there. After `delete`, `minikube profile list` no longer
shows the profile.

### 15. Understand version skew and upgrade local clusters

**What:** Check client/server versions and recreate a profile on another Kubernetes
version.

**Why:** `kubectl` and cluster components must stay within supported skew. A
mismatched client can fail on fields the server does not know, and downgrading a
control plane in place is not supported.

**How:** Compare `kubectl version` (prints client and server) with `minikube
version`. Minikube pins a Kubernetes version per profile; the clean local upgrade is
delete and recreate with `--kubernetes-version`, or a fresh profile. For real
clusters, upgrades are planned one minor version at a time (control plane first,
then kubelets), as covered in guide 13 (`13-troubleshooting-and-operations.md`).

```bash
# Client and server versions (server section requires a running cluster)
kubectl version

# Minikube CLI version
minikube version

# Recreate the default cluster on a chosen Kubernetes version (example version)
minikube delete
minikube start --driver=docker --kubernetes-version=v1.30.0

# Verify the server version now matches what you asked for
kubectl version
```

Pick a Kubernetes version that the installed Minikube release supports. If you need
to keep the old cluster for comparison, use a separate profile instead of deleting:

```bash
minikube start -p newver --driver=docker --kubernetes-version=v1.30.0
kubectl config get-contexts
```

Expected result: `kubectl version` shows client and server versions within one minor
of each other; `kubectl get nodes` reports the new server version after recreation.

### 16. Know what production installation adds

**What:** The steps Minikube hides when you install Kubernetes for real.

**Why:** You should recognize what Minikube does for you, and why a single-node
container is not an HA production cluster.

**How:** On real Linux nodes you install a container runtime and kubelet, disable swap,
configure kernel modules/sysctls, then bootstrap with kubeadm (or a distribution).
The high-level kubeadm flow is:

```bash
# Example only: run on a real node after installing kubeadm/kubelet/kubectl and a runtime
sudo kubeadm init --control-plane-endpoint <vip-or-dns> --pod-network-cidr <cidr>

# Configure kubectl for the admin user on the control-plane node
mkdir -p $HOME/.kube
sudo cp -i /etc/kubernetes/admin.conf $HOME/.kube/config
sudo chown $(id -u):$(id -g) $HOME/.kube/config

# Install a CNI plugin (Calico, Cilium, Flannel, ...), then join workers:
kubeadm token create --print-join-command
# kubeadm join <control-plane-endpoint>:6443 --token <token> --discovery-token-ca-cert-hash sha256:<hash>
```

Production adds: at least three control-plane nodes behind a load-balanced endpoint,
an etcd backup/restore plan, a CNI, a CSI storage driver, ingress, monitoring,
log aggregation, certificate rotation, RBAC hardening, and a tested upgrade runbook.
Multiple control planes are joined with `kubeadm join ... --control-plane
--certificate-key ...` after `kubeadm init --upload-certs`. Guide 13
(`13-troubleshooting-and-operations.md`) covers production install, HA and upgrades.

Expected result: you can explain which pieces Minikube installed for you and what
would have to be designed separately for a production cluster.

## Skeptical Q&A

**Q: Why Minikube instead of kind?**
A: Both run real Kubernetes. Minikube is more feature-complete for learning:
drivers, add-ons, dashboard, multi-node, `minikube service` and `minikube tunnel`.
kind is faster, more scriptable and aimed at CI and conformance; it leaves add-ons
and ingress to you. Pick Minikube for interactive learning, kind for CI.

**Q: Why not use k3s for learning?**
A: k3s is excellent for edge and small production, but it strips some upstream
features and bundles its own ingress, load balancer and storage defaults. For
learning upstream Kubernetes object behaviour and later matching a managed cluster,
Minikube is closer to vanilla. Use k3s when low resource use or edge deployment is
the goal.

**Q: Why not just Docker Compose?**
A: Compose runs containers on one host with no scheduler, no desired-state
reconciliation, no Service abstraction, no rolling updates and no multi-node
scheduling. That is fine for a single-host app; it is not fine when you need
self-healing, scaling and portable deployment. Kubernetes is overkill for a small
single-node app you can run with Compose or systemd.

**Q: Minikube is certified Kubernetes — why not run production on it?**
A: Certification means API conformance, not operational fitness. Minikube is a
single-developer node: no HA control plane, no production upgrade or backup process,
and add-ons are development conveniences. Production should use a managed control
plane or a deliberately designed kubeadm/distribution HA cluster.

**Q: Why does `kubectl create` fail when `apply` succeeds?**
A: `create` sends a POST and the API server rejects a duplicate name with
`AlreadyExists`. `apply` reads the existing object, computes a patch against the
previous applied configuration (or server-side field ownership) and updates it. Use
`create` for one-shot creation and `apply` for idempotent pipelines.

**Q: Is `kubectl apply` always the right tool?**
A: No. It cannot change immutable fields, it can leave fields previously set if you
use the old client-side apply method and remove them from YAML, and deleting a
resource from YAML does not prune it from the cluster unless you use a tool with
pruning (server-side apply with `--prune`, Helm, Kustomize, GitOps controllers).
For immutable changes, delete and recreate or let the owning controller roll out a
new template.

**Q: What exactly is lost when I run `minikube delete`?**
A: The profile's node filesystem and cluster state: etcd data, all objects, Secrets,
PersistentVolumes on that disk, loaded local images, add-on configuration, and the
profile's kubeconfig context. `minikube stop` loses none of that. If unsure, stop
first and only delete when you no longer need the data.

**Q: Can I resize a profile without deleting it?**
A: Do not rely on it. CPU, memory, disk and Kubernetes version are best set when
the profile is created. A running node does not necessarily pick up new flags, and
some drivers make resizing impossible. Create a new profile with the size you want
or delete and recreate.

**Q: What happens if I use the wrong kubeconfig context?**
A: Commands run against a different cluster without warning. You could delete or
modify production objects while thinking you are in Minikube. Make it a habit to
run `kubectl config current-context` and look at the prompt/context; tools such as
`kubens`/`kubectx` help but are not required.

**Q: Why does `kubectl` try `localhost:8080`?**
A: It found no usable kubeconfig or context. Check `KUBECONFIG`, `~/.kube/config`,
`kubectl config current-context`, and whether the cluster is running. If the cluster
is stopped, start it; if the context is missing, `minikube update-context`.

**Q: Why do version skew rules exist? Are they suggestions?**
A: They are supportability limits. Components communicate through versioned APIs;
a newer kubelet may write fields or expect behaviour an older API server lacks, and
an older kubelet may not understand new API semantics. Outside the window, behaviour
is untested and upgrades can break. Stick to kubelet at most three minors behind,
`kubectl` within one minor, and never newer than the API server.

**Q: Is it safe to expose the Minikube dashboard or API server?**
A: No. The dashboard has broad cluster access and is meant for local use; Minikube's
API server and credentials live on your workstation for development. Do not bind
them to public interfaces. For shared clusters, use proper RBAC and an authenticated
Ingress or VPN.

## Verify

```bash
kubectl version
minikube status
minikube profile list
kubectl get nodes -o wide
kubectl get pods -A
kubectl get --raw='/readyz'
kubectl config current-context
kubectl config view --minify
minikube addons list

# Only after metrics-server is enabled and Ready:
kubectl top nodes

# Round-trip the repository manifest
kubectl apply -f 04-kubernetes/workloads/config/pod.yaml
kubectl get pods -l app=nginx-demo
kubectl delete -f 04-kubernetes/workloads/config/pod.yaml
```

Expected result: `kubectl` reports both a client and a server version within one
minor of each other; `minikube status` reports the cluster running; the node is
`Ready`; `kubectl get pods -A` shows control-plane Pods and your workload Pod; `readyz`
returns `ok`; the current context is your Minikube profile. The Pod from
`04-kubernetes/workloads/config/pod.yaml` appears as `Running` with `READY 1/1` and is
then removed by `delete`. `kubectl top nodes` prints numbers only when
metrics-server is enabled and has scraped at least once.

## Troubleshooting

| Symptom | Likely cause | Diagnose | Fix |
|---|---|---|---|
| `Exiting due to DRV_NOT_DETECTED` on `minikube start` | No supported container driver installed | `docker version` or `podman version`; `minikube start` output | Install Docker, or pass `--driver=docker` / `--driver=podman` |
| `Exiting due to PROVIDER_DOCKER_NOT_RUNNING` or permission denied on `/var/run/docker.sock` | Docker daemon not running, or user not in the `docker` group | `docker ps`; `id -nG` | Start Docker; add your user to the `docker` group and log in again (or use `newgrp docker`) |
| `Exiting due to RSRC_INSUFFICIENT_CORES` / node OOMs during labs | Node has fewer resources than Minikube/add-ons need | `free -h`, `nproc`, `docker info`; `minikube start` output | Free memory/CPU; allocate at least 2 CPUs/4 GB (more for add-ons); avoid running heavy containers at the same time |
| `The connection to the server localhost:8080 was refused` | No kubeconfig, or the cluster is stopped, or `KUBECONFIG` points elsewhere | `minikube status`; `kubectl config current-context`; `env | grep KUBECONFIG` | `minikube start`, then `kubectl config use-context minikube` |
| `The connection to the server <old-ip>:8443 was refused` after a reboot or recreation | Cluster stopped, or API server endpoint changed and kubeconfig is stale | `minikube status`; `kubectl config view --minify`; `minikube ip` | `minikube start`; if running, `minikube update-context` |
| Commands hit the wrong cluster | Another context is current | `kubectl config get-contexts`; `kubectl config current-context` | `kubectl config use-context minikube` (or the intended profile) |
| `Error from server (AlreadyExists)` | Used `create` on an existing object | `kubectl get <type> <name>` | Use `kubectl apply -f` instead of `create` |
| `error: unknown flag: --dry-run` | Very old kubectl expects the deprecated boolean form | `kubectl version --client` | Upgrade kubectl; current syntax is `--dry-run=client` or `--dry-run=server` |
| `ErrImagePull` / `ImagePullBackOff` | Node cannot reach the registry, or image name is wrong | `kubectl describe pod <pod>`; `minikube ssh` then `docker pull <image>` or check DNS/proxy | Fix the image reference or network/proxy; retry with `kubectl delete pod <pod>` |
| Node stuck in `NotReady` | Runtime, CNI or control plane still starting | `kubectl get nodes`; `kubectl get pods -n kube-system`; `minikube logs` | Wait a minute; if it persists, restart with `minikube stop && minikube start` |
| `Profile "lab" not found` (or start creates a fresh cluster unexpectedly) | Typo in `-p` name, or profile was never created/deleted | `minikube profile list` | Use an existing profile name or `minikube start -p lab` to create it |
| `kubectl top` returns `Metrics API not available` | `metrics-server` add-on not enabled or not Ready yet | `minikube addons list`; `kubectl get pods -n kube-system -l k8s-app=metrics-server`; `kubectl logs -n kube-system -l k8s-app=metrics-server` | `minikube addons enable metrics-server`; wait for Ready; check node resources |
| `kubectl dashboard` / dashboard page does not load | Proxy not running, or add-on still starting | Check terminal running `minikube dashboard`; `kubectl get pods -n kubernetes-dashboard` | Keep the proxy command running; wait for the Pod; try `minikube dashboard --url` |
| `You must be logged in to the server (Unauthorized)` after recreating a cluster | Stale kubeconfig credentials from the old profile | `kubectl config current-context`; `minikube status` | `minikube update-context`; if still stale, `minikube delete` and `minikube start` |
| `Error from server (Forbidden)` | Current user lacks RBAC permission, or context uses a limited credential | `kubectl auth can-i get pods`; `kubectl config current-context` | Switch to the admin Minikube context; in other clusters, fix RBAC |
| `kubectl explain` reports the resource is not found | Typo, or resource is a CRD not installed in this cluster | `kubectl api-resources | grep <name>` | Correct the resource name; install the CRD first if needed |
| `minikube delete` hangs or leaves the node behind | Driver/container stuck | `minikube status`; `docker ps -a | grep minikube` | Stop/remove the stuck container or VM; as a last resort `minikube delete --all --purge` (destroys all profiles and `~/.minikube`) |

## Check yourself

1. **What is the difference between `minikube stop` and `minikube delete`?**
   `stop` shuts down the node but keeps its disk, images, etcd data and kubeconfig;
   `delete` removes the node and its data, including volumes and the profile context.
2. **Why can `kubectl create` fail where `kubectl apply` succeeds?**
   `create` is a POST that fails with `AlreadyExists` if the name exists; `apply` creates
   or patches, making it idempotent.
3. **Which component stores cluster state, and which component is the only one that talks to it?**
   etcd stores state; kube-apiserver is the only component that talks to etcd directly.
4. **What is a context?**
   A named combination of cluster, user credentials and optional default namespace,
   selected by `current-context` in kubeconfig.
5. **When would you choose kind over Minikube, and kubeadm over both?**
   kind for fast CI/multi-node disposable clusters; kubeadm to bootstrap a real
   conformant cluster on your own Linux nodes with production components you choose.
6. **What is the supported skew for kubectl and kubelet relative to kube-apiserver?**
   kubectl: one minor newer or older. kubelet: up to three minors older, never newer.
7. **Why must you delete and recreate a resource instead of applying an update?**
   Because the change touches an immutable field (for example a Service's
   `clusterIP`, a Deployment's `selector` or a Pod's `nodeName`), which the API server
   will not mutate.
8. **What does a Minikube profile isolate?**
   Its own node/VM/container, resources, Kubernetes version, add-on set, cluster data
   and kubeconfig context, separate from other profiles.
9. **Why is Minikube unsuitable for production even though it runs conformant Kubernetes?**
   No HA control plane, no production upgrade/backup/operability model, developer
   add-ons, and single-workstation lifecycle management.

## References

- Official docs: [Kubernetes documentation](https://kubernetes.io/docs/)
- Official docs: [Install and set up kubectl](https://kubernetes.io/docs/tasks/tools/install-kubectl-linux/)
- Official docs: [kubectl explain](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_explain/)
- Official docs: [Declarative object management](https://kubernetes.io/docs/tasks/manage-kubernetes-objects/declarative-config/)
- Official docs: [Organizing cluster access using kubeconfig files](https://kubernetes.io/docs/concepts/configuration/organize-cluster-access-kubeconfig/)
- Official docs: [Namespaces](https://kubernetes.io/docs/concepts/overview/working-with-objects/namespaces/)
- Official docs: [Version skew policy](https://kubernetes.io/releases/version-skew-policy/)
- Official docs: [Installing Kubernetes with kubeadm](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/)
- Official docs: [Shell autocompletion for kubectl](https://kubernetes.io/docs/tasks/tools/install-kubectl-linux/#enable-shell-autocompletion)
- Minikube: [Start guide](https://minikube.sigs.k8s.io/docs/start/)
- Minikube: [Controls and lifecycle commands](https://minikube.sigs.k8s.io/docs/handbook/controls/)
- Minikube: [Add-ons](https://minikube.sigs.k8s.io/docs/handbook/addons/)
- kind: [kind documentation](https://kind.sigs.k8s.io/)
- k3s: [k3s documentation](https://docs.k3s.io/)
- Related guide: [Architecture](../../architecture/docs/01-architecture.md) · [Workloads and controllers](../../workloads/docs/03-workloads-and-controllers.md) · [RBAC, service accounts and certificates](../../rbac/docs/10-rbac-service-accounts-certificates.md) · [Networking](../../networking/docs/06-networking.md) · [Ingress, TLS and Gateway API](../../ingress/docs/08-ingress-tls-gateway.md)
