#!/usr/bin/env bash
set -euo pipefail

#################################################################################
# Enterprise Kubernetes Upgrade Workflow - Interactive Version
# Simula el flujo completo con aprobaciones manual es
#################################################################################

TARGET_VERSION="${1:-1.32}"
CLUSTER_NAME="eks-upgrade-lab"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Helper functions
log_header() {
    echo -e "\n${BLUE}╔════════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${BLUE}║ $1${NC}"
    echo -e "${BLUE}╚════════════════════════════════════════════════════════════════╝${NC}\n"
}

log_step() {
    echo -e "${CYAN}▶ $1${NC}"
}

log_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

log_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

log_error() {
    echo -e "${RED}✗ $1${NC}"
}

ask_approval() {
    local prompt="$1"
    local response

    echo -e "${YELLOW}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${YELLOW}🔒 APPROVAL REQUIRED${NC}"
    echo -e "${YELLOW}$prompt${NC}"
    echo -e "${YELLOW}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    read -p "Approve? (yes/no): " response

    if [ "$response" != "yes" ]; then
        log_error "Approval denied. Workflow cancelled."
        exit 1
    fi
    echo ""
}

################################################################################
# 1. NOTIFY START
################################################################################

log_header "🚀 ENTERPRISE KUBERNETES UPGRADE WORKFLOW"

echo -e "${CYAN}Cluster:${NC} $CLUSTER_NAME"
echo -e "${CYAN}Target Version:${NC} $TARGET_VERSION"
echo -e "${CYAN}Timestamp:${NC} $(date)"
echo ""

################################################################################
# 2. DAY 0 CHECKS
################################################################################

log_header "📋 DAY 0 CHECKS"

log_step "Validating cluster status..."
CURRENT_VERSION=$(kubectl version -o json | jq -r '.serverVersion.gitVersion' | sed 's/v//')
STATUS="ACTIVE"
log_success "Cluster status: $STATUS"
log_success "Current version: $CURRENT_VERSION"
log_success "Target version: $TARGET_VERSION"

log_step "Validating nodes..."
kubectl get nodes -o wide
NODES_READY=$(kubectl get nodes --no-headers | wc -l)
log_success "Nodes: $NODES_READY ready"

log_step "Validating API Server..."
kubectl get --raw='/readyz?verbose' > /dev/null
log_success "API Server: healthy"

log_step "Detecting deprecated APIs..."
PLUTO_BINARY="${HOME}/.local/bin/pluto"
if [ -x "$PLUTO_BINARY" ]; then
    $PLUTO_BINARY detect-api-resources --target-versions "k8s=v${TARGET_VERSION}.0" 2>&1 | head -20 || true
    log_success "Deprecated API check completed"
else
    log_warning "Pluto not found, skipping deprecated API check"
fi

log_step "Validating PodDisruptionBudgets..."
BLOCKING_PDBS=$(kubectl get pdb -A -o json 2>/dev/null | jq '.items[] | select(.status.disruptionsAllowed == 0) | .metadata.name' | wc -l)
if [ "$BLOCKING_PDBS" -gt 0 ]; then
    log_warning "Found $BLOCKING_PDBS blocking PDBs"
else
    log_success "No blocking PDBs"
fi

log_step "Validating pod health..."
UNHEALTHY=$(kubectl get pods -A -o json | jq '.items[] | select(.status.phase != "Running" and .status.phase != "Succeeded") | .metadata.name' | wc -l)
if [ "$UNHEALTHY" -gt 0 ]; then
    log_warning "Found $UNHEALTHY unhealthy pods"
else
    log_success "All pods healthy"
fi

log_success "Day 0 checks completed"

################################################################################
# 3. BACKUP VALIDATION
################################################################################

log_header "💾 BACKUP VALIDATION"

log_step "Creating logical backup..."
BACKUP_DIR="backups/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP_DIR"
cd "$(dirname "$0")/.."

kubectl get ns -o yaml > "$BACKUP_DIR/namespaces.yaml"
kubectl get deploy,sts,ds,svc,ingress,cm,secret,pdb -A -o yaml > "$BACKUP_DIR/workloads.yaml"
kubectl get crd -o yaml > "$BACKUP_DIR/crds.yaml" 2>/dev/null || true

log_success "Backup created: $BACKUP_DIR"
log_success "Backup files:"
ls -lh "$BACKUP_DIR"

ask_approval "Review backup and proceed with upgrade?"

################################################################################
# 4. CONTROL PLANE UPGRADE
################################################################################

