# 06 · Install two independent releases

> **Draft lab** · Helm 4 · Bash · Run from the checkout root with the [course variables](00-start.md) · Live test pending

Use the verified profile and namespace from lesson 05. Helm records the release in its namespace. Kubernetes schedules Pods, pulls images and updates readiness. A timeout can leave useful evidence, so inspect state before repeating an install.

## Lab

```bash
helm install "$REL" "$CHART" --kube-context "$CTX" -n "$NS" --create-namespace --wait --timeout 3m
helm install blue "$CHART" --kube-context "$CTX" -n "$NS" --set replicaCount=1 --wait --timeout 3m
helm list --kube-context "$CTX" -n "$NS"
helm status "$REL" --kube-context "$CTX" -n "$NS"
kubectl --context "$CTX" -n "$NS" get deploy,pod,svc -L app.kubernetes.io/instance
kubectl --context "$CTX" -n "$NS" get events --sort-by=.metadata.creationTimestamp
helm uninstall blue --kube-context "$CTX" -n "$NS"
```

## Read the result and recover

Expect two Pods for demo-app and one for blue. Check each Service's EndpointSlices [sets of backend addresses]. Removing blue should leave demo-app ready. If a resource already exists, examine ownership annotations and release history. Avoid adopting another release's resources. Keep demo-app for upgrades. In another terminal use `kubectl --context handbook -n helm-lab port-forward svc/demo-app 8080:80` and request `http://127.0.0.1:8080/`. Stop the forward with Ctrl+C.

## Reference

[Technical documentation](https://helm.sh/docs/helm/helm_install/)

[Course index](00-start.md) · [05 · Render and validate before install](05-rendering.md) · [07 · Predict merged values and validate types](07-values.md)
