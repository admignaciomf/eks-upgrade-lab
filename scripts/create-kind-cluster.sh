#!/usr/bin/env bash
set -euo pipefail

VERSION="${1:-}"

if [ -z "$VERSION" ]; then
  echo "Usage: $0 <kubernetes-version>"
  echo "Example: $0 1.31"
  exit 1
fi

case "$VERSION" in
  1.31)
    IMAGE="kindest/node:v1.31.2"
    ;;
  1.32)
    IMAGE="kindest/node:v1.32.2"
    ;;
  1.33)
    IMAGE="kindest/node:v1.33.1"
    ;;
  1.34)
    IMAGE="kindest/node:v1.34.0"
    ;;
  *)
    echo "Unsupported version: $VERSION"
    exit 1
    ;;
esac

cat > kind/current-kind.yaml <<EOF_KIND
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
name: eks-upgrade-lab

nodes:
  - role: control-plane
    image: ${IMAGE}
    extraPortMappings:
      - containerPort: 30080
        hostPort: 8080
      - containerPort: 30443
        hostPort: 8443
EOF_KIND

kind delete cluster --name eks-upgrade-lab || true
sleep 2
kind create cluster --config kind/current-kind.yaml

kubectl get nodes -o wide
