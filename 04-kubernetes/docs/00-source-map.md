# Source coverage map

This map answers "have we covered every one?" for the two Kubernetes sources used to build
this category:

- **Google Doc — "K8 guide"** (2,274 lines): the original notes imported into guides 01–03,
  06, 09, 10 and 11.
- **GitHub repo [`ajettesla/k8`](https://github.com/ajettesla/k8)** (branch `master`, 31
  files): manifests for Ingress, NetworkPolicy, Volumes, ConfigMap, Secrets and Security/RBAC.

Each source section/file is marked **covered** (mapped to a guide and/or config),
**filled** (a gap in the source that the handbook now documents), **duplicate** (already
present, skipped), or **unsafe/skipped** (intentionally not copied).

## Google Doc "K8 guide" → guides

| Source section | Covered by | Notes |
|---|---|---|
| What is Kubernetes; cluster architecture; desired vs actual state; reconciliation loop | [01 Architecture](01-architecture.md) | Expanded with control-plane detail and the `kubectl apply` flow |
| Core objects: Pod, ReplicaSet, Deployment; comparison; relationship; resource identification | [01 Architecture](01-architecture.md) | Other controllers moved to guide 03 |
| Installing Minikube/kubectl; authenticating; docs/config; YAML generation; create/apply/delete/recreate | [02 Installation and cluster lifecycle](02-installation-and-cluster-lifecycle.md) | Expanded with cluster-option comparison and lifecycle |
| Working with Pods; debugging/inspection; get/describe/logs/exec/top; describe vs explain | [03 Workloads and controllers](03-workloads-and-controllers.md) | Retained and expanded |
| Deployments and services | [03 Workloads and controllers](03-workloads-and-controllers.md) · [07 Services and load balancing](07-services-and-load-balancing.md) | Service depth moved to 07 |
| Network namespaces/bridge/veth; container namespace lab | [06 Networking](06-networking.md) | |
| Pod networking; CNI; CoreDNS; kube-proxy iptables/IPVS; Endpoints | [06 Networking](06-networking.md) | |
| NodePort vs Docker port binding | [06 Networking](06-networking.md) · [07 Services and load balancing](07-services-and-load-balancing.md) | |
| NetworkPolicy | [06 Networking](06-networking.md) | |
| Ingress + controller + RBAC | [08 Ingress, TLS and Gateway API](08-ingress-tls-gateway.md) | Expanded with full controller/RBAC and TLS |
| Ephemeral volumes; volume types; PV/PVC; mounting into Pod; access modes; reclaim policies | [09 Storage](09-storage.md) | Expanded with StorageClass/CSI/StatefulSet storage |
| Creating users with CSR; RBAC; Role/ClusterRole; ServiceAccounts; tokens | [10 RBAC, service accounts, certificates and kubeconfig](10-rbac-service-accounts-certificates.md) | Expanded |
| kubeconfig clusters/users/contexts | [10 RBAC, service accounts, certificates and kubeconfig](10-rbac-service-accounts-certificates.md) | |
| Scheduler responsibilities/steps/factors; taints/tolerations; nodeSelector; node affinity; nodeName; pod affinity/anti-affinity; requests/limits | [11 Scheduling, scaling and availability](11-scheduling-scaling-availability.md) | Expanded with QoS/quotas/HPA/PDB |
| **ConfigMaps and Secrets** (source placeholder: "I will update notes ... sooner") | [04 ConfigMaps and Secrets](04-configmaps-and-secrets.md) | **Filled** — full guide written |
| **Volumes** (source note: "a vast topic, I will update the details") | [09 Storage](09-storage.md) | **Filled/expanded** — deeper storage covered |
| **INSTALLATION OF KUBERNETES** (empty heading in source) | [02 Installation and cluster lifecycle](02-installation-and-cluster-lifecycle.md) | **Filled** — install/cluster lifecycle documented |

## Topics not in the source (added to close gaps)

| Topic | Guide |
|---|---|
| StatefulSet, DaemonSet, Job, CronJob, init/sidecar containers | [03 Workloads and controllers](03-workloads-and-controllers.md) |
| Health probes, lifecycle hooks, graceful shutdown, rollout strategies | [05 Health, lifecycle and rollouts](05-health-lifecycle-and-rollouts.md) |
| Service types in depth, traffic policy, session affinity, external LB options | [07 Services and load balancing](07-services-and-load-balancing.md) |
| Gateway API, Ingress TLS, cert-manager | [08 Ingress, TLS and Gateway API](08-ingress-tls-gateway.md) |
| StorageClass, dynamic provisioning, CSI, volume expansion, snapshots | [09 Storage](09-storage.md) |
| HPA/VPA, PDB, topology spread, QoS, ResourceQuota/LimitRange, preemption | [11 Scheduling, scaling and availability](11-scheduling-scaling-availability.md) |
| Helm and Kustomize | [12 Helm and Kustomize](12-helm-and-kustomize.md) |
| Systematic troubleshooting and day-2 operations | [13 Troubleshooting and operations](13-troubleshooting-and-operations.md) |

## Repo `ajettesla/k8` → guides/configs

