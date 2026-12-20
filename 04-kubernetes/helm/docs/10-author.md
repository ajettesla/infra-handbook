# 10 · Build and test a minimal application chart

> **Draft lab** · Helm 4 · Bash · Run from the checkout root with the [course variables](00-start.md) · Live test pending

Generate a starter to see what Helm supplies. Then assemble a small chart from the handbook files so every included object has a purpose. The Deployment has probes [checks for startup health and readiness], resource requests for scheduling and limits. An application that never calls the API can use a dedicated ServiceAccount without a mounted token.

## Lab

```bash
(cd "$LAB" && helm create starter)
mkdir -p "$LAB/manual/templates/tests"
cp "$CHART"/{Chart.yaml,values.yaml,values.schema.json} "$LAB/manual/"
cp "$CHART"/templates/{_helpers.tpl,configmap.yaml,deployment.yaml,service.yaml,serviceaccount.yaml,NOTES.txt} "$LAB/manual/templates/"
cp "$CHART"/templates/tests/test-connection.yaml "$LAB/manual/templates/tests/"
helm lint "$LAB/manual" --strict
helm template manual "$LAB/manual" | grep -E '^kind:|serviceAccountName:|automount|image:'
```

## Read the result and recover

Check that the ServiceAccount name matches the Pod reference. A Service exposes port 80 and forwards to a named container port. The readiness check controls whether a backend receives traffic. Liveness can trigger restarts. Remove the helper file in the private copy and observe the missing template error. Restore the helper and run lint again. Review the generated starter separately, since its values and resource names differ from this lab.

## Reference

[Technical documentation](https://helm.sh/docs/chart_template_guide/getting_started/)

[Course index](00-start.md) · [09 · Design names, labels and stable selectors](09-helpers.md) · [11 · Lock a local subchart and rebuild](11-dependencies.md)
