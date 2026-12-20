# Kubernetes Architecture

> **Status:** imported · **Source:** Google Docs — "K8 guide" · **Last tested:** — · **Applies to:** Kubernetes (minikube)

## Goal

Understand what Kubernetes is, how a cluster is put together, and how the control
plane continuously drives the cluster towards the state you declare. By the end you
should be able to explain — and show with `kubectl` — how Pod, ReplicaSet and
Deployment relate to each other.

## Prerequisites

- A cluster you can query (see [Installation with Minikube](02-installation-minikube.md))
- `kubectl` on your `PATH`
- Basic familiarity with containers and Linux processes

## Steps

### What Kubernetes is

Kubernetes is a container orchestration platform. It:

- Deploys applications
- Manages scaling
- Ensures availability
- Handles networking and storage

### Cluster architecture

A Kubernetes cluster consists of **Control Plane Nodes** (formerly Master Nodes) and
**Worker Nodes**. The control plane manages the cluster; the worker nodes run the
containerized applications.

```text
control plane node                          worker node
┌───────────────────────────┐              ┌───────────────────────────┐
│ kube-apiserver            │              │ kubelet                   │
│ etcd                      │  <── API ──> │ kube-proxy                │
│ kube-scheduler            │              │ container runtime         │
│ controller-manager        │              │ Pods → containers         │
│ cloud-controller-manager  │              └───────────────────────────┘
└───────────────────────────┘
```

#### Control plane components

- **kube-apiserver** — the central management point. It exposes the Kubernetes API,
  and every other component talks to the cluster through it.
- **etcd** — a distributed key-value store that holds the cluster's state and
  configuration data.
- **kube-scheduler** — assigns Pods to worker nodes based on resource availability
  and policies. (Details in [Scheduling](07-scheduling.md).)
- **kube-controller-manager** — runs the controllers that regulate the state of the
  cluster, e.g. the Node controller and the Replication controller.
- **cloud-controller-manager** (optional) — integrates Kubernetes with cloud
  provider APIs for cloud-specific features.

#### Worker node components

- **kubelet** — an agent that ensures containers are running in Pods on the node,
  and communicates with the control plane.
- **kube-proxy** — manages networking and load balancing for Services on the node.
- **Container runtime** — software such as containerd or Docker that runs
  containers.
- **Pods** — the smallest deployable units in Kubernetes. They encapsulate one or
  more containers and run on worker nodes.
- **Containers** — the actual applications or services packaged with their
  dependencies. They run inside Pods.

### Desired state vs actual state

Kubernetes is a declarative system: you describe the state you want, and Kubernetes
makes reality match it.

```yaml
spec:
  replicas: 3
```

- You declare the **desired state** — 3 Pods.
- Kubernetes works to make the **actual state** — 3 Pods — true.

This is how it happens: controllers constantly check the system and fix any
difference. That loop is the **reconciliation loop**. It is the reason a Pod that
dies under a Deployment comes back without you doing anything.

### Core objects: Pod, ReplicaSet, Deployment

#### Pod

The smallest unit in Kubernetes.

- Runs one or more containers
- Gets its own IP address
- Is ephemeral (temporary)

Problems with using Pods directly:

- If the Pod dies, it is gone — nothing recreates it
- No self-healing
- No scaling

#### ReplicaSet

Solves the Pod problems.

- Ensures a fixed number of Pods are always running.

```yaml
spec:
  replicas: 3
```

With `replicas: 3` the ReplicaSet guarantees:

- 3 Pods always exist
- If 1 dies, a replacement is created

How it works: it uses **labels + selectors** to track Pods and recreates the ones
that go missing.

Limitation:

- Cannot handle updates properly
- No versioning
- No rollback

#### Deployment

A higher-level abstraction over ReplicaSet.

- Creates a ReplicaSet
- Manages updates
- Handles rollout and rollback

Internal working:

```text
Deployment → ReplicaSet → Pods
```

When you change the image, for example `nginx:1.18 → nginx:1.25`, the Deployment:

- Creates a new ReplicaSet
- Gradually replaces the Pods
- Keeps the system running throughout

Features:

- Rolling updates
- Rollback
- Version history

### Comparison

| Feature | Pod | ReplicaSet | Deployment |
|---|---|---|---|
| Runs containers | Yes | Yes | Yes |
| Self-healing | No | Yes | Yes |
| Scaling | No | Yes | Yes |
| Rolling updates | No | No | Yes |
| Rollback | No | No | Yes |
| Used directly | Rare | Rare | Yes — this is the normal choice |

Mental model:

- **Pod** = a single instance
- **ReplicaSet** = keeps instances alive
- **Deployment** = manages versions and updates

Relationship: `Deployment → ReplicaSet → Pods`.

You can see this chain in a live cluster — one Deployment owns one or more
ReplicaSets, and each ReplicaSet owns the Pods:

```bash
kubectl get deployments,replicasets,pods
```

After a rolling update you will see two ReplicaSets: the old one scaled down (kept
for rollback) and the new one scaled up.

### Resource identification

Each Kubernetes resource is identified by two things:

- **Type** — Pod, Deployment, Service, and so on
- **Name** — the unique identifier within that type (and namespace)

```bash
# Address a resource as <type> <name>
kubectl get deployment my-app
kubectl describe deployment my-app
```

## Verify

```bash
# Control plane and nodes are reachable
kubectl cluster-info
kubectl get nodes

# The object hierarchy is visible
kubectl get deployments,replicasets,pods

# Any Deployment shows its desired vs current replica counts
kubectl get deployments -o wide
```

Expected result: `READY` and `AVAILABLE` columns of a Deployment show the desired
replica count, and the Pod names carry the Deployment and ReplicaSet name in their
prefix (for example `my-app-6d8f7c9b5-2xk4p`).

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `The connection to the server ... was refused` | Cluster is not running, or kubeconfig points elsewhere | `minikube status`, `kubectl config current-context` |
| Deployment `READY` is lower than desired | Pods cannot be scheduled or are crash-looping | `kubectl describe pod <pod>` for events, `kubectl logs <pod>` |
| A bare Pod disappeared and never came back | Pods are not self-healing by design | Run it under a Deployment or ReplicaSet |
| Two ReplicaSets exist after an update | Normal — the old one is retained for rollback | `kubectl rollout history deployment/<name>` |

## References

- Official docs: [Kubernetes overview](https://kubernetes.io/docs/concepts/overview/)
- Official docs: [Cluster architecture](https://kubernetes.io/docs/concepts/architecture/)
- Official docs: [Objects in Kubernetes](https://kubernetes.io/docs/concepts/overview/working-with-objects/)
- Official docs: [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)
- Official docs: [ReplicaSet](https://kubernetes.io/docs/concepts/workloads/controllers/replicaset/)
- Official docs: [Pods](https://kubernetes.io/docs/concepts/workloads/pods/)
- Related guide: [Installation with Minikube](02-installation-minikube.md) · [Workloads](03-workloads.md)
