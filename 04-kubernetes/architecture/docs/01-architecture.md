# Kubernetes Architecture

> **Status:** imported + expanded · **Source:** Google Docs — "K8 guide" (What is Kubernetes, cluster architecture, desired vs actual, core objects, resource identification) · **Last tested:** — · **Applies to:** Kubernetes (minikube)

## Goal

Understand what Kubernetes is, how a cluster is put together, and how the control
plane continuously drives the cluster toward the state you declare. By the end you
should be able to explain — and prove with `kubectl` — how Pod, ReplicaSet and
Deployment relate, and trace what happens from `kubectl apply` to a running container.

## Why this matters

Running containers manually with `docker run` works on one machine. It stops working
when you need many containers, many hosts, restarts after crashes, zero-downtime
deployments, stable Service discovery and storage on arbitrary nodes. Kubernetes is
the control system that makes those things declarative rather than manual.

Without understanding the architecture you will treat Kubernetes as a black box and
be unable to answer everyday questions:

- *Why did my Pod disappear and not come back?* Because you created a bare Pod — no
  controller owns it.
- *Why does `kubectl apply` not start the container immediately?* Because the API
  server only stores desired state; controllers, the scheduler and kubelet act on it.
- *Why did a Deployment create a second ReplicaSet?* Because an update is a new
  desired state and the Deployment controller rolls it out gradually.
- *Why can the cluster keep working when a worker node fails?* Because controllers
  reconcile actual state back to desired state elsewhere.

**Why not just Docker/Swarm/Nomad?** Docker runs containers on one host; Swarm is
simpler but has a smaller ecosystem and fewer declarative APIs; Nomad is excellent
for mixed workloads but Kubernetes has the largest ecosystem for operators, ingress,
storage, RBAC and cloud integration. Kubernetes adds a control plane and a large
API surface — that is complexity you pay for portability and automation.

## Prerequisites

- A running cluster you can query (see [Installation and cluster lifecycle](../../installation/docs/02-installation-and-cluster-lifecycle.md))
- `kubectl` on your `PATH`
- Basic familiarity with containers and Linux processes

## Core concepts: What and How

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
  validates and persists objects, runs admission plugins and authentication /
  authorization. Every other component talks to the cluster through it.
- **etcd** — a distributed key-value store that holds the cluster's state and
  configuration data. If etcd is lost without a backup, the cluster's desired state
  is lost. Only the API server talks to it directly.
- **kube-scheduler** — watches for new Pods with no node assigned and picks a node
  using filters and scores. (Details in [Scheduling and scaling](../../scheduling/docs/11-scheduling-scaling-availability.md).)
- **kube-controller-manager** — runs the controllers that regulate the state of the
  cluster, e.g. the Node controller, Replication controller, Deployment controller,
  Endpoint controller and ServiceAccount controller.
- **cloud-controller-manager** (optional) — integrates Kubernetes with cloud
  provider APIs for cloud-specific features such as load balancers and node lifecycle.

#### Worker node components

- **kubelet** — an agent that ensures containers are running in Pods on the node,
  and communicates with the control plane. It mounts volumes, runs probes and reports
  Pod/Node status.
- **kube-proxy** — manages networking and load balancing rules for Services on the
  node (iptables, IPVS or nftables depending on configuration). Some CNIs can replace
  its data plane.
- **Container runtime** — software such as containerd or CRI-O that runs containers
  through the CRI (Container Runtime Interface).
- **Pods** — the smallest deployable units in Kubernetes. They encapsulate one or
  more containers and run on worker nodes.
- **Containers** — the actual applications or services packaged with their
  dependencies. They run inside Pods and share the Pod's network namespace.

**Why are control-plane components separate?** Each has one job and talks through
the API server rather than directly to each other. This makes the system extensible
(controllers can be added), observable (almost all state is API objects) and
resilient (components can restart without losing desired state, because etcd holds it).

#### What happens when you run `kubectl apply -f deployment.yaml`

1. `kubectl` sends the manifest to kube-apiserver (authentication → authorization →
   admission → schema validation).
2. The API server stores the object in etcd.
3. The Deployment controller notices the new Deployment and creates a ReplicaSet.
4. The ReplicaSet controller creates the desired number of Pod objects.
5. kube-scheduler sees Pods without a `nodeName` and chooses a node.
6. The kubelet on that node pulls the image, asks the runtime to create containers,
   runs probes and updates Pod status.
