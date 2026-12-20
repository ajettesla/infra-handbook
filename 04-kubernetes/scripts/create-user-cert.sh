#!/usr/bin/env bash
# Generate a user key + CSR for Kubernetes client-certificate authentication.
# Usage: ./create-user-cert.sh <username> [output-dir]
# The cluster admin then submits the CSR (see docs guide 10).
set -euo pipefail

USER_NAME="${1:?Usage: $0 <username> [output-dir]}"
OUT="${2:-.}/${USER_NAME}"
mkdir -p "$OUT"

openssl genrsa -out "$OUT/$USER_NAME.key" 4096
openssl req -new -key "$OUT/$USER_NAME.key" \
  -out "$OUT/$USER_NAME.csr" \
  -subj "/CN=$USER_NAME/O=developers"

echo "Wrote $OUT/$USER_NAME.key and $OUT/$USER_NAME.csr"
echo "Create the CSR manifest with:"
echo "  BASE64_CSR=$(base64 -w0 "$OUT/$USER_NAME.csr")"
echo "Then edit 04-kubernetes/configs/rbac/csr-request.yaml (or use envsubst) and kubectl apply it."
