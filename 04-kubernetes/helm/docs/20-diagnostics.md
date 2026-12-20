# 20 · Trace a release from CLI to container logs

> **Draft lab** · Helm 4 · Bash · Run from the checkout root with the [course variables](00-start.md) · Live test pending

Start with the time, context, namespace and release. A CLI error can happen before Kubernetes receives anything. The release record describes Helm's view. Events describe control-plane decisions. Container logs begin only once a process runs.

## Lab

```bash
helm list -a --kube-context "$CTX" -n "$NS"
helm history "$REL" --kube-context "$CTX" -n "$NS"
kubectl --context "$CTX" -n "$NS" get pods,svc,endpointslices,pvc
kubectl --context "$CTX" -n "$NS" describe deployment demo-app
kubectl --context "$CTX" -n "$NS" get events --sort-by=.metadata.creationTimestamp
kubectl --context "$CTX" -n "$NS" logs -l app.kubernetes.io/instance=demo-app --prefix --tail=30
```

## Read the result and recover

| Observation | Next check |
|---|---|
| No matching chart | Alias, index refresh, selected version and archive endpoint |
| Unknown field or type | Lint, schema, rendered YAML and Kubernetes API version |
| No matches for kind | Installed CRD and served API group |
| Forbidden or webhook denied | Caller, verb, policy response and API audit if enabled |
| Pending upgrade | Active CI job, hooks, timeouts and last successful revision. Serialize writers. |
| Pending Pod | Scheduling event, resource request and bound volume |
| ImagePullBackOff | Node-side DNS, registry CA, image path, tag and pull permissions |
| Restarting Pod | Previous container logs with `kubectl logs POD --previous` and last termination reason |
| Ready but unreachable | Service selector, endpoint port, DNS, network policy and local forward |
| Field conflict | Inspect the named field manager and coordinate a single owner |

Use the rollback procedure after resolving the cause. Avoid deleting release Secrets to clear a pending state. Save a redacted timeline and clean up the app as described in lesson 13.

## Reference

[Technical documentation](https://helm.sh/docs/helm/helm_status/)

[Course index](00-start.md) · [19 · Move a Helm 3 workflow to Helm 4](19-helm-versions.md) · [21 · Deploy and verify a single Bindplane server](21-bindplane.md)
