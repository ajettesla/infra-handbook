# Render a base and two overlays

> **Draft lab** · kubectl · isolated Minikube profile · Live test pending

Kustomize builds ordinary Kubernetes objects by applying an overlay [a set of environment changes] to a base [shared objects]. There is no Helm release record. This project gives development and production different prefixes, images, requests, replicas and namespace names. Both use a generated ConfigMap whose name changes with content.

## Lab

```bash
K=04-kubernetes/kustomize/config/kustomize-demo
D=$(mktemp -d)
kubectl kustomize "$K/base" > "$D/base"
kubectl kustomize "$K/overlays/dev" > "$D/dev"
kubectl kustomize "$K/overlays/prod" > "$D/prod"
diff -u "$D/dev" "$D/prod"
kubectl --context handbook create namespace dev
kubectl --context handbook diff -k "$K/overlays/dev"
# After reviewing the diff in a fresh lab
kubectl --context handbook apply -k "$K/overlays/dev"
kubectl --context handbook -n dev get deploy,svc,pods,configmap
```

## Read the result and recover

Expect diff status 1 for changes. Inspect the one-replica development Deployment and confirm its generated references match the new ConfigMap. A namespace transformer alone does not create a namespace. A patch that fails to find a target usually names the prefixed object instead of the original base name.

Compare ready replicas and events. Reapply a previous reviewed overlay to roll back. Use `kubectl --context handbook delete -k "$K/overlays/dev"` with the same files for cleanup. Check for previous generated ConfigMaps before deleting the private namespace. [Compare Helm release history](../../helm/docs/12-upgrade.md).

## Reference

[Technical documentation](https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/)

[Category index](../../overview/docs/00-index.md)