7. The Deployment / ReplicaSet controllers compare `status` with `spec` and keep
   reconciling if anything changes.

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
difference. That loop is the **reconciliation loop** — a control loop like a
thermostat: read current state, compare with desired state, take an action, repeat.
It is the reason a Pod that dies under a Deployment comes back without you doing
anything.

**Why not imperative commands?** Imperative actions (`kubectl run`, `docker restart`)
have no memory of intent. If the process dies, nothing knows it should be recreated.
Declarative objects make intent durable, versionable and auditable.

### Objects: metadata, spec and status

Almost every Kubernetes object has the same shape:

| Field | Meaning |
|---|---|
| `apiVersion` | API group/version of the object (e.g. `apps/v1`) |
| `kind` | Object type (`Deployment`, `Pod`, `Service`) |
| `metadata` | Name, namespace, labels, annotations, UID, resourceVersion |
| `spec` | What you want (desired state) — written by you |
| `status` | What the system observes (actual state) — written by controllers |

**Why are namespaced and cluster-scoped objects different?** Namespaces divide one
cluster into logical scopes (teams, environments). Most workload objects are
namespaced; nodes, PersistentVolumes, ClusterRoles and Namespaces are cluster-scoped.
A resource is addressed by `<type> <name>` plus its namespace context.

**Labels vs annotations:** labels are short key/value pairs used for selection
(`kubectl get pods -l app=nginx`, Service selectors, ReplicaSet selectors);
annotations are arbitrary metadata that selectors cannot use (controller config,
descriptions, checksum triggers). Selectors are how controllers find "their" Pods —
if labels and selector mismatch, a Deployment creates Pods that it then treats as
not belonging to it, or a Service ends up with no Endpoints.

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

Other workloads (StatefulSet, DaemonSet, Job, CronJob) solve different problems:
stable identity and storage, one Pod per node, and run-to-completion tasks. They are
covered in [Workloads and controllers](../../workloads/docs/03-workloads-and-controllers.md).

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

