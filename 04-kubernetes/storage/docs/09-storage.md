# Storage: Volumes, PersistentVolumes and Claims

> **Status:** imported · **Source:** Google Docs — "K8 guide" + repo ajettesla/k8 (`Volumes/...`) · **Last tested:** — · **Applies to:** Kubernetes (minikube)
> **Files:** `04-kubernetes/storage/config/scratch-pod.yaml`, `empty-dir-deployment.yaml`, `image-volume-pod.yaml`, `pv.yaml`, `pvc.yaml`, `pod.yaml`, `host-path-pv.yaml`, `host-path-pvc.yaml`, `dynamic-pvc.yaml`, `pvc-deployment.yaml`, `storage-headless-service.yaml`, `storage-statefulset.yaml`

## Goal

Know the difference between ephemeral and persistent storage in Kubernetes, and be
able to take a PersistentVolume, claim it with a PersistentVolumeClaim, mount it into
a Pod, and reason about access modes and reclaim policies. Then go one level deeper:
understand how binding actually happens, how a StorageClass provisions volumes on
demand, why a PVC can sit `Pending` forever, and how a StatefulSet gives every replica
its own volume that survives rescheduling.

## Why this matters (problem, what breaks without it, alternatives/trade-offs)

A container's writable layer dies with the container. Restart the container and the
files it wrote are gone; delete the Pod and everything in it is gone. That is fine for
a stateless web server and fatal for a database, an upload directory, a queue's data
directory, or a sidecar that shares files with the main container.

What breaks without a storage story:

- A database Pod restarts after a node reboot and comes up with an empty data
  directory. The application "works", the data is gone.
- Two replicas of an app write to their own container filesystems and serve different
  content behind the same Service.
- A log shipper cannot see the web server's logs because each container has its own
  filesystem.
- A Deployment is rescheduled to another node and the data that was on the old node's
  disk is unreachable.

The options, with their honest trade-offs:

| Option | Survives Pod deletion | Survives node loss | Shared by many Pods | Typical use |
|---|---|---|---|---|
| Container filesystem | No | No | No | Stateless code, baked images |
| `emptyDir` | No | No | Containers in one Pod | Scratch space, caches, sidecar hand-off |
| `hostPath` | Yes (same node) | No | On that node only | Single-node labs, node agents |
| `local` PV | Yes (same node) | No | Depending on plugin | Fast local disks with node pinning |
| PVC + StorageClass | Yes | Depends on backend | Depends on access mode | Databases, queues, uploads |
| NFS / RWX CSI | Yes | Yes | Yes | Shared files, legacy apps |
| Object storage / managed DB | Yes | Yes | Yes | The default answer for most state |

The last row is not a joke: if the data matters more than the lab, a managed database
or object store is usually cheaper to operate than running stateful workloads on
Kubernetes yourself. Kubernetes storage is worth learning because you will meet it,
not because it is always the right tool.

## Prerequisites

- A running cluster — see [Installation and cluster lifecycle](../../installation/docs/02-installation-and-cluster-lifecycle.md)
- Read [Workloads](../../workloads/docs/03-workloads-and-controllers.md) for Pod and Deployment basics
- A node path you can write to (the examples use `/mnt/data` and `/data/host-path-lab`)
- For the dynamic labs: a default StorageClass. Minikube ships one (`standard`); check
  with `kubectl get sc`
- `minikube ssh` access for the hostPath lab (the path is inside the minikube VM)

## Core concepts (What + How it works; diagrams/tables; define jargon)

### The volume lifecycle

A **volume** is a directory (or block device) made available to the containers of a
Pod. Volumes are declared in `spec.volumes` and attached to a container at a path with
`volumeMounts`. The kubelet is the component that actually prepares and mounts them on
the node.

```text
                 declared in                     mounted into
Pod spec ──────────────────────────► volume ──────────────────────► container path
  spec.volumes[]        spec.containers[].volumeMounts[]
        │
        ├── ephemeral: created and destroyed with the Pod
        │     emptyDir, configMap, secret, downwardAPI, projected, image,
        │     CSI ephemeral, generic ephemeral
        │
        └── persistent: backed by something that outlives the Pod
              PVC ──binds──► PV ──backed by──► disk / NFS / cloud volume
                                ▲
                                └── created by hand (static) or by a
                                    StorageClass + CSI driver (dynamic)
```

The key sentence: **a Pod never references a PV directly.** It references a PVC, and
the cluster decides which PV satisfies that claim. That indirection is what makes
storage portable across clusters and clouds.

Two more terms used throughout:

- **Provisioning** — creating the actual storage. *Static* means an administrator
  creates the PV first. *Dynamic* means a StorageClass creates it when a PVC asks.
- **Binding** — the one-to-one association between a PVC and a PV. A PV can be bound
  to exactly one PVC at a time.

### Ephemeral volumes

Ephemeral volumes are temporary and exist only for the lifetime of the Pod. Think of
them as the Kubernetes equivalent of `/tmp` on Linux: fine for scratch data that does
not need to survive the Pod. They are typically tied to the node the Pod runs on,
although some types can retain data for as long as that node stays unchanged.

Types of ephemeral volumes:

- **`emptyDir`**
  - Starts empty when the Pod is created.
  - Shared folder among the containers of the Pod.
  - The storage comes from the node's disk (usually the kubelet base directory) or
    from RAM, depending on the configuration (`medium: Memory`).
  - Deleted when the Pod is removed. A container *crash* does not delete it; a Pod
    deletion does.
- **`configMap`, `downwardAPI`, `secret`**
  - Inject specific Kubernetes data into a Pod:
  - `configMap` — key-value pairs or configuration data
  - `downwardAPI` — metadata about the Pod or its containers
  - `secret` — sensitive information such as credentials
- **`projected`**
  - Combines several of the sources above (plus service account tokens and cluster
    trust bundles) into one directory.
- **`image`**
  - Mounts files or artifacts from a container image directly into the Pod.
- **CSI ephemeral volumes**
  - Provided by special CSI (Container Storage Interface) drivers that support
    ephemeral storage.
- **Generic ephemeral volumes**
  - Offered by storage drivers that also support persistent volumes, so ephemeral
    storage can use the same backends as persistent storage.
  - Declared as `ephemeral: { volumeClaimTemplate: ... }`: Kubernetes creates a PVC
    for the Pod's lifetime and deletes it with the Pod.

