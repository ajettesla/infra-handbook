# 08 · Practice Go template scope and whitespace

> **Draft lab** · Helm 4 · Bash · Run from the checkout root with the [course variables](00-start.md) · Live test pending

Dot refers to the current object. With `with` or `range`, dot changes. Dollar keeps the initial root of that template invocation. A pipeline passes the previous result to the next function. Trim markers remove adjacent whitespace, potentially joining YAML lines. Practice in an isolated copy.

## Lab

```bash
cp -R "$CHART" "$LAB/scope"
cat > "$LAB/scope/templates/lesson.yaml" <<'EOF'
apiVersion: v1
kind: ConfigMap
metadata:
  name: {{ .Release.Name }}-lesson
data:
  {{- $prefix := .Release.Name }}
  {{- with .Values.config }}
  text: {{ .greeting | upper | quote }}
  root: {{ $.Chart.Name | quote }}
  {{- end }}
  {{- range $i, $v := list "one" "two" }}
  item{{ $i }}: {{ printf "%s-%s" $prefix $v | quote }}
  {{- end }}
  {{- if gt (int .Values.replicaCount) 1 }}
  mode: "multiple"
  {{- end }}
EOF
helm template sample "$LAB/scope" --show-only templates/lesson.yaml
```

## Read the result and recover

Look for uppercase text, the chart name, two keys and the mode. Repeat with `--set replicaCount=1`. Only mode should disappear. Replacing `$.Chart.Name` with `.Chart.Name` inside with should fail because dot now holds config. Restore the dollar and re-render. Leave the extra template out of the installed chart.

## Reference

[Technical documentation](https://helm.sh/docs/chart_template_guide/control_structures/)

[Course index](00-start.md) · [07 · Predict merged values and validate types](07-values.md) · [09 · Design names, labels and stable selectors](09-helpers.md)
