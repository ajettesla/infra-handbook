#!/usr/bin/env bash
# Apply the sample Kubernetes lab manifests in order.
# Usage: ./deploy-lab.sh [--with-ingress]
#
# --with-ingress deploys the minimal ingress-nginx controller lab from
# 04-kubernetes/ingress/config/ingress-nginx/. On Minikube you need
# `minikube tunnel` (separate terminal, sudo) for the LoadBalancer Service IP.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CFG="$ROOT/config"
INGRESS="$ROOT/../ingress/config/ingress-nginx"

kubectl apply -f "$CFG/nginx-app/nginx-app.yaml"

if [[ "${1:-}" == "--with-ingress" ]]; then
  kubectl apply -f "$INGRESS/00-namespace.yaml"
  kubectl apply -f "$INGRESS/01-rbac.yaml"
  kubectl apply -f "$INGRESS/02-controller.yaml"
  kubectl apply -f "$INGRESS/03-app.yaml"
  kubectl apply -f "$INGRESS/04-ingress.yaml"
fi

kubectl get deployments,pods,services,ingress 2>/dev/null || kubectl get deployments,pods,services