### `Network/Ingress/`

| Repo file | Status | Handbook location |
|---|---|---|
| `create-namespace.yaml` | covered | `configs/networking/ingress-nginx/00-namespace.yaml` |
| `rbac-permession-with-service-account.yaml` | covered (corrected) | `configs/networking/ingress-nginx/01-rbac.yaml` |
| `ingress-controller-service.yaml` | covered (corrected) | `configs/networking/ingress-nginx/02-controller.yaml` — old `k8s.gcr.io` image replaced with `registry.k8s.io`, current controller version |
| `application-webserver.yaml` | covered | `configs/networking/ingress-nginx/03-app.yaml` |
| `webserver-service.yaml` | covered (fixed `--` → `---`) | merged into `03-app.yaml` Service |
| `ingress-rules.yaml` | covered | `configs/networking/ingress-nginx/04-ingress.yaml` |

### `Network/NetworkPolicies/`

| Repo file | Status | Handbook location |
|---|---|---|
| `policy1.yaml` | duplicate | Same example already in guide 06 and `configs/networking/network-policy.yaml`; added deny-all and allow-DNS labs instead |

### `Volumes/`

| Repo file | Status | Handbook location |
|---|---|---|
| `volume_type_1_empty_dir.yaml` | covered (corrected) | `configs/storage/empty-dir-deployment.yaml` |
| `volume_type_host_path.yaml` | covered (fixed `hostpath`→`hostPath`, `DirectoryorCreate`→`DirectoryOrCreate`) | `configs/storage/host-path-pv.yaml` + `host-path-pvc.yaml` |
| `host-pv.yaml` / `host-pvc.yaml` | covered (corrected) | `configs/storage/host-path-pv.yaml` + `host-path-pvc.yaml` |
| `image-ephemeral.yaml` | covered (noted feature-gated) | `configs/storage/image-volume-pod.yaml` |
| `initial_deployment.yaml` | covered (probe example) | Probe concept in [05 Health, lifecycle and rollouts](05-health-lifecycle-and-rollouts.md); LoadBalancer Service in [07](07-services-and-load-balancing.md) |
| `persistance-vol-claims.yaml` | covered (fixed invalid volume syntax) | `configs/storage/pvc-deployment.yaml` (correct `persistentVolumeClaim` + `volumeMounts`) |

### `configmap/`

| Repo file | Status | Handbook location |
|---|---|---|
| `configure-pod-container/configmap/game.properties` | covered | `configs/config/game.properties` |
| `configure-pod-container/configmap/ui.properties` | covered | `configs/config/ui.properties` |
| `gameconfig.yaml` | covered (stripped runtime fields) | `configs/config/configmap-game.yaml` |
| `gameconfig2.yaml` | covered (stripped runtime fields) | merged into guide 04 examples |
| `literalconfigmap.yaml` | covered | `configs/config/configmap-literal.yaml` |
| `uiconfig.yaml` | covered | guide 04 examples |
| `test.yaml` / `test1.yaml` | duplicate | Basic consumption already demonstrated in guide 04 labs |

### `secrets/`

| Repo file | Status | Handbook location |
|---|---|---|
| `test-secret.yaml` | covered (sanitised) | `configs/config/secret-envfrom-pod.yaml` + `secret-example.yaml`; real credential-creation commands kept in guide 04, not committed |

### `security/`

| Repo file | Status | Handbook location |
|---|---|---|
| `certificate/create-certificate.yaml` | covered | `configs/rbac/csr-request.yaml` (template, no real CSR embedded) |
| `certificate/ajet.csr` | skipped | A real CSR; replaced with a template and `scripts/create-user-cert.sh` |
| `certificate/ajet.key` | **unsafe — not copied** | A private key committed to a public repo. Treated as compromised; guide 10 instructs generating a fresh key locally and warns against committing keys |
| `clusterrole/test-role.yaml` | covered | `configs/rbac/clusterrole-pods-reader.yaml` |
| `serviceaccount/service-accounttest.yaml` | duplicate | Covered by `configs/rbac/sa.yaml` |
| `serviceaccount/role.yaml` | duplicate | Covered by `configs/rbac/role.yaml` |
| `serviceaccount/rolebinding.yaml` | duplicate | Covered by `configs/rbac/rolebinding.yaml` |
| `serviceaccount/pod-service-account.yaml` | duplicate | Covered by `configs/rbac/pod.yaml` |

## Security notes

- **`security/certificate/ajet.key` is a private key committed to a public repository.** It
  was **not** imported. Anyone with access to that repo can impersonate the certificate
  subject until it expires or is revoked. The recommended action is to treat the key as
  compromised: regenerate it, remove it from the repo history, and rotate any credential
  it protects. Guide 10 documents the safe CSR workflow and explicitly warns against this.
- Repo manifests with runtime fields (`uid`, `resourceVersion`, `creationTimestamp`) were
  stripped before import so the handbook manifests are reusable.
- Manifests with YAML bugs (`hostpath`, `DirectoryorCreate`, `--` document separators,
  invalid `PersistentVolumeClaim:` volume syntax) were corrected rather than copied.