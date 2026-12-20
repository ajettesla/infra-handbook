# Kubernetes

Start the [Helm course](../../helm/docs/00-start.md) or the [Kustomize lab](../../kustomize/docs/01-overlays.md).

From cluster architecture to day-two operations. Guides are ordered so each builds on the
previous one; the [source coverage map](00-source-map.md) shows where every imported
section and repo manifest landed.

## Guides

| # | Guide | Focus | Status |
|---|---|---|---|
| 01 | [Architecture](../../architecture/docs/01-architecture.md) | What Kubernetes is, desired vs actual state, control plane, Pod/ReplicaSet/Deployment | done |
| 02 | [Installation and cluster lifecycle](../../installation/docs/02-installation-and-cluster-lifecycle.md) | Minikube, kubectl, cluster options, YAML workflow, contexts | done |
| 03 | [Workloads and controllers](../../workloads/docs/03-workloads-and-controllers.md) | Pods, inspection/debugging, Deployment, StatefulSet, DaemonSet, Job, CronJob, init/sidecar | done |
| 04 | [ConfigMaps and Secrets](../../configuration/docs/04-configmaps-and-secrets.md) | Config injection, env vs volume, updates, immutability, Secret types, rotation | done |
| 05 | [Health, lifecycle and rollouts](../../lifecycle/docs/05-health-lifecycle-and-rollouts.md) | startup/readiness/liveness probes, hooks, graceful shutdown, rollout strategies | done |
| 06 | [Networking](../../networking/docs/06-networking.md) | namespaces/veth, Pod networking, CNI, CoreDNS, kube-proxy, Endpoints, NetworkPolicy | done |
| 07 | [Services and load balancing](../../services/docs/07-services-and-load-balancing.md) | ClusterIP/NodePort/LoadBalancer/ExternalName/Headless, traffic policy, affinity | done |
| 08 | [Ingress, TLS and Gateway API](../../ingress/docs/08-ingress-tls-gateway.md) | Ingress controller, RBAC, host/path rules, TLS, Gateway API | done |
| 09 | [Storage](../../storage/docs/09-storage.md) | Volumes, PV/PVC, StorageClass, dynamic provisioning, access modes, StatefulSet storage | done |
| 10 | [RBAC, service accounts, certificates and kubeconfig](../../rbac/docs/10-rbac-service-accounts-certificates.md) | Users/CSR, RBAC, ServiceAccounts, tokens, kubeconfig | done |
| 11 | [Scheduling, scaling and availability](../../scheduling/docs/11-scheduling-scaling-availability.md) | Scheduler, taints/affinity, QoS, quotas, HPA/VPA, PDB, topology spread | done |
| 12 | [Helm and Kustomize](../../helm/docs/12-helm-and-kustomize.md) | Charts, values, releases, rollback, Kustomize base/overlays | done |
| 13 | [Troubleshooting and operations](../../operations/docs/13-troubleshooting-and-operations.md) | Systematic debugging, day-2 ops, cordon/drain, backups, cert expiry | done |

## Files in this category

- `04-kubernetes/workloads/config/nginx-app/` — sample Deployment + Service
- `04-kubernetes/workloads/config/` — Pod, Job, CronJob, DaemonSet, StatefulSet, headless Service, init/sidecar Pods
- `04-kubernetes/configuration/config/` — ConfigMaps, properties files, Secret and Pod consumption examples
- `04-kubernetes/lifecycle/config/` — probe, lifecycle-hook, graceful-shutdown and rollout manifests
- `04-kubernetes/networking/config/` — NetworkPolicies
- `04-kubernetes/services/config/` — Service types
- `04-kubernetes/ingress/config/` — ingress controller, RBAC and TLS
- `04-kubernetes/storage/config/` — emptyDir, hostPath, image volumes, PV/PVC, dynamic PVC, StatefulSet storage
- `04-kubernetes/rbac/config/` — ServiceAccount, Role, RoleBinding, Pod, ClusterRole, CSR template
- `04-kubernetes/scheduling/config/` — nodeSelector, affinity, nodeName, resources, QoS, quotas, HPA, PDB, topology spread
- `04-kubernetes/helm/config/` — demo Helm chart
- `04-kubernetes/kustomize/config/` — base and overlays
- `04-kubernetes/operations/config/` — deliberate failure manifests for the debugging labs
- `04-kubernetes/workloads/scripts/deploy-lab.sh` — apply the lab manifests
- `04-kubernetes/rbac/scripts/create-user-cert.sh` — generate a user key + CSR
- `04-kubernetes/helm/scripts/helm-lab.sh` — Helm chart lint/template/install/upgrade/rollback
- `04-kubernetes/operations/scripts/troubleshoot.sh` — read-only cluster triage report

## Related

- [Containers](../../../06-containers/overview/docs/00-index.md)
- [Terraform](../../../05-infrastructure-automation/terraform/docs/00-index.md)
