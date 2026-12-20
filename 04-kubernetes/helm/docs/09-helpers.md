# 09 · Design names, labels and stable selectors

> **Draft lab** · Helm 4 · Bash · Run from the checkout root with the [course variables](00-start.md) · Live test pending

A named template is shared across a chart and its dependencies. Prefix its name to avoid collisions. `template` inserts output directly. `include` returns text that can pass through `nindent` to insert a newline and indent every line. `required` rejects empty mandatory input. `default` treats false and zero as empty too, so test for key presence when those values matter.

## Lab

```bash
helm template "$REL" "$CHART" --show-only templates/service.yaml
helm template "$REL" "$CHART" --show-only templates/deployment.yaml > "$LAB/d1"
helm template "$REL" "$CHART" --set config.greeting=changed \
  --show-only templates/deployment.yaml > "$LAB/d2"
diff -u "$LAB/d1" "$LAB/d2"
```

## Read the result and recover

Expect diff exit code 1 because the checksum annotation changes. Selectors should remain stable. A checksum on the Pod template causes new Pods when ConfigMap content changes. A label containing the chart version is useful metadata but a poor Deployment selector because that selector cannot be changed in place. If a Service has no endpoints, compare its selector to actual Pod labels before changing the chart.

## Reference

[Technical documentation](https://helm.sh/docs/chart_template_guide/named_templates/)

[Course index](00-start.md) · [08 · Practice Go template scope and whitespace](08-templates.md) · [10 · Build and test a minimal application chart](10-author.md)
