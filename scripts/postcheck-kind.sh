#!/usr/bin/env bash
set -euo pipefail

echo "== Nodes =="
kubectl get nodes -o wide

echo
echo "== Pods =="
kubectl get pods -A

echo
echo "== Events =="
kubectl get events -A --sort-by=.lastTimestamp | tail -50

echo
echo "== Demo rollout =="
kubectl rollout status deployment/demo-nginx -n demo --timeout=120s

echo
echo "== ArgoCD pods =="
kubectl get pods -n argocd

echo
echo "== Monitoring pods =="
kubectl get pods -n monitoring

echo
echo "Postcheck completed."