`emptyDir`, `configMap`, `downwardAPI` and `secret` are provided as **local ephemeral
storage** and are managed by the kubelet on each node. Local ephemeral storage is a
schedulable resource: a Pod that writes too much to `emptyDir` can be evicted when the
node runs out of disk.

| Type | Created from | Survives container restart | Survives Pod deletion | Shared between Pods |
|---|---|---|---|---|
| `emptyDir` | Node disk or RAM | Yes | No | No |
| `configMap` / `secret` | API objects | Yes | No | Read-only, many Pods |
| `downwardAPI` | Pod metadata | Yes | No | No |
| `projected` | Several sources | Yes | No | No |
| `image` | Container image layers | Yes | No | Read-only, many Pods |
| Generic ephemeral | PVC template | Yes | No | No |

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: scratch
spec:
  containers:
  - name: app
    image: nginx
    volumeMounts:
    - name: cache
      mountPath: /cache
  volumes:
  - name: cache
    emptyDir: {}
```

#### CSI ephemeral vs generic ephemeral

| Feature | CSI Ephemeral Volumes | Generic Ephemeral Volumes |
|---|---|---|
| Specialized functionality | Provided by external CSI drivers for unique needs | Uses features from persistent storage drivers dynamically |
| Flexibility | Highly flexible, supports unique storage scenarios | Flexible dynamic temporary storage provisioning |
| Storage backend | Defined by the CSI plugin (e.g. encrypted storage) | Any backend that supports PersistentVolumes |
| Provisioning | Managed by external CSI drivers | Dynamically provisioned via PVC templates |
| Scope | Best for specialised storage needs | Best for dynamic, temporary storage across clusters |

### Persistent volume plugins

PersistentVolume types are implemented as plugins. Kubernetes currently supports,
among others:

- `csi` — Container Storage Interface
- `fc` — Fibre Channel
- `hostPath` — a path on the host (single-node testing only; **will not work** in a
  multi-node cluster — use a `local` volume instead)
- `iscsi` — iSCSI (SCSI over IP)
- `local` — local storage devices mounted on nodes
- `nfs` — Network File System

In modern clusters almost everything new is `csi`: the in-tree plugins are being
replaced by drivers that run as Pods and are upgraded independently of Kubernetes.

### PersistentVolume and PersistentVolumeClaim

- A **PersistentVolume (PV)** is a piece of storage in the cluster. It is a resource
  in its own right, independent of any Pod, so it can be reused by different Pods over
  time.
- A **PersistentVolumeClaim (PVC)** is a *request* for storage. It specifies the size
  and access modes you need, and Kubernetes binds it to an appropriate PV.

Create the PV:

```yaml
apiVersion: v1
kind: PersistentVolume
metadata:
  name: my-pv
spec:
  capacity:
    storage: 5Gi                       # size of the volume
  accessModes:
    - ReadWriteOnce
  persistentVolumeReclaimPolicy: Retain # PV is kept after the claim is deleted
  storageClassName: manual             # must match the PVC; no dynamic provisioner
  hostPath:
    path: "/mnt/data"                  # local path for testing; use real storage in production
```

Create the claim:

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: my-pvc
spec:
  storageClassName: manual             # must match the PV
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 5Gi
```

The class name is a label, not a reserved word: `manual` is a common convention for
statically created volumes. It matters because a PVC that omits `storageClassName` on
a cluster with a default StorageClass gets that default class stamped onto it at
admission time, and then it will never bind to a class-less PV. Either give both
objects the same class, as here, or set `storageClassName: ""` on the claim to opt out
of the default.

### How a PVC binds to a PV

Binding is done by the persistent volume controller inside
`kube-controller-manager`. For every unbound PVC it looks for a PV that satisfies
**all** of these:

| Criterion | Rule |
|---|---|
| Storage class | `spec.storageClassName` must be equal. Empty matches empty, unless a default class filled it in |
| Capacity | PV `capacity.storage` must be **greater than or equal to** the PVC request |
| Access modes | The PV must support every mode the PVC asks for |
| Volume mode | `Filesystem` or `Block` must match |
| Selector | If the PVC has `spec.selector`, the PV labels must match |
| Pre-binding | If the PVC sets `spec.volumeName`, only that PV is considered |
| Claim ref | A PV already carrying `spec.claimRef` to another claim is skipped |

If a match is found, the controller sets `claimRef` on the PV and `volumeName` on the
PVC, and both go to `Bound`. If no match is found:

- and the PVC's class can provision dynamically, a new PV is created for it;
- otherwise the PVC stays `Pending` and emits an event explaining what failed.

Useful detail: the PV is usually **larger** than the request. A 5Gi request can bind a
20Gi PV, and the extra space is not available to a different claim. Request sizes
deliberately; do not create one giant PV hoping to slice it up.

### PV and PVC status

| Object | Phase | Meaning |
|---|---|---|
| PV | `Available` | Free, not bound to any claim |
| PV | `Bound` | Bound to a claim |
| PV | `Released` | The claim was deleted; the PV still holds data and a `claimRef` |
| PV | `Failed` | Automatic reclamation failed; needs manual work |
| PVC | `Pending` | Not bound yet — no matching PV or waiting for a consumer |
| PVC | `Bound` | Bound to a PV |
| PVC | `Lost` | Was bound, but the PV disappeared |

Both objects also carry finalizers:

- `kubernetes.io/pv-protection` on a PV — prevents deletion while it is bound.
- `kubernetes.io/pvc-protection` on a PVC — prevents deletion while a Pod is using it.

That second one explains a common surprise: `kubectl delete pvc my-pvc` while a Pod
still mounts it leaves the PVC in `Terminating` until the Pod goes away. It is
protection, not a hang.

### Why PV is cluster-scoped and PVC is namespace-scoped

A PV represents a real piece of infrastructure — a disk, an NFS export, a cloud
volume. It is not owned by a tenant, so it lives at cluster scope and only cluster
administrators normally create or delete it. A PVC is a tenant's *request* for
storage, so it lives in a namespace and is subject to RBAC, quotas and ownership
there. The `claimRef` on the PV records which namespaced claim reserved it, which is
also what stops two namespaces from claiming the same volume.

