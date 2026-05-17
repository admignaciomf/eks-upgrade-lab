#!/usr/bin/env bash
set -euo pipefail

echo "Adding Helm repos..."

helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx || true
helm repo add argo https://argoproj.github.io/argo-helm || true
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts || true
helm repo update

echo "Installing ingress-nginx..."

kubectl create namespace ingress-nginx --dry-run=client -o yaml | kubectl apply -f -

helm upgrade --install ingress-nginx ingress-nginx/ingress-nginx \
  -n ingress-nginx \
  --set controller.service.type=NodePort \
  --set controller.service.nodePorts.http=30080 \
  --set controller.service.nodePorts.https=30443

echo "Installing ArgoCD..."

kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -

helm upgrade --install argocd argo/argo-cd \
  -n argocd \
  -f helm/argocd-values.yaml

echo "Installing kube-prometheus-stack lite..."

kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -

helm upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
  -n monitoring \
  -f helm/kube-prometheus-stack-lite-values.yaml

echo "Installing demo app..."

kubectl create namespace demo --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -f apps/demo-nginx.yaml

echo "Waiting for workloads..."

kubectl rollout status deployment/ingress-nginx-controller -n ingress-nginx --timeout=300s || true
kubectl rollout status deployment/argocd-server -n argocd --timeout=300s || true
kubectl rollout status deployment/demo-nginx -n demo --timeout=300s

echo "Add-ons installed."
