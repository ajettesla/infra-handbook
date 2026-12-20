# 12 · Upgrade and account for every change

> **Draft lab** · Helm 4 · Bash · Run from the checkout root with the [course variables](00-start.md) · Live test pending

Revision 1 came from lesson 06. Capture actual user overrides and computed values separately. Explicit files in version control make intent reviewable. Use only the demo chart in this lab because manifests, hooks and effective settings can contain private data.

## Lab

```bash
h() { helm "$@" --kube-context "$CTX" -n "$NS"; }
h get values "$REL" > "$LAB/user-before"
h get values "$REL" --all > "$LAB/computed-before"
h get manifest "$REL" > "$LAB/previous"
h get hooks "$REL" > "$LAB/hooks"
h upgrade --install "$REL" "$CHART" -f "$CHART/values-prod.yaml" --reset-values --dry-run=server --hide-secret
h upgrade --install "$REL" "$CHART" -f "$CHART/values-prod.yaml" --reset-values --wait --timeout 3m
h history "$REL"
kubectl --context "$CTX" -n "$NS" rollout status deployment/demo-app
```

## Read the result and recover

Look for three ready replicas, a changed ConfigMap and another revision. The checksum should trigger a fresh rollout. `--reset-values` starts with chart defaults. `--reuse-values` carries existing values forward and can preserve obsolete fields. `--reset-then-reuse-values` starts from the new defaults and reapplies previous user overrides before new inputs. Check the installed CLI help and use one strategy. A stuck upgrade calls for events and Pod state before a retry.

## Reference

[Technical documentation](https://helm.sh/docs/helm/helm_upgrade/)

[Course index](00-start.md) · [11 · Lock a local subchart and rebuild](11-dependencies.md) · [13 · Recover a failed revision and remove a release](13-rollback.md)