### Reclaim policies

The reclaim policy decides what happens to the PV when its PVC is deleted:

- **`Retain`** — the PV is not deleted. It stays available but must be cleaned up and
  reclaimed manually by an administrator. The PV moves to `Released` and keeps its
  `claimRef`; a new PVC cannot bind it until that reference is cleared or the PV is
  deleted.
- **`Delete`** — the PV and its backing storage are deleted with the PVC. This is the
  typical behaviour for dynamically provisioned cloud volumes.
- **`Recycle`** — deprecated: it scrubbed and reused the volume automatically. No
  longer recommended or used.

`Retain` is the safe default for data you care about. `Delete` is convenient and
dangerous: deleting a namespace can delete the disks inside it.

### StorageClass and dynamic provisioning

Creating PVs by hand does not scale. A **StorageClass** describes *how* to create
storage, and a CSI driver does the creating.

```yaml
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: fast
  annotations:
    storageclass.kubernetes.io/is-default-class: "true"
provisioner: csi.example.com          # the CSI driver that creates the volume
parameters:
  type: ssd
reclaimPolicy: Delete
allowVolumeExpansion: true
volumeBindingMode: WaitForFirstConsumer
```

| Field | What it controls |
|---|---|
| `provisioner` | Which CSI driver (or legacy in-tree provisioner) creates the volume |
| `parameters` | Driver-specific settings: disk type, IOPS, encryption, filesystem |
| `reclaimPolicy` | `Delete` or `Retain` for volumes this class creates |
| `allowVolumeExpansion` | Whether PVCs of this class can be grown later |
| `volumeBindingMode` | `Immediate` or `WaitForFirstConsumer` |
| `mountOptions` | Extra mount flags passed to the node |

**Default StorageClass.** A class annotated
`storageclass.kubernetes.io/is-default-class: "true"` is applied to any PVC that omits
`storageClassName`. If several classes claim to be default, Kubernetes uses the most
recently created one — a good reason to have exactly one.

Minikube's default class is called `standard` and uses the
`k8s.io/minikube-hostpath` provisioner, which creates directories inside the minikube
VM. It is a lab convenience, not durable storage.

**Volume binding mode.**

- `Immediate` — the volume is provisioned as soon as the PVC is created. Fine for
  storage that is reachable from every node (NFS, some cloud volumes).
- `WaitForFirstConsumer` — provisioning waits until a Pod uses the claim, so the
  scheduler can pick a node first and the volume can be created in the right zone or
  on the right node. This is why a brand-new PVC can legitimately sit `Pending` with
  no error: nothing is wrong, it is waiting for a consumer.

Inspect the real thing rather than trusting a guide:

```bash
kubectl get sc
kubectl get sc standard -o yaml
```

The second command shows the provisioner, `reclaimPolicy`, `volumeBindingMode` and
whether `allowVolumeExpansion` is set on your cluster.

### CSI in one paragraph

The **Container Storage Interface** is a gRPC API between Kubernetes and storage
vendors. A CSI driver ships as a DaemonSet (node plugin: mount the volume on the node)
plus a Deployment (controller plugin: create/delete/attach/snapshot volumes). The
kubelet talks to the node plugin over a Unix socket; the external-provisioner,
external-attacher and external-resizer sidecars talk to the controller plugin. Because
the driver is separate from Kubernetes, you upgrade storage without upgrading the
cluster, and the same driver works on any conformant distribution.

### Access modes

Access modes define how a volume may be mounted and how multiple Pods may use it:

| Mode | Short | Meaning |
|---|---|---|
| `ReadWriteOnce` | RWO | Mounted read-write by a **single node**. Multiple Pods on that same node can use it |
| `ReadOnlyMany` | ROX | Mounted read-only by many nodes/Pods |
| `ReadWriteMany` | RWX | Mounted read-write by many nodes/Pods simultaneously |
| `ReadWriteOncePod` | RWOP | Mounted by a **single Pod** only — other Pods, even on the same node, cannot use it |

`ReadWriteOncePod` is the strictest mode and is only supported by certain volume
types/drivers.

Two warnings that save hours:

1. RWO is **node-level**, not Pod-level. Two Pods on the same node can both mount the
   same RWO volume, which is why "it worked on my single-node minikube" is not proof
   that a multi-replica Deployment is safe.
2. Access modes are enforced by the volume plugin, not by the scheduler. A plugin that
   cannot do RWX will simply fail to mount, or the PVC will stay `Pending` because no
   PV advertises the mode.

### volumeMode: Filesystem vs Block

| Mode | What the container sees | How it is mounted |
|---|---|---|
| `Filesystem` (default) | A directory | `volumeMounts` with `mountPath` |
| `Block` | A raw block device | `volumeDevices` with `devicePath` |

Block mode skips the filesystem layer, which is what databases that manage their own
storage engine want. It requires a CSI driver that supports raw block and a container
that can handle a device node. Most labs and most apps want the default.

### StatefulSets: stable storage and identity

A Deployment treats Pods as interchangeable: any replica can serve any request, and
none of them owns a particular volume. A **StatefulSet** is the opposite — it gives
each replica a stable ordinal, a stable DNS name and (optionally) its own volume:

```text
StatefulSet storage-web (replicas: 2), headless Service storage-web
  storage-web-0  ── PVC data-storage-web-0 ── PV
  storage-web-1  ── PVC data-storage-web-1 ── PV

DNS: storage-web-0.storage-web.default.svc.cluster.local
     storage-web-1.storage-web.default.svc.cluster.local
```

`volumeClaimTemplates` is a PVC template. For every replica the StatefulSet creates
`<template-name>-<statefulset-name>-<ordinal>`. Delete and recreate the Pod and it
reattaches the same PVC, on whichever node it lands — that is the "stable storage"
part. The headless Service (`clusterIP: None`) is what provides the stable network
identity; without it the Pods still get volumes but not stable DNS names.

When you scale down or delete the StatefulSet, the PVCs are **kept** by default:
`persistentVolumeClaimRetentionPolicy` defaults to `whenScaled: Retain` and
`whenDeleted: Retain`. This is deliberate — scaling down a database should not delete
its disk. Cleanup is manual. See
[Workloads and controllers](../../workloads/docs/03-workloads-and-controllers.md) for the controller
basics behind StatefulSets.

