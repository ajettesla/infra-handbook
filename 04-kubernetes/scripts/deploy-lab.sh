#!/usr/bin/env bash
# Apply the sample Kubernetes lab manifests in order.
# Usage: ./deploy-lab.sh [--with-ingress]
#
# --with-ingress deploys the minimal ingress-nginx controller lab from
# 04-kubernetes/configs/networking/ingress-nginx/. On Minikube you need
# `minikube tunnel` (separate terminal, sudo) for the LoadBalancer Service IP.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CFG="$ROOT/configs"

kubectl apply -f "$CFG/nginx-app/nginx-app.yaml"

if [[ "${1:-}" == "--with-ingress" ]]; then
  kubectl apply -f "$CFG/networking/ingress-nginx/00-namespace.yaml"
  kubectl apply -f "$CFG/networking/ingress-nginx/01-rbac.yaml"
  kubectl apply -f "$CFG/networking/ingress-nginx/02-controller.yaml"
  kubectl apply -f "$CFG/networking/ingress-nginx/03-app.yaml"
  kubectl apply -f "$CFG/networking/ingress-nginx/04-ingress.yaml"
fi

kubectl get deployments,pods,services,ingress 2>/dev/null || kubectl get deployments,pods,services