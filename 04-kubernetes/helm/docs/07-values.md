# 07 · Predict merged values and validate types

> **Draft lab** · Helm 4 · Bash · Run from the checkout root with the [course variables](00-start.md) · Live test pending

Start with chart defaults. A parent chart can supply child values. Values files layer from left to right and explicit overrides take precedence. Maps merge by key. Lists usually replace the prior list. A null can remove a default key. A quoted image tag must remain a string even when it looks numeric.

## Lab

```bash
printf 'replicaCount: 4\n' > "$LAB/last.yaml"
printf 'example from disk' > "$LAB/message"
helm template "$REL" "$CHART" -f "$CHART/values-prod.yaml" -f "$LAB/last.yaml" \
  --set replicaCount=1 --set-string image.tag=1.27 \
  --set-file config.greeting="$LAB/message" | grep -E 'replicas:|image:|greeting:'
helm template "$REL" "$CHART" --set-json 'config={"greeting":"from JSON"}' | grep greeting
helm template "$REL" "$CHART" --set-string replicaCount=three
```

## Read the result and recover

The last command should fail schema validation before contacting a cluster. The first should show one replica and text from disk. Reverse the files and remove the explicit replica override to see three. Compare rendered YAML rather than relying on the shell's quoting. Avoid competing flags of different types for the same key. Keep secrets out of command history, values and rendered artifacts. Delete the two temporary inputs when finished.

## Reference

[Technical documentation](https://helm.sh/docs/chart_template_guide/values_files/)

[Course index](00-start.md) · [06 · Install two independent releases](06-first-release.md) · [08 · Practice Go template scope and whitespace](08-templates.md)