### Growing and snapshotting volumes

**Expansion.** A PVC can be grown, never shrunk:

1. The StorageClass must set `allowVolumeExpansion: true`.
2. Patch the PVC's `spec.resources.requests.storage` to a larger value.
3. The driver grows the backend volume. For filesystem volumes the kubelet usually
   finishes the filesystem resize when the Pod is next started (some drivers do it
   online).

Shrinking is not supported because it would mean truncating a filesystem in use. To
shrink, create a new smaller PVC and copy the data.

**Snapshots.** Snapshots are a CSI feature exposed through CRDs installed by the
external-snapshotter project: `VolumeSnapshotClass`, `VolumeSnapshot` and
`VolumeSnapshotContent`. A `VolumeSnapshot` captures a volume; a new PVC can then be
created with a `dataSource` pointing at the snapshot. Two caveats: the snapshot lives
in the same backend and failure domain as the volume (it is not a backup), and
application consistency is your problem — quiesce the database or use its own backup
mechanism.

### hostPath, local and NFS caveats

| Backend | Works on multi-node | Data safety | When to use |
|---|---|---|---|
| `hostPath` | No — path exists only on one node | Node disk failure or node replacement loses it | Single-node labs, node-level agents (log collectors, CNI) |
| `local` PV | Yes, but pinned via node affinity | Same as hostPath; no replication | Fast local SSD with an app that replicates itself |
| NFS | Yes | Depends on the server; single point of failure unless HA | Shared files, RWX, legacy apps |
| CSI (cloud) | Yes | Depends on the provider; volumes are zonal | The production default |

`hostPath` is also a security risk: a Pod that can mount an arbitrary host path can
read or write the node's filesystem, including kubelet credentials. Do not expose
hostPath volumes to tenants you do not trust.

## Steps

Each step states what you do, why it matters, and how to tell it worked. Commands
assume you are in the repository root; adjust the `-f` paths if you are elsewhere.

### 1. Two kinds of volumes

There are two types of volumes in Kubernetes:

- **Ephemeral volumes** — exist only for the lifetime of the Pod
- **Persistent volumes** — outlive the Pod

> **Note:** volumes are a large topic; the material here covers the core types,
> PV/PVC binding, access modes and reclaim policies.

**Why:** almost every storage bug is really a question of "which of these two did I
pick?" A Pod that loses data on restart almost always mounted an ephemeral volume.

### 2. Ephemeral volumes with emptyDir

**What:** run a Pod with an `emptyDir` shared by two containers.
**Why:** it is the simplest way to see a volume that is shared inside a Pod but dies
with it.

```bash
kubectl apply -f 04-kubernetes/storage/config/scratch-pod.yaml
kubectl get pod scratch
kubectl exec scratch -- sh -c 'echo hello > /cache/proof.txt'
kubectl exec scratch -- cat /cache/proof.txt
```

Expected result: the Pod is `Running` and the second command prints `hello`. Delete
and recreate the Pod and the file is gone — that is the ephemeral part.

### 3. emptyDir in a Deployment: one volume per replica

**What:** run two replicas that mount an `emptyDir` at the nginx document root.
**Why:** it shows that an `emptyDir` belongs to a *Pod*, not to a Deployment. Each
replica gets a fresh, separate directory.

```bash
kubectl apply -f 04-kubernetes/storage/config/empty-dir-deployment.yaml
kubectl get pods -l app=story-app -o wide
kubectl exec deploy/story-app -- sh -c 'echo "pod A" > /usr/share/nginx/html/index.html'
kubectl port-forward svc/story-app 8080:80
```

Expected result: `curl http://localhost:8080` returns either `pod A` or nginx's
default page, depending on which replica the Service picks. Refresh a few times and
the content changes because the replicas do not share storage. That inconsistency is
the bug this lab is meant to make obvious.

### 4. ConfigMap, Secret, downwardAPI and projected volumes

**What:** inject configuration and metadata as files instead of baking them into the
image.
**Why:** it separates configuration from the image and keeps credentials out of
`docker build`.

A minimal example — no file needed, apply it from stdin:

```bash
kubectl create configmap app-config --from-literal=mode=production
kubectl run config-demo --image=nginx:1.27 --dry-run=client -o yaml \
  --overrides='{"spec":{"containers":[{"name":"config-demo","image":"nginx:1.27","volumeMounts":[{"name":"cfg","mountPath":"/etc/app"}]}],"volumes":[{"name":"cfg","configMap":{"name":"app-config"}}]}}' \
  | kubectl apply -f -
kubectl exec config-demo -- cat /etc/app/mode
```

Expected result: `production`. Each key in the ConfigMap becomes a file. Secrets work
the same way (values are base64-encoded in the API, not encrypted at rest by default).
`downwardAPI` exposes Pod fields such as the Pod name or its resource limits;
`projected` merges several sources into one directory.

One caveat worth remembering: ConfigMap and Secret volumes are updated when the object
changes (with a delay), **except** when mounted with `subPath`. A `subPath` mount is
not refreshed, which is a classic "I updated the config and nothing happened" cause.

### 5. Image volumes

**What:** mount the contents of an image as a read-only volume.
**Why:** it lets you ship data (ML models, static assets, migration scripts) as an
OCI artifact instead of rebuilding the application image.

```bash
kubectl apply -f 04-kubernetes/storage/config/image-volume-pod.yaml
kubectl get pod image-volume
kubectl exec image-volume -- ls -l /volume
```

Expected result: the Pod runs and `/volume` contains the files from
`quay.io/crio/artifact:v1`. If the API server rejects the manifest with an unknown
`image` field, your cluster predates the feature — image volumes are alpha in v1.31
and beta (on by default) from v1.33. Check `kubectl version` and skip this lab on older
clusters; nothing later depends on it.

### 6. Create a static PV and PVC

**What:** create a PV by hand and bind a claim to it.
**Why:** this is the mechanism every dynamic provisioner automates. Seeing it once
makes the automation legible.

```bash
kubectl apply -f 04-kubernetes/storage/config/pv.yaml
kubectl apply -f 04-kubernetes/storage/config/pvc.yaml
kubectl get pv,pvc
```

A PVC binds to a PV that satisfies its request (capacity at least as large, matching
access modes). Both objects then show `Bound`.

