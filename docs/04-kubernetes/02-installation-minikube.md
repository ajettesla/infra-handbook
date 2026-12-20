# Installation with Minikube

> **Status:** imported · **Source:** Google Docs — "K8 guide" · **Last tested:** — · **Applies to:** Kubernetes (minikube)

## Goal

Have a working single-node Kubernetes cluster on Linux, a `kubectl` that talks to it,
and the habit of driving it declaratively — generate YAML, then `apply`, update and
delete it.

## Prerequisites

- Linux (x86_64) with `sudo`
- A container driver — Docker or Podman — or the `none` driver on a throwaway host
- A machine that meets Minikube's minimums (2 CPUs, 2 GB RAM, 20 GB disk)
- Outbound internet access to pull images and binaries

## Steps

### 1. Understand why you need both tools

In Kubernetes you must set up a master node with the key components — API server,
controller manager, scheduler and etcd — and on the worker nodes you must configure
the kubelet and kube-proxy.

**Minikube does all of that setup for you.** It creates a single-node cluster with
the control plane and a worker node in one.

Once the cluster exists, how do you connect to it? **kubectl** talks to the API
server. The comparison is SSH: you would SSH into a remote machine from your laptop
using a key, an IP address and a port; kubectl does the equivalent, except instead
of a shell it speaks the Kubernetes API to manage and configure the cluster.

### 2. Install kubectl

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

### 3. Install Minikube

```bash
# Download the latest minikube binary
curl -LO https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64

# Install it
sudo install minikube-linux-amd64 /usr/local/bin/minikube && rm minikube-linux-amd64

minikube version
```

Minikube's own [start guide](https://minikube.sigs.k8s.io/docs/start/) is the
authoritative source if your distribution needs a package instead of the binary.

### 4. Start the cluster

```bash
# Create the cluster using the detected driver (docker by default)
minikube start

# Be explicit if detection picks the wrong driver
minikube start --driver=docker

# Cluster and node status
minikube status
kubectl get nodes
```

Expected result: one node named `minikube` in `Ready` state, and `kubectl` already
configured against it — Minikube writes the context into `~/.kube/config`.

### 5. Authenticate with the cluster

kubectl communicates with the cluster through the API server. Authentication is
handled with:

- **Certificates** (client certificates)
- **A kubeconfig file**

The kubeconfig file contains:

- cluster information (API server address, CA certificate)
- user credentials (client certificate/key, or a token)
- a context — which cluster plus which user (and namespace) to use

That combination is what allows secure communication with the API server. Minikube
sets this up for you; the full structure and the manual certificate flow are covered
in [RBAC, Service Accounts and kubeconfig](06-rbac-service-accounts.md).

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

### 6. Get documentation from the cluster

Most of the time you copy configuration from the official documentation and change
the values for your setup. When you are unsure, check the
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

### 7. Generate YAML instead of typing it

Kubernetes is a declarative system: you define the desired state in YAML and
Kubernetes ensures the system matches it. The fastest way to get valid YAML is to
generate it and edit it:

```bash
# Render a Pod manifest without creating anything
kubectl run nginx --image=nginx --dry-run=client -o yaml > pod.yaml

# Review, then edit
cat pod.yaml
```

`--dry-run=client` means "build the object locally, do not send it to the server".

### 8. Create, apply, delete and recreate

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
in-place update. Examples are a Service's `clusterIP`, a Deployment's `selector`, or a
Pod's `nodeName`. Delete and recreate is the way through.

A directory works the same way as a single file:

```bash
kubectl apply -f ./manifests/
kubectl delete -f ./manifests/
```

## Verify

```bash
kubectl version
minikube status
kubectl get nodes
kubectl get pods -A

# Round-trip a manifest
kubectl apply -f pod.yaml
kubectl get pods
kubectl delete -f pod.yaml
```

Expected result: `kubectl` reports both a client and a server version, the node is
`Ready`, and the Pod from `pod.yaml` appears in `kubectl get pods` before being
removed by the delete.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `Exiting due to DRV_NOT_DETECTED` on `minikube start` | No supported container driver installed | Install Docker, or pass `--driver=docker` / `--driver=podman` |
| `The connection to the server localhost:8080 was refused` | No kubeconfig, or the cluster is stopped | `minikube start`, then `kubectl config current-context` |
| Commands hit the wrong cluster | Another context is current | `kubectl config get-contexts`, `kubectl config use-context minikube` |
| `Error from server (AlreadyExists)` | Used `create` on an existing object | Use `kubectl apply -f` instead |
| `error: unknown flag: --dry-run` | Very old kubectl expects the deprecated boolean form | Upgrade kubectl; current syntax is `--dry-run=client` |
| `ErrImagePull` / `ImagePullBackOff` | Node cannot reach the registry, or image name is wrong | `kubectl describe pod <pod>`, `minikube ssh` then `docker pull <image>` |
| Node stuck in `NotReady` | Runtime or CNI still starting | Wait a minute; `minikube logs` |

## References

- Official docs: [Kubernetes documentation](https://kubernetes.io/docs/)
- Official docs: [Install and set up kubectl](https://kubernetes.io/docs/tasks/tools/install-kubectl-linux/)
- Official docs: [kubectl explain](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_explain/)
- Official docs: [Declarative object management](https://kubernetes.io/docs/tasks/manage-kubernetes-objects/declarative-config/)
- Official docs: [Organizing cluster access using kubeconfig files](https://kubernetes.io/docs/concepts/configuration/organize-cluster-access-kubeconfig/)
- Minikube: [Start guide](https://minikube.sigs.k8s.io/docs/start/)
- Related guide: [Architecture](01-architecture.md) · [Workloads](03-workloads.md) · [RBAC, Service Accounts and kubeconfig](06-rbac-service-accounts.md)
