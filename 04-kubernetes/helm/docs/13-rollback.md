# 13 · Recover a failed revision and remove a release

> **Draft lab** · Helm 4 · Bash · Run from the checkout root with the [course variables](00-start.md) · Live test pending

Use the disposable app with at least one successful revision. Record a known good revision number. Introduce an invalid image tag only here. The timeout is deliberately short. A failed release may still have old Pods serving requests.

## Lab

```bash
helm history "$REL" --kube-context "$CTX" -n "$NS"
read -r -p 'Known good revision number: ' GOOD
helm upgrade "$REL" "$CHART" --set-string image.tag=handbook-missing-tag \
  --wait --timeout 45s --kube-context "$CTX" -n "$NS"
kubectl --context "$CTX" -n "$NS" get events --sort-by=.metadata.creationTimestamp
helm rollback "$REL" "${GOOD:?}" --wait --timeout 3m --kube-context "$CTX" -n "$NS"
helm history "$REL" --kube-context "$CTX" -n "$NS"
```

## Read the result and recover

Expect an image pull error if the registry is reachable and the tag absent. A network or policy error is a different diagnosis. Rollback creates another revision. Verify ready Pods and the HTTP test. For a later automated upgrade, review `--rollback-on-failure` and choose a realistic timeout. Wait behavior depends on the CLI version and strategy.

Keep demo-app through lesson 20. Then remove it with `helm uninstall demo-app -n helm-lab --kube-context handbook --wait`. Inspect remaining claims, hooks, CRDs and external services before deleting anything else. Rollback cannot reverse database migrations or restore deleted persistent data.

## Reference

[Technical documentation](https://helm.sh/docs/helm/helm_rollback/)

[Course index](00-start.md) · [12 · Upgrade and account for every change](12-upgrade.md) · [14 · Run tests and manage hooks and CRDs](14-hooks.md)