If the PVC stays `Pending`, read the event before changing anything:

```bash
kubectl describe pvc my-pvc
kubectl get events --field-selector involvedObject.name=my-pvc
```

Expected result: `kubectl get pvc` shows `my-pvc` as `Bound` with `VOLUME my-pv`.
`kubectl get pv` shows `my-pv` as `Bound` with a `CLAIM` of `default/my-pvc`.

### 7. Mount the volume into a Pod

**What:** reference the PVC from a Pod and mount it at the nginx document root.
**Why:** the PV/PVC pair does nothing until a Pod consumes it; this is the last link
in the chain.

Create a Pod that references the PVC — this is what lets the Pod actually use the
storage:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: my-pod
spec:
  containers:
  - name: my-container
    image: nginx
    volumeMounts:
    - mountPath: "/usr/share/nginx/html"  # where the volume appears in the container
      name: my-volume                    # must match the volume name below
  volumes:
  - name: my-volume
    persistentVolumeClaim:
      claimName: my-pvc
```

The Pod references the **claim**, not the volume. That indirection is the point: the
workload asks for "5Gi, read-write" and the cluster decides which PV provides it.

```bash
kubectl apply -f 04-kubernetes/storage/config/pod.yaml
kubectl get pod my-pod
kubectl describe pod my-pod | sed -n '/Volumes:/,/Events:/p'
```

Expected result: the Pod is `Running`; the `Volumes:` section names `my-volume` and
shows the claim `my-pvc`; the Events show a successful mount, not a `FailedMount`.

### 8. Watch the binding and the phases

**What:** inspect the link from both sides.
**Why:** when something is stuck, these four fields tell you which side is wrong.

```bash
kubectl get pvc my-pvc -o jsonpath='{.spec.volumeName}{"\n"}'
kubectl get pv my-pv -o jsonpath='{.spec.claimRef}{"\n"}'
kubectl get pv my-pv -o jsonpath='{.status.phase}{"\n"}'
kubectl get pvc my-pvc -o jsonpath='{.status.phase}{"\n"}'
```

Expected result: the PVC names `my-pv`, the PV's `claimRef` names
`default/my-pvc`, and both phases are `Bound`. The `claimRef` is the reverse pointer
that makes the binding one-to-one.

### 9. Access modes and volumeMode in practice

**What:** read the modes off the objects and see how they are declared.
**Why:** access modes are the most misunderstood field in storage, and the default
(`Filesystem` + `ReadWriteOnce`) is not suitable for every workload.

```bash
kubectl get pv my-pv -o jsonpath='{.spec.accessModes}{" "}{.spec.volumeMode}{"\n"}'
kubectl get pvc my-pvc -o jsonpath='{.spec.accessModes}{" "}{.spec.volumeMode}{"\n"}'
```

Expected result: both print `["ReadWriteOnce"] Filesystem`. To try `ReadWriteOncePod`,
copy the PVC, change `accessModes` to `ReadWriteOncePod`, and create two Pods that
mount it — the second one fails to schedule with an event saying the volume is already
in use by another Pod. Not every driver supports it, so a `Pending` claim is a valid
outcome and a driver limitation, not a mistake in your YAML.

### 10. Reclaim policy: what happens when the PVC is deleted

**What:** delete the Pod, then the PVC, and watch the PV.
**Why:** this is the difference between "my data is safe" and "my data was deleted by
a cleanup script".

```bash
kubectl delete pod my-pod
kubectl delete pvc my-pvc
kubectl get pv my-pv
```

Expected result: with `persistentVolumeReclaimPolicy: Retain` (the value in
`pv.yaml`), the PV moves to `Released`, keeps its `claimRef` to the deleted claim, and
the data stays in `/mnt/data` on the node. A new PVC will **not** bind to it while
that stale reference exists.

Recover it deliberately:

```bash
# Clear the stale claim reference so the PV becomes Available again
kubectl patch pv my-pv -p '{"spec":{"claimRef":null}}'
kubectl get pv my-pv
```

Expected result: `Available`. Recreate the claim and Pod, and the old files are still
there. If the policy had been `Delete`, the PV and its backing storage would already
be gone.

### 11. Dynamic provisioning with the default StorageClass

**What:** create a PVC that names no StorageClass and let the cluster provision it.
**Why:** this is how storage works in every real cluster; hand-written PVs are the
exception.

```bash
kubectl get sc
kubectl apply -f 04-kubernetes/storage/config/dynamic-pvc.yaml
kubectl get pvc dynamic-pvc
```

Expected result: `kubectl get sc` lists a class with `(default)` next to it (on
minikube: `standard`). The PVC is either `Bound` immediately, or `Pending` with no
error because the class uses `WaitForFirstConsumer` — provisioning waits for a Pod.
Check which one you have:

```bash
kubectl get sc standard -o jsonpath='{.volumeBindingMode}{"\n"}'
```

If it prints `WaitForFirstConsumer`, create a consumer and watch the claim bind:

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: dynamic-consumer
spec:
  containers:
  - name: app
    image: nginx:1.27
    volumeMounts:
    - name: data
      mountPath: /data
  volumes:
  - name: data
    persistentVolumeClaim:
      claimName: dynamic-pvc
EOF
kubectl get pvc dynamic-pvc
kubectl get pv
```

Expected result: the PVC becomes `Bound` and a new PV appears whose name starts with
`pvc-` (the provisioner generated it) and whose reclaim policy comes from the class.
Nothing was created by hand.

### 12. A PVC that never binds