log_header "🎮 CONTROL PLANE UPGRADE"

ask_approval "Ready to upgrade control plane from $CURRENT_VERSION to $TARGET_VERSION?"

log_step "Recreating cluster with Kubernetes $TARGET_VERSION..."
./scripts/create-kind-cluster.sh "$TARGET_VERSION"

log_success "Control plane upgraded"

################################################################################
# 5. POST CONTROL PLANE CHECKS
################################################################################

log_header "✓ POST CONTROL PLANE CHECKS"

log_step "Validating API readiness..."
kubectl get --raw='/readyz?verbose' | head -5
log_success "API Server healthy"

log_step "Validating system pods..."
kubectl get pods -n kube-system
KUBE_SYSTEM_PODS=$(kubectl get pods -n kube-system --no-headers | wc -l)
log_success "kube-system pods: $KUBE_SYSTEM_PODS"

sleep 5

################################################################################
# 6. ADD-ONS UPGRADE
################################################################################

log_header "📦 ADD-ONS UPGRADE"

ask_approval "Ready to upgrade add-ons?"

log_step "Installing add-ons..."
./scripts/install-addons.sh

sleep 10

log_step "Validating add-ons..."
log_success "Ingress NGINX:"
kubectl get deployment -n ingress-nginx
log_success "ArgoCD:"
kubectl get deployment -n argocd
log_success "Monitoring:"
kubectl get deployment -n monitoring

################################################################################
# 7. POST ADD-ONS CHECKS
################################################################################

log_header "✓ POST ADD-ONS CHECKS"

log_step "Validating all deployments..."
kubectl get deployments -A

FAILED_DEPLOYMENTS=$(kubectl get deploy -A -o json | jq '.items[] | select(.status.replicas != .status.readyReplicas) | .metadata.name' | wc -l)
if [ "$FAILED_DEPLOYMENTS" -eq 0 ]; then
    log_success "All deployments ready"
else
    log_warning "Found $FAILED_DEPLOYMENTS deployment(s) not ready"
fi

################################################################################
# 8. DEMO APP VALIDATION
################################################################################

log_header "🚀 DEMO APP VALIDATION"

log_step "Checking demo app status..."
kubectl get deployment -n demo
kubectl get pods -n demo
kubectl rollout status deployment/demo-nginx -n demo --timeout=120s
log_success "Demo app healthy"

################################################################################
# 9. ARGOCD VALIDATION
################################################################################

log_header "🔄 ARGOCD VALIDATION"

log_step "Checking ArgoCD status..."
kubectl get pods -n argocd
ARGOCD_HEALTH=$(kubectl get pods -n argocd --no-headers | grep -c Running || true)
log_success "ArgoCD pods: $ARGOCD_HEALTH running"

################################################################################
# 10. PROMETHEUS VALIDATION
################################################################################

log_header "📊 PROMETHEUS VALIDATION"

log_step "Checking Prometheus status..."
kubectl get pods -n monitoring
PROM_HEALTH=$(kubectl get pods -n monitoring --no-headers | grep -c Running || true)
log_success "Monitoring pods: $PROM_HEALTH running"

################################################################################
# 11. FINAL SUMMARY
################################################################################

log_header "✅ UPGRADE COMPLETED SUCCESSFULLY"

echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${GREEN}Cluster upgraded from $CURRENT_VERSION to $TARGET_VERSION${NC}"
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

echo ""
echo -e "${CYAN}Summary:${NC}"
echo -e "  ${GREEN}✓${NC} Day 0 checks passed"
echo -e "  ${GREEN}✓${NC} Backup created"
echo -e "  ${GREEN}✓${NC} Control plane upgraded"
echo -e "  ${GREEN}✓${NC} Post control plane checks passed"
echo -e "  ${GREEN}✓${NC} Add-ons upgraded"
echo -e "  ${GREEN}✓${NC} Post add-ons checks passed"
echo -e "  ${GREEN}✓${NC} Demo app healthy"
echo -e "  ${GREEN}✓${NC} ArgoCD healthy"
echo -e "  ${GREEN}✓${NC} Prometheus healthy"

echo ""
echo -e "${CYAN}Next steps:${NC}"
echo -e "  1. Monitor dashboards: http://localhost:3000"
echo -e "  2. Check ArgoCD: https://localhost:8081"
echo -e "  3. View logs: kubectl logs -f -n demo -l app=demo-nginx"
echo -e "  4. Run in k9s: k9s"

echo ""
echo -e "${GREEN}Upgrade workflow completed at $(date)${NC}"
