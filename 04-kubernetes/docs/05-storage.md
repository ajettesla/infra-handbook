# Storage: Volumes, PV and PVC

> **Status:** imported · **Source:** Google Docs — "K8 guide" · **Last tested:** — · **Applies to:** Kubernetes (minikube)
> **Files:** `04-kubernetes/configs/storage/` (PV, PVC, Pod, emptyDir)

## Goal

Know the difference between ephemeral and persistent storage in Kubernetes, and be
able to take a PersistentVolume, claim it with a PersistentVolumeClaim, mount it into
a Pod, and reason about access modes and reclaim policies.

## Prerequisites

- A running cluster — see [Installation with Minikube](02-installation-minikube.md)
- Read [Workloads](03-workloads.md) for Pod and Deployment basics
- A node path you can write to (the examples use `/mnt/data`)

## Steps

### 1. Two kinds of volumes

There are two types of volumes in Kubernetes:

- **Ephemeral volumes** — exist only for the lifetime of the Pod
- **Persistent volumes** — outlive the Pod

> **Note:** volumes are a large topic; the material here covers the core types,
> PV/PVC binding, access modes and reclaim policies.

### 2. Ephemeral volumes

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
- **`configMap`, `downwardAPI`, `secret`**
  - Inject specific Kubernetes data into a Pod:
  - `configMap` — key-value pairs or configuration data
  - `downwardAPI` — metadata about the Pod or its containers
  - `secret` — sensitive information such as credentials
- **`image`**
  - Mounts files or artifacts from a container image directly into the Pod.
- **CSI ephemeral volumes**
  - Provided by special CSI (Container Storage Interface) drivers that support
    ephemeral storage.
- **Generic ephemeral volumes**
  - Offered by storage drivers that also support persistent volumes, so ephemeral
    storage can use the same backends as persistent storage.

`emptyDir`, `configMap`, `downwardAPI` and `secret` are provided as **local ephemeral
storage** and are managed by the kubelet on each node.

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

### 3. Persistent volume types

PersistentVolume types are implemented as plugins. Kubernetes currently supports,
among others:

- `csi` — Container Storage Interface
- `fc` — Fibre Channel
- `hostPath` — a path on the host (single-node testing only; **will not work** in a
  multi-node cluster — use a `local` volume instead)
- `iscsi` — iSCSI (SCSI over IP)
- `local` — local storage devices mounted on nodes
- `nfs` — Network File System

### 4. PersistentVolume and PersistentVolumeClaim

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
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 5Gi
```

```bash
kubectl apply -f pv.yaml
kubectl apply -f pvc.yaml
kubectl get pv,pvc
```

A PVC binds to a PV that satisfies its request (capacity at least as large, matching
access modes). Both objects then show `Bound`.

### 5. Mount the volume into a Pod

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
kubectl apply -f pod.yaml
kubectl get pod my-pod
kubectl describe pod my-pod | sed -n '/Volumes:/,/Events:/p'
```

### 6. Access modes

Access modes define how a volume may be mounted and how multiple Pods may use it:

| Mode | Short | Meaning |
|---|---|---|
| `ReadWriteOnce` | RWO | Mounted read-write by a **single node**. Multiple Pods on that same node can use it |
| `ReadOnlyMany` | ROX | Mounted read-only by many nodes/Pods |
| `ReadWriteMany` | RWX | Mounted read-write by many nodes/Pods simultaneously |
| `ReadWriteOncePod` | RWOP | Mounted by a **single Pod** only — other Pods, even on the same node, cannot use it |

`ReadWriteOncePod` is the strictest mode and is only supported by certain volume
types/drivers.

### 7. Reclaim policies

The reclaim policy decides what happens to the PV when its PVC is deleted:

- **`Retain`** — the PV is not deleted. It stays available but must be cleaned up and
  reclaimed manually by an administrator.
- **`Delete`** — the PV and its backing storage are deleted with the PVC. This is the
  typical behaviour for dynamically provisioned cloud volumes.
- **`Recycle`** — deprecated: it scrubbed and reused the volume automatically. No
  longer recommended or used.

## Verify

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
kubectl apply -f pod.yaml
kubectl exec -it my-pod -- cat /usr/share/nginx/html/index.html
```

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| PVC stuck in `Pending` | No PV large enough / matching access mode, and no default StorageClass | `kubectl describe pvc my-pvc` for the event; create a matching PV or a StorageClass |
| PV stuck in `Available` | Claim requests more than the PV offers, or modes differ | Compare `capacity` and `accessModes` on both objects |
| PV `Released` and not reusable | `Retain` policy after the PVC was deleted | Delete the PV and recreate it, or manually clear and rebind |
| Pod stuck `ContainerCreating` with a volume error | Volume not bound, or the node cannot reach the backend | `kubectl describe pod my-pod` → check the volume events |
| Data disappears with the Pod | Using an `emptyDir` instead of a PVC | Mount a `persistentVolumeClaim` volume |
| `hostPath` works on Minikube but not on a real cluster | `hostPath` is node-local and single-node only | Use a `local` PV, NFS, or a CSI driver |

## References

- Official docs: [Volumes](https://kubernetes.io/docs/concepts/storage/volumes/)
- Official docs: [Ephemeral volumes](https://kubernetes.io/docs/concepts/storage/ephemeral-volumes/)
- Official docs: [Persistent Volumes](https://kubernetes.io/docs/concepts/storage/persistent-volumes/)
- Official docs: [Configure a Pod to use a PersistentVolume for storage](https://kubernetes.io/docs/tasks/configure-pod-container/configure-persistent-volume-storage/)
- Official docs: [Storage Classes](https://kubernetes.io/docs/concepts/storage/storage-classes/)
- Related guide: [Workloads](03-workloads.md) · [Architecture](01-architecture.md)
