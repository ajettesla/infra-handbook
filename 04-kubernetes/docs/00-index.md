# Kubernetes

From cluster architecture to day-two operations.

## Guides

| # | Guide | Focus | Status |
|---|---|---|---|
| 01 | [Architecture](01-architecture.md) | What Kubernetes is, desired vs actual state, Pod/ReplicaSet/Deployment | done |
| 02 | [Installation and kubectl](02-installation-minikube.md) | Minikube, kubectl, YAML workflow, imperative vs declarative | done |
| 03 | [Workloads](03-workloads.md) | Pods, inspection and debugging, deployments and services | done |
| 04 | [Networking and Ingress](04-networking-ingress.md) | namespaces/veth, Services, CNI, CoreDNS, kube-proxy, NetworkPolicy, Ingress | done |
| 05 | [Storage](05-storage.md) | Volumes, PV/PVC, access modes, reclaim policies | done |
| 06 | [RBAC and Service Accounts](06-rbac-service-accounts.md) | Users, ServiceAccounts, tokens, RBAC, kubeconfig | done |
| 07 | [Scheduling](07-scheduling.md) | Scheduler, taints/tolerations, nodeSelector, nodeAffinity | done |
| 08 | Helm | charts, values, repos | planned |
| 09 | Troubleshooting | pods, DNS, networking, nodes | planned |

## Files in this category

- `04-kubernetes/configs/nginx-app/nginx-app.yaml` — sample Deployment + Service
- `04-kubernetes/configs/networking/` — NetworkPolicy, Ingress controller/RBAC, Ingress
- `04-kubernetes/configs/storage/` — emptyDir Pod, PV, PVC, Pod mounting the PVC
- `04-kubernetes/configs/rbac/` — ServiceAccount, Role, RoleBinding, Pod
- `04-kubernetes/configs/scheduling/` — nodeSelector, node affinity, nodeName, pod affinity, resources
- `04-kubernetes/scripts/deploy-lab.sh` — apply the lab manifests

## Related

- [Containers](../06-containers/00-index.md)
- [Terraform](../05-infrastructure-as-code/02-terraform/00-index.md)
