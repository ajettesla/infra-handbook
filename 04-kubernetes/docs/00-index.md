# Kubernetes

From cluster architecture to day-two operations. Guides are ordered so each builds on the
previous one; the [source coverage map](00-source-map.md) shows where every imported
section and repo manifest landed.

## Guides

| # | Guide | Focus | Status |
|---|---|---|---|
| 01 | [Architecture](01-architecture.md) | What Kubernetes is, desired vs actual state, control plane, Pod/ReplicaSet/Deployment | done |
| 02 | [Installation and cluster lifecycle](02-installation-and-cluster-lifecycle.md) | Minikube, kubectl, cluster options, YAML workflow, contexts | done |
| 03 | [Workloads and controllers](03-workloads-and-controllers.md) | Pods, inspection/debugging, Deployment, StatefulSet, DaemonSet, Job, CronJob, init/sidecar | done |
| 04 | [ConfigMaps and Secrets](04-configmaps-and-secrets.md) | Config injection, env vs volume, updates, immutability, Secret types, rotation | done |
| 05 | [Health, lifecycle and rollouts](05-health-lifecycle-and-rollouts.md) | startup/readiness/liveness probes, hooks, graceful shutdown, rollout strategies | done |
| 06 | [Networking](06-networking.md) | namespaces/veth, Pod networking, CNI, CoreDNS, kube-proxy, Endpoints, NetworkPolicy | done |
| 07 | [Services and load balancing](07-services-and-load-balancing.md) | ClusterIP/NodePort/LoadBalancer/ExternalName/Headless, traffic policy, affinity | done |
| 08 | [Ingress, TLS and Gateway API](08-ingress-tls-gateway.md) | Ingress controller, RBAC, host/path rules, TLS, Gateway API | done |
| 09 | [Storage](09-storage.md) | Volumes, PV/PVC, StorageClass, dynamic provisioning, access modes, StatefulSet storage | done |
| 10 | [RBAC, service accounts, certificates and kubeconfig](10-rbac-service-accounts-certificates.md) | Users/CSR, RBAC, ServiceAccounts, tokens, kubeconfig | done |
| 11 | [Scheduling, scaling and availability](11-scheduling-scaling-availability.md) | Scheduler, taints/affinity, QoS, quotas, HPA/VPA, PDB, topology spread | done |
| 12 | [Helm and Kustomize](12-helm-and-kustomize.md) | Charts, values, releases, rollback, Kustomize base/overlays | done |
| 13 | [Troubleshooting and operations](13-troubleshooting-and-operations.md) | Systematic debugging, day-2 ops, cordon/drain, backups, cert expiry | done |

## Files in this category

- `04-kubernetes/configs/nginx-app/` — sample Deployment + Service
- `04-kubernetes/configs/workloads/` — Pod, Job, CronJob, DaemonSet, StatefulSet, headless Service, init/sidecar Pods
- `04-kubernetes/configs/config/` — ConfigMaps, properties files, Secret and Pod consumption examples
- `04-kubernetes/configs/lifecycle/` — probe, lifecycle-hook, graceful-shutdown and rollout manifests
- `04-kubernetes/configs/networking/` — NetworkPolicies, Service types, ingress-nginx controller/RBAC/app/Ingress, TLS Ingress
- `04-kubernetes/configs/storage/` — emptyDir, hostPath, image volumes, PV/PVC, dynamic PVC, StatefulSet storage
- `04-kubernetes/configs/rbac/` — ServiceAccount, Role, RoleBinding, Pod, ClusterRole, CSR template
- `04-kubernetes/configs/scheduling/` — nodeSelector, affinity, nodeName, resources, QoS, quotas, HPA, PDB, topology spread
- `04-kubernetes/configs/helm/` — demo Helm chart and Kustomize base/overlays
- `04-kubernetes/configs/troubleshooting/` — deliberate failure manifests for the debugging labs
- `04-kubernetes/scripts/deploy-lab.sh` — apply the lab manifests
- `04-kubernetes/scripts/create-user-cert.sh` — generate a user key + CSR
- `04-kubernetes/scripts/helm-lab.sh` — Helm chart lint/template/install/upgrade/rollback
- `04-kubernetes/scripts/troubleshoot.sh` — read-only cluster triage report

## Related

- [Containers](../06-containers/00-index.md)
- [Terraform](../05-infrastructure-automation/01-provisioning/00-index.md)