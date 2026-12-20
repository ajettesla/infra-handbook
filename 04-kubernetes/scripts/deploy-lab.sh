#!/usr/bin/env bash
# Apply the sample Kubernetes lab manifests in order.
# Usage: ./deploy-lab.sh [--with-ingress]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CFG="$ROOT/configs"

kubectl apply -f "$CFG/nginx-app/nginx-app.yaml"

if [[ "${1:-}" == "--with-ingress" ]]; then
  kubectl apply -f "$CFG/networking/ingress-controller.yaml"
  kubectl apply -f "$CFG/networking/ingress.yaml"
fi

kubectl get deployments,pods,services,ingress 2>/dev/null || kubectl get deployments,pods,services