**What:** request a StorageClass that does not exist.
**Why:** this is the fastest way to recognise the most common `Pending` cause, and to
practise reading events instead of guessing.

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: no-such-class
spec:
  storageClassName: does-not-exist
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 1Gi
EOF
kubectl get pvc no-such-class
kubectl describe pvc no-such-class
```

Expected result: the PVC stays `Pending` and the event says something like
`storageclass.storage.k8s.io "does-not-exist" not found` — the claim is not broken,
the class is missing. Delete it before moving on:

```bash
kubectl delete pvc no-such-class
```

The same lesson applies to a cluster with **no default StorageClass**: every PVC that
omits `storageClassName` stays `Pending` with `no persistent volumes available for
this claim and no storage class is set`.

### 13. hostPath PV: the corrected repo lab

**What:** bind a PV to a directory on the node and prove the data is on the node.
**Why:** it is the clearest demonstration of where `hostPath` data actually lives, and
of why it cannot survive the node.

The upstream repo manifests had four defects that are worth recognising:
`hostpath` instead of `hostPath`, `DirectoryorCreate` instead of `DirectoryOrCreate`,
a fractional size (`0.1Gi`), and a duplicated `accessModes` key in the PVC. The
corrected versions are `host-path-pv.yaml` and `host-path-pvc.yaml`.

```bash
kubectl apply -f 04-kubernetes/storage/config/host-path-pv.yaml
kubectl apply -f 04-kubernetes/storage/config/host-path-pvc.yaml
kubectl get pv host-path-pv
kubectl get pvc host-path-pvc
```

Expected result: both `Bound`. The PV has `storageClassName: manual`, and the PVC
requests the same class — if the PVC omitted the class, the default class would be
stamped on it and it would never bind to this PV.

Mount it and write a file:

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: host-path-pod
spec:
  containers:
  - name: app
    image: nginx:1.27
    volumeMounts:
    - name: data
      mountPath: /data
  volumes:
  - name: data
    persistentVolumeClaim:
      claimName: host-path-pvc
EOF
kubectl exec host-path-pod -- sh -c 'echo from-the-pod > /data/proof.txt'
```

Now look at the node, not the Pod:

```bash
minikube ssh -- sudo cat /data/host-path-lab/proof.txt
```

Expected result: `from-the-pod`. The file is on the minikube VM's filesystem. On a
real multi-node cluster this path exists on exactly one node, and a Pod scheduled
elsewhere cannot see it — that is why `hostPath` is a lab tool, not a storage design.

### 14. A Deployment backed by a PVC

**What:** run an app whose document root is a PVC, then delete the Pod and watch the
data survive.
**Why:** this is the pattern the repo's `persistance-vol-claims.yaml` was reaching
for, with the invalid `PersistentVolumeClaim: host-pvc` volume syntax fixed.

```bash
kubectl apply -f 04-kubernetes/storage/config/pvc-deployment.yaml
kubectl get pvc pvc-app-data
kubectl get pods -l app=pvc-app
```

Expected result: the PVC is `Bound` (dynamically provisioned by the default class)
and one Pod is `Running`. Write a page, then destroy the Pod:

```bash
kubectl exec deploy/pvc-app -- sh -c 'echo persisted > /usr/share/nginx/html/index.html'
kubectl delete pod -l app=pvc-app
kubectl wait --for=condition=Ready pod -l app=pvc-app --timeout=120s
kubectl exec deploy/pvc-app -- cat /usr/share/nginx/html/index.html
```

Expected result: `persisted`. The replacement Pod mounted the same claim.

Do not scale this Deployment up on a multi-node cluster: the claim is
`ReadWriteOnce`, so a second Pod on another node cannot mount it and stays `Pending`.
That constraint is what StatefulSets and per-Pod claims solve.

### 15. StatefulSet with volumeClaimTemplates

**What:** give every replica its own PVC and a stable DNS name.
**Why:** it is the standard shape for databases and any workload where replica 0 and
replica 1 must not share a disk.

Apply the headless Service first — the StatefulSet references it by name:

```bash
kubectl apply -f 04-kubernetes/storage/config/storage-headless-service.yaml
kubectl apply -f 04-kubernetes/storage/config/storage-statefulset.yaml
kubectl get pods -l app=storage-web
kubectl get pvc -l app=storage-web
```

Expected result: Pods `storage-web-0` and `storage-web-1`, created in order, and PVCs
`data-storage-web-0` and `data-storage-web-1`, both `Bound`. Each Pod's DNS name is
`<pod>.<service>.<namespace>.svc.cluster.local`; check it from a temporary Pod:

```bash
kubectl run dns-test --rm -it --image=busybox:1.36 --restart=Never -- \
  nslookup storage-web-0.storage-web
```

Write something that identifies the replica, delete the Pod, and read it back:

```bash
kubectl exec storage-web-0 -- sh -c 'echo "I am storage-web-0" > /usr/share/nginx/html/index.html'
kubectl delete pod storage-web-0
kubectl wait --for=condition=Ready pod/storage-web-0 --timeout=120s
kubectl exec storage-web-0 -- cat /usr/share/nginx/html/index.html
```

Expected result: `I am storage-web-0`. The new Pod reattached
`data-storage-web-0`, because the PVC name is derived from the ordinal.

Now prove the retention default:

```bash
kubectl scale statefulset storage-web --replicas=1
kubectl get pvc -l app=storage-web
kubectl delete statefulset storage-web
kubectl get pvc -l app=storage-web
```

Expected result: after scaling down, `data-storage-web-1` still exists (unused but
present). After deleting the StatefulSet, **both** PVCs still exist. That is
`persistentVolumeClaimRetentionPolicy` defaulting to `Retain`; deleting a StatefulSet
is not a data-deletion command. Clean up explicitly when you mean it:

```bash
kubectl delete pvc -l app=storage-web
kubectl delete service storage-web
```

### 16. Expanding a PVC

**What:** grow a bound claim.
**Why:** running out of disk is routine, and knowing whether your class supports
expansion decides whether you can fix it in place.

```bash
kubectl get sc standard -o jsonpath='{.allowVolumeExpansion}{"\n"}'
kubectl patch pvc pvc-app-data -p '{"spec":{"resources":{"requests":{"storage":"2Gi"}}}}'
kubectl get pvc pvc-app-data
kubectl describe pvc pvc-app-data | sed -n '/Events:/,$p'
```

Expected result: if the class allows expansion, the PVC's `CAPACITY` grows to `2Gi`
(possibly after the Pod restarts, depending on the driver). If it does not, the event
explains that the provisioner cannot resize, and the request is rejected — the claim
keeps its old size. Minikube's hostpath provisioner is a lab provisioner; do not be
surprised if expansion is not supported there.

You cannot shrink a PVC. Plan capacity upward, and copy data to a smaller claim if you
really need to.

### 17. Snapshots (conceptual)

**What:** check whether the snapshot API is available, and understand what it buys you.
**Why:** snapshots are the standard way to clone or roll back a volume, but they are
not backups.

