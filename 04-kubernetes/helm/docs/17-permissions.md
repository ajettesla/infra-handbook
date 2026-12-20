# 17 · Separate deployment and runtime permissions

> **Draft lab** · Helm 4 · Bash · Run from the checkout root with the [course variables](00-start.md) · Live test pending

The identity running Helm needs to store release records and manage rendered resources. A running Pod uses its own service identity. Permissions to read release Secrets can reveal sensitive history. Use a dedicated lab namespace and a restricted kubeconfig with file mode 0600.

## Lab

```bash
kubectl --context "$CTX" auth can-i create deployments.apps -n "$NS"
kubectl --context "$CTX" auth can-i list secrets -n "$NS"
kubectl --context "$CTX" -n "$NS" get deployment demo-app \
  -o jsonpath='{.spec.template.spec.serviceAccountName}{"\n"}{.spec.template.spec.automountServiceAccountToken}{"\n"}'
helm template "$REL" "$CHART" | grep -E 'kind:|hostPath:|privileged:|hostNetwork:'
```

## Read the result and recover

Expect the demo service account and false for token mounting. Investigate any unexpected cluster-wide objects, hooks, container privileges or mounted host directories. Grep is only a reading aid. Review every rendered document and the original templates, including calls to lookup.

If authorization fails, identify the exact verb, resource, API group and namespace. Request a scoped role through the cluster owner. Avoid broad administrator grants. Use external secret references where supported. Dry-run output, shell tracing, values, logs, release records and CI artifacts each need review.

## Reference

[Technical documentation](https://helm.sh/docs/topics/rbac/)

[Course index](00-start.md) · [16 · Prepare a repeatable offline installation](16-offline.md) · [18 · Automate checks and release promotion](18-delivery.md)