# Short names and API resources
kubectl get deploy,rs,po,svc
kubectl api-resources | head -30
```

## Steps: explore a real cluster

1. **What:** inspect control-plane and node status.
   **Why:** confirm the API server and kubelet are healthy before blaming workloads.
   **How:** ask the API server for component and node objects.

   ```bash
   kubectl cluster-info
   kubectl get nodes -o wide
   kubectl get namespaces
   ```

2. **What:** create a Deployment and inspect the object chain.
   **Why:** seeing the ownership chain explains self-healing and rollouts.
   **How:** apply a manifest, then inspect ownership labels and ownerReferences.

   ```bash
   kubectl create deployment demo-web --image=nginx:stable --replicas=2
   kubectl get deploy,rs,pods --show-labels
   kubectl get pods -l app=demo-web -o jsonpath='{.items[0].metadata.ownerReferences[0].kind}{"\n"}'
   ```

   Expected: a Deployment owns a ReplicaSet, and the ReplicaSet owns the Pods.

3. **What:** prove reconciliation.
   **Why:** Kubernetes heals drift automatically; a bare Pod does not.
   **How:** delete one managed Pod and one standalone Pod, then compare.

   ```bash
   kubectl delete pod -l app=demo-web --wait=false
   kubectl get pods -l app=demo-web -w
   # Ctrl+C once a replacement Pod appears
   ```

   The ReplicaSet creates a replacement. A bare `kubectl run temp-pod --image=nginx`
   Pod, if deleted, will not come back.

4. **What:** inspect desired vs actual status.
   **Why:** `kubectl get` gives a summary but `status` fields are the source of truth.
   **How:**

   ```bash
   kubectl get deployment demo-web -o yaml | less
   kubectl describe deployment demo-web
   ```

   Look at `spec.replicas`, `status.replicas`, `status.readyReplicas`, `status.conditions`
   and `status.observedGeneration`.

5. **What:** clean up.

   ```bash
   kubectl delete deployment demo-web
   ```

## Skeptical Q&A

**Why do we need a control plane instead of a single script?**
A script runs once and forgets. Controllers run continuously, survive restarts, and
multiple operators/tools can share the same API. The control plane is the single
source of truth for desired state.

**Why not skip the API server and let nodes talk to etcd directly?**
Only the API server writes to etcd. Going through it gives one place for
authentication, authorization, admission, validation, resourceVersion conflict
handling and watch streams. Direct etcd writes would bypass all safety checks.

**Why is etcd important for disaster recovery?**
etcd stores all cluster objects (Deployments, Services, Secrets, RBAC, etc.). Backing
up etcd is backing up the cluster's desired state; worker nodes can be recreated, but
losing etcd without a backup means recreating the cluster state.

**Why do Pods get their own IP instead of sharing the node IP and using ports?**
A Pod IP plus port gives every Pod a clean network identity, so containers can all
listen on standard ports (80, 5432) without port collisions. A CNI plugin implements
the flat Pod network; Services then provide stable virtual addresses on top.

**Why doesn't deleting a Deployment's Pod stay deleted?**
Because the Deployment keeps a ReplicaSet with `replicas: 2`. The deletion changes
actual state; the controller creates a replacement to restore desired state. To
scale down, change `spec.replicas` instead of deleting Pods.

**Why does `kubectl apply` sometimes report "unchanged" or not restart Pods?**
Applying the same manifest produces the same desired state. For ConfigMap/Secret
changes, Pods using env vars do not restart automatically — you need a rollout
restart or a checksum annotation (see [Configuration](../../configuration/docs/04-configmaps-and-secrets.md)).

**Why is the Deployment → ReplicaSet → Pod chain useful instead of Deployment
managing Pods directly?**
The ReplicaSet is a stable generation of Pods. During a rolling update the Deployment
creates a new ReplicaSet and scales old/new ReplicaSets, which gives revision history
and rollback for free.

**Why do controllers use labels/selectors instead of storing Pod names?**
Pods are ephemeral and are recreated with new names. Label selectors express "all
Pods belonging to this workload" even as identities change.

**Why are there no master nodes in newer documentation?**
"Master" was renamed "control plane" to describe the role more accurately. The
components are the same. In managed clusters (EKS/GKE/AKS) you do not see control
plane nodes at all — the provider runs them.

**When should I not use a Deployment?**
When you need stable identity/storage (StatefulSet), one Pod per node (DaemonSet), or
run-to-completion work (Job/CronJob). For simple one-off debugging, a bare Pod is
acceptable, but not for production workloads.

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
| Deployment creates Pods but then creates more endlessly | Selector does not match Pod template labels | Ensure `spec.selector.matchLabels` matches `spec.template.metadata.labels` |
| `kubectl get pods` shows `Terminating` forever | Finalizer or unresponsive node/kubelet | `kubectl describe pod`, check node health and finalizers |

## Check yourself

1. Which component stores the cluster state? — **etcd** (accessed through kube-apiserver).
2. Which component decides which node a Pod runs on? — **kube-scheduler**.
3. Which component actually starts containers on a node? — **kubelet** with the container runtime.
4. What keeps a Pod count at 3 after a Pod dies? — the **ReplicaSet controller** reconciliation loop.
5. What is the difference between `spec` and `status`? — `spec` is desired state, `status` is observed state.
6. What is the difference between a label and an annotation? — labels are selectable identity; annotations are non-selectable metadata.
7. Why is a Pod called ephemeral? — it can be deleted/replaced and gets a new name/IP; controllers recreate it.

## References

- Official docs: [Kubernetes overview](https://kubernetes.io/docs/concepts/overview/)
- Official docs: [Cluster architecture](https://kubernetes.io/docs/concepts/architecture/)
- Official docs: [Objects in Kubernetes](https://kubernetes.io/docs/concepts/overview/working-with-objects/)
- Official docs: [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)
- Official docs: [ReplicaSet](https://kubernetes.io/docs/concepts/workloads/controllers/replicaset/)
- Official docs: [Pods](https://kubernetes.io/docs/concepts/workloads/pods/)
- Related guide: [Installation and cluster lifecycle](../../installation/docs/02-installation-and-cluster-lifecycle.md) · [Workloads and controllers](../../workloads/docs/03-workloads-and-controllers.md) · [Scheduling and scaling](../../scheduling/docs/11-scheduling-scaling-availability.md)