```bash
kubectl get volumesnapshotclass
kubectl get crd | grep snapshot
```

Expected result on a stock minikube: `the server doesn't have a resource type
"volumesnapshotclass"` — the external-snapshotter CRDs are not installed by default.
On a cluster that has them, a `VolumeSnapshot` references a PVC and a
`VolumeSnapshotClass`; restoring means creating a new PVC with:

```yaml
dataSource:
  kind: VolumeSnapshot
  name: my-snapshot
  apiGroup: snapshot.storage.k8s.io
```

Keep the caveat in mind: the snapshot lives in the same storage backend, so losing the
backend loses the snapshot too. Copy snapshots to another system if they are your
backup.

## Skeptical Q&A

**1. I asked for 5Gi and the PV is 20Gi. Do I get 20Gi?**
No. The claim is capped at its request; the PV's extra capacity is stranded for other
claims. Binding does not merge or share a PV — one PV serves exactly one PVC.

**2. My PVC is `Pending` but `kubectl get pv` shows a free 10Gi volume. Why?**
One of the binding criteria does not match: class (very common — the default class got
stamped on the PVC, or the PV has `storageClassName: manual`), access mode,
`volumeMode`, capacity, or the PVC's selector. `kubectl describe pvc` names the reason.
Also check whether the PV still has a `claimRef` from a previous claim.

**3. Is `ReadWriteOnce` "one Pod"?**
No. It is one **node**. Several Pods on the same node can mount the same RWO volume.
If you need genuinely one Pod, use `ReadWriteOncePod`. This distinction is why
single-node minikube hides multi-replica storage bugs.

**4. I deleted the PVC and the PV is still there but unusable. Why?**
The reclaim policy is `Retain`. The PV moved to `Released` and kept a `claimRef` to the
deleted claim, so no new claim can bind it. Either delete the PV and recreate it, or
clear the reference with
`kubectl patch pv <name> -p '{"spec":{"claimRef":null}}'` if you want to keep the data.

**5. Why did my data disappear after `kubectl delete pod`?**
The Pod was writing to its container filesystem or an `emptyDir`, not to a PVC. Both
are Pod-scoped. `emptyDir` survives a container restart but not Pod deletion, and the
container filesystem survives neither.

**6. Can I use `hostPath` in production?**
Not for application data. It pins data to one node, bypasses scheduling, has no
replication, and is a privilege-escalation risk. Use a CSI driver; if you need local
disks, use a `local` PV with node affinity and let the application replicate.

**7. Scaling my Deployment to three replicas with one RWO claim left two Pods Pending. Why?**
The claim can be mounted read-write on only one node. Replicas that land elsewhere
cannot attach it. Options: one replica, an RWX backend, or a StatefulSet with a PVC
per replica. Scaling down is not the fix — it hides the design problem.

**8. Deleting a StatefulSet deleted my Pods but not the disks. Is that a bug?**
No, it is the default. `persistentVolumeClaimRetentionPolicy` keeps PVCs on scale-down
and on deletion (`Retain`/`Retain`). Deleting data is a separate, explicit action.

**9. Why is my PVC stuck in `Terminating`?**
The `kubernetes.io/pvc-protection` finalizer is waiting for the Pods that mount it to
go away. Delete or reschedule those Pods; the PVC then disappears. Do not remove
finalizers by hand unless you enjoy corrupted state.

**10. Can I shrink a PVC?**
No. Kubernetes only supports growth. Create a new smaller claim and copy the data.

**11. Is a volume snapshot a backup?**
Usually not. It lives in the same storage system and failure domain, and it may be
crash-consistent rather than application-consistent. Treat it as a fast rollback
point, and keep real backups elsewhere.

**12. Why does a brand-new PVC sit `Pending` with no error event?**
Its StorageClass uses `volumeBindingMode: WaitForFirstConsumer`. Provisioning waits
until a Pod is scheduled, so the volume can be created in the right zone or node. The
claim binds as soon as a consumer exists.

## Verify

> If you ran the reclaim-policy lab (step 10), the static PV is `Released` and its
> claim is gone. Clear the stale reference before reusing it:
> `kubectl patch pv my-pv -p '{"spec":{"claimRef":null}}'`.

```bash
# PV and PVC exist and are bound to each other
kubectl get pv
kubectl get pvc

# The Pod is running with the volume mounted
kubectl get pod my-pod

# Write into the volume from inside the container
kubectl exec -it my-pod -- sh -c 'echo hello > /usr/share/nginx/html/index.html'

# Read it back, and confirm the file is visible on the node path
kubectl exec -it my-pod -- cat /usr/share/nginx/html/index.html
```

Expected result: `kubectl get pvc` shows `STATUS Bound` and a `VOLUME` column naming
`my-pv`; the write/read round-trip returns `hello`.

To prove persistence, delete and recreate the Pod — with a bound PV the data is still
there:

```bash
kubectl delete pod my-pod
kubectl apply -f 04-kubernetes/storage/config/pod.yaml
kubectl exec -it my-pod -- cat /usr/share/nginx/html/index.html
```

The wider checklist for this guide:

```bash
# Which class is default, and what can it do?
kubectl get sc
kubectl get sc standard -o yaml | grep -E 'provisioner|reclaimPolicy|volumeBindingMode|allowVolumeExpansion'

# Binding in both directions
kubectl get pvc -o wide
kubectl get pv -o wide

# StatefulSet storage and identity
kubectl get statefulset storage-web
kubectl get pvc -l app=storage-web
kubectl get endpoints storage-web

# Finalizers, when something will not delete
kubectl get pvc -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.metadata.finalizers}{"\n"}{end}'
```

Expected result: the default class is visible with its provisioner, every PVC the labs
created is `Bound`, the StatefulSet has one PVC per replica, and the headless Service
has endpoints for each Pod.

## Troubleshooting

