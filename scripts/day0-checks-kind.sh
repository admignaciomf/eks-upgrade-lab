#!/usr/bin/env bash
set -euo pipefail

TARGET_VERSION="${1:-}"

if [ -z "$TARGET_VERSION" ]; then
  echo "Usage: $0 <target-version>"
  echo "Example: $0 1.32"
  exit 1
fi

echo "== Cluster info =="
kubectl cluster-info

echo
echo "== Kubernetes version =="
kubectl version -o json | jq '.serverVersion'

echo
echo "== Nodes =="
kubectl get nodes -o wide

echo
echo "== Pods not Running/Succeeded =="
kubectl get pods -A -o json | jq -r '
  .items[]
  | select(.status.phase != "Running" and .status.phase != "Succeeded")
  | "\(.metadata.namespace)/\(.metadata.name) phase=\(.status.phase)"
' || true

echo
echo "== PDBs =="
kubectl get pdb -A || true

echo
echo "== Blocking PDBs =="
kubectl get pdb -A -o json 2>/dev/null | jq -r '
  .items[]
  | select(.status.disruptionsAllowed == 0)
  | "\(.metadata.namespace)/\(.metadata.name)"
' || true

echo
echo "== API resources =="
kubectl api-resources > /tmp/api-resources.txt
wc -l /tmp/api-resources.txt

echo
echo "Day-0 checks completed for target ${TARGET_VERSION}"
