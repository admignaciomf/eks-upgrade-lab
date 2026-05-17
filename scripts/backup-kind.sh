#!/usr/bin/env bash
set -euo pipefail

BACKUP_DIR="backups/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP_DIR"

echo "Creating logical backup in $BACKUP_DIR"

kubectl get ns -o yaml > "$BACKUP_DIR/namespaces.yaml"
kubectl get deploy,sts,ds,svc,ingress,cm,secret,pdb -A -o yaml > "$BACKUP_DIR/workloads.yaml"
kubectl get crd -o yaml > "$BACKUP_DIR/crds.yaml" || true

echo "Backup completed: $BACKUP_DIR"
