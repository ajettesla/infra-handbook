#!/usr/bin/env bash
# Helm lab driver for 04-kubernetes/configs/helm/demo-app.
# Usage: ./helm-lab.sh [lint|template|install|upgrade|status|rollback|uninstall|all]
# Environment overrides: RELEASE, NAMESPACE, TIMEOUT.
# `lint` and `template` need no cluster; the other actions need kubectl access.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHART="$ROOT/configs/helm/demo-app"
RELEASE="${RELEASE:-demo-app}"
NAMESPACE="${NAMESPACE:-helm-lab}"
TIMEOUT="${TIMEOUT:-3m}"

if ! command -v helm >/dev/null 2>&1; then
  echo "helm not found in PATH" >&2
  exit 1
fi

lint_chart() {
  helm lint "$CHART" --strict
}

render_chart() {
  helm template "$RELEASE" "$CHART" --namespace "$NAMESPACE"
  echo "--- deployment rendered with values-prod.yaml ---"
  helm template "$RELEASE" "$CHART" --namespace "$NAMESPACE" \
    -f "$CHART/values-prod.yaml" --show-only templates/deployment.yaml
}

install_release() {
  helm upgrade --install "$RELEASE" "$CHART" \
    --namespace "$NAMESPACE" --create-namespace --wait --timeout "$TIMEOUT"
}

upgrade_release() {
  helm upgrade "$RELEASE" "$CHART" \
    --namespace "$NAMESPACE" -f "$CHART/values-prod.yaml" --wait --timeout "$TIMEOUT"
  helm history "$RELEASE" --namespace "$NAMESPACE"
}

show_status() {
  helm status "$RELEASE" --namespace "$NAMESPACE"
  helm get values "$RELEASE" --namespace "$NAMESPACE"
  helm list --namespace "$NAMESPACE"
}

rollback_release() {
  # No revision argument means: roll back to the previous revision.
  helm rollback "$RELEASE" --namespace "$NAMESPACE" --wait --timeout "$TIMEOUT"
  helm history "$RELEASE" --namespace "$NAMESPACE"
}

uninstall_release() {
  helm uninstall "$RELEASE" --namespace "$NAMESPACE"
}

case "${1:-all}" in
  lint) lint_chart ;;
  template) render_chart ;;
  install) install_release ;;
  upgrade) upgrade_release ;;
  status) show_status ;;
  rollback) rollback_release ;;
  uninstall) uninstall_release ;;
  all)
    lint_chart
    render_chart
    install_release
    show_status
    upgrade_release
    rollback_release
    show_status
    ;;
  *)
    echo "usage: $0 [lint|template|install|upgrade|status|rollback|uninstall|all]" >&2
    exit 2
    ;;
esac
