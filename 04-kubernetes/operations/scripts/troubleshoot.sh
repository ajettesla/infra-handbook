#!/usr/bin/env bash
# Read-only triage report for a Kubernetes cluster.
# Usage: ./troubleshoot.sh [namespace]
# Without an argument it inspects all namespaces. It only runs read-only queries
# (get/describe-style output) and never changes cluster state.
set -uo pipefail

NAMESPACE="${1:-}"

if [[ -n "$NAMESPACE" ]]; then
  NS_ARGS=(--namespace "$NAMESPACE")
  SCOPE="namespace $NAMESPACE"
  STATUS_COLUMN=3
else
  NS_ARGS=(--all-namespaces)
  SCOPE="all namespaces"
  STATUS_COLUMN=4
fi

section() { printf '\n=== %s ===\n' "$1"; }
run() {
  "$@" || printf '(command failed: %s)\n' "$*"
}

if ! command -v kubectl >/dev/null 2>&1; then
  echo "kubectl not found in PATH" >&2
  exit 1
fi

section "Context"
run kubectl config current-context
run kubectl cluster-info

if ! kubectl get --raw /readyz >/dev/null 2>&1; then
  echo
  echo "API server is not reachable. Fix kubeconfig or cluster state before continuing." >&2
  exit 1
fi

section "Nodes"
run kubectl get nodes -o wide

section "Pods not Running or Completed ($SCOPE)"
# Columns with --no-headers: READY is STATUS_COLUMN-1, STATUS is STATUS_COLUMN.
kubectl get pods "${NS_ARGS[@]}" --no-headers 2>/dev/null \
  | awk -v c="$STATUS_COLUMN" '$c != "Running" && $c != "Completed"' \
  || true

section "Running pods with 5 or more restarts ($SCOPE)"
kubectl get pods "${NS_ARGS[@]}" --no-headers 2>/dev/null \
  | awk -v c="$STATUS_COLUMN" '$c == "Running" && ($(c + 1) + 0) >= 5' \
  || true

section "Warning events, newest last ($SCOPE)"
kubectl get events "${NS_ARGS[@]}" --field-selector type=Warning \
  --sort-by=.lastTimestamp 2>/dev/null | tail -n 30 || true

section "Suggested next commands"
cat <<EOF
  kubectl describe pod <pod> ${NAMESPACE:+-n "$NAMESPACE"}
  kubectl logs <pod> ${NAMESPACE:+-n "$NAMESPACE"} --previous --tail=100
  kubectl get events ${NS_ARGS[*]} --sort-by=.lastTimestamp | tail -n 40
  kubectl get endpoints ${NS_ARGS[*]}
EOF