| Symptom | Likely cause | Diagnose | Fix |
|---|---|---|---|
| PVC stuck in `Pending` | No PV large enough / matching access mode, and no default StorageClass | `kubectl describe pvc my-pvc` for the event; create a matching PV or a StorageClass | Create a matching PV, install a default StorageClass, or fix the class name |
| PVC `Pending`, event `storageclass ... not found` | Typo in `storageClassName`, or the class was never created | `kubectl get sc` | Correct the name or create the class |
| PVC `Pending`, no events, class uses `WaitForFirstConsumer` | Waiting for a Pod to consume it | `kubectl get sc <name> -o jsonpath='{.volumeBindingMode}'` | Create the consuming Pod; this is normal |
| PVC `Pending` with `no persistent volumes available ... and no storage class is set` | Cluster has no default StorageClass and the PVC omits the class | `kubectl get sc` | Set `storageClassName` explicitly or mark a class default |
| PV stuck in `Available` | Claim requests more than the PV offers, or modes differ | Compare `capacity` and `accessModes` on both objects | Resize the request (smaller) or create a suitable PV |
| PV `Released` and not reusable | `Retain` policy after the PVC was deleted | `kubectl get pv <name> -o jsonpath='{.spec.claimRef}'` | Delete the PV and recreate it, or clear `claimRef` to reuse the data |
| PVC `Terminating` forever | `pvc-protection` finalizer; a Pod still mounts it | `kubectl get pods -o json \| grep <pvc-name>` | Delete the Pods using it; never strip the finalizer casually |
| Pod stuck `ContainerCreating` with a volume error | Volume not bound, or the node cannot reach the backend | `kubectl describe pod my-pod` → check the volume events | Fix the claim/backend; check CSI driver Pods in `kube-system` |
| Pod `Pending`, event `node(s) had volume node affinity conflict` | The PV is pinned to a node/zone the Pod cannot use | `kubectl get pv <name> -o yaml` → `nodeAffinity` | Schedule into the right zone, or use a topology-aware StorageClass |
| `Multi-Attach error` on a second Pod | RWO volume already attached to another node | `kubectl describe pod` events | Keep one replica, or use RWX / per-Pod claims |
| Data disappears with the Pod | Using an `emptyDir` or the container filesystem instead of a PVC | `kubectl get pod -o yaml` → `volumes` | Mount a `persistentVolumeClaim` volume |
| Data disappears when the PVC is deleted | Reclaim policy `Delete` | `kubectl get pv <name> -o jsonpath='{.spec.persistentVolumeReclaimPolicy}'` | Use `Retain` for data you care about, and back it up |
| PVC resize rejected | StorageClass has `allowVolumeExpansion: false` (or no resizer) | `kubectl describe pvc` events | Use an expandable class; otherwise migrate to a larger claim |
| StatefulSet Pods `Pending` after scale-up | No default StorageClass, so the generated PVCs cannot bind | `kubectl get pvc` | Install a default class or set `storageClassName` in the template |
| `hostPath` works on Minikube but not on a real cluster | `hostPath` is node-local and single-node only | `kubectl get pod -o wide` shows the node | Use a `local` PV with node affinity, NFS, or a CSI driver |
| `image` volume rejected by the API server | Cluster version predates image volumes | `kubectl version` | Skip the lab, or upgrade to a release where the feature is enabled |

## Check yourself

1. **What is the difference between a PV and a PVC?**
   A PV is the actual cluster-scoped storage resource; a PVC is a namespaced request
   for storage that binds to a PV.

2. **Which component binds a PVC to a PV, and what does it compare?**
   The persistent volume controller in `kube-controller-manager`; it compares class,
   capacity, access modes, volume mode, selector and any pre-binding.

3. **A Pod asks for a PVC. Does it need to know which PV it got?**
   No. It references the claim name; the binding is transparent and can change between
   clusters.

4. **Why can a `ReadWriteOnce` volume break a three-replica Deployment?**
   RWO allows mounting on one node only, so replicas scheduled on other nodes cannot
   attach it and stay `Pending`.

5. **What happens to a PV with `Retain` when its PVC is deleted?**
   It becomes `Released`, keeps its data and a `claimRef`, and needs manual cleanup or
   a cleared `claimRef` before reuse.

6. **Why does a dynamic PVC sometimes stay `Pending` with no error?**
   Its StorageClass uses `WaitForFirstConsumer`, so provisioning waits for a Pod to be
   scheduled.

7. **What does a StatefulSet's `volumeClaimTemplates` create, and what are the PVCs named?**
   One PVC per replica, named `<template>-<statefulset>-<ordinal>`, for example
   `data-storage-web-0`.

8. **Deleting a StatefulSet: what happens to its PVCs by default?**
   They are retained. `persistentVolumeClaimRetentionPolicy` defaults to `Retain` for
   both scale-down and deletion.

## References

- Official docs: [Volumes](https://kubernetes.io/docs/concepts/storage/volumes/)
- Official docs: [Ephemeral volumes](https://kubernetes.io/docs/concepts/storage/ephemeral-volumes/)
- Official docs: [Persistent Volumes](https://kubernetes.io/docs/concepts/storage/persistent-volumes/)
- Official docs: [Configure a Pod to use a PersistentVolume for storage](https://kubernetes.io/docs/tasks/configure-pod-container/configure-persistent-volume-storage/)
- Official docs: [Storage Classes](https://kubernetes.io/docs/concepts/storage/storage-classes/)
- Official docs: [Dynamic Volume Provisioning](https://kubernetes.io/docs/concepts/storage/dynamic-provisioning/)
- Official docs: [Changing the access mode for a PersistentVolumeClaim](https://kubernetes.io/docs/concepts/storage/persistent-volumes/#changing-the-access-mode-for-a-persistentvolumeclaim)
- Official docs: [Volume expansion](https://kubernetes.io/docs/concepts/storage/persistent-volumes/#expanding-persistent-volumes-claims)
- Official docs: [Volume Snapshots](https://kubernetes.io/docs/concepts/storage/volume-snapshots/)
- Official docs: [CSI volume drivers](https://kubernetes.io/docs/concepts/storage/volumes/#csi)
- Official docs: [StatefulSets](https://kubernetes.io/docs/concepts/workloads/controllers/statefulset/)
- Official docs: [Image volumes](https://kubernetes.io/docs/concepts/storage/volumes/#image)
- Minikube docs: [Storage](https://minikube.sigs.k8s.io/docs/handbook/persistent_volumes/)
- Source repo: [ajettesla/k8 — Volumes](https://github.com/ajettesla/k8/tree/master/Volumes)
- Related guide: [Workloads and controllers](../../workloads/docs/03-workloads-and-controllers.md) · [Architecture](../../architecture/docs/01-architecture.md)
