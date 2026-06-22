#!/usr/bin/env bash
# ============================================================
# setup-rke2.sh - Setup RKE2 cluster for local development
# Uses k3d as a lightweight Kubernetes alternative for testing
# ============================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLUSTER_NAME="${CLUSTER_NAME:-devops-demo}"
K3S_VERSION="${K3S_VERSION:-v1.31.2-k3s1}"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info()  { echo -e "${BLUE}[INFO]${NC} $1"; }
log_ok()    { echo -e "${GREEN}[OK]${NC} $1"; }
log_warn()  { echo -e "${YELLOW}[WARN]${NC} $1"; }

echo ""
echo -e "${BLUE}╔══════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║  DevOps Demo - RKE2/K3D Setup               ║${NC}"
echo -e "${BLUE}╚══════════════════════════════════════════════╝${NC}"
echo ""

# Check Docker
if ! docker info >/dev/null 2>&1; then
    echo -e "${RED}Docker is not running. Please start Docker first.${NC}"
    exit 1
fi
log_ok "Docker is running"

# Check k3d
if ! command -v k3d >/dev/null 2>&1; then
    log_info "Installing k3d..."
    curl -s https://raw.githubusercontent.com/k3d-io/k3d/main/install.sh | bash
fi
log_ok "k3d is available"

# Create cluster
if k3d cluster list | grep -q "$CLUSTER_NAME"; then
    log_warn "Cluster '$CLUSTER_NAME' already exists"
    read -p "Delete and recreate? (y/N): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        k3d cluster delete "$CLUSTER_NAME"
        log_info "Creating cluster '$CLUSTER_NAME'..."
        k3d cluster create "$CLUSTER_NAME" \
            --servers 1 \
            --agents 2 \
            --k3s-arg "--disable=traefik@server:*" \
            --k3s-arg "--disable=servicelb@server:*" \
            --port "8080:80@loadbalancer" \
            --port "8443:443@loadbalancer" \
            --wait
        log_ok "Cluster created"
    fi
else
    log_info "Creating cluster '$CLUSTER_NAME'..."
    k3d cluster create "$CLUSTER_NAME" \
        --servers 1 \
        --agents 2 \
        --k3s-arg "--disable=traefik@server:*" \
        --k3s-arg "--disable=servicelb@server:*" \
        --port "8080:80@loadbalancer" \
        --port "8443:443@loadbalancer" \
        --wait
    log_ok "Cluster created"
fi

# Check tools
log_info "Checking tools..."
command -v kubectl >/dev/null 2>&1 && log_ok "kubectl: $(kubectl version --client -o json 2>/dev/null | grep -o '"gitVersion": "[^"]*"' | head -1)" || log_warn "kubectl not found"
command -v helm >/dev/null 2>&1 && log_ok "helm: $(helm version --short 2>/dev/null)" || log_warn "helm not found"
command -v kustomize >/dev/null 2>&1 && log_ok "kustomize: $(kustomize version 2>/dev/null)" || log_warn "kustomize not found"

# Install NGINX Ingress Controller
log_info "Installing NGINX Ingress Controller..."
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.11.3/deploy/static/provider/cloud/deploy.yaml 2>/dev/null || true

# Install cert-manager
log_info "Installing cert-manager..."
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.16.2/cert-manager.yaml 2>/dev/null || true

# Wait for ingress
log_info "Waiting for NGINX Ingress..."
kubectl wait --namespace ingress-nginx \
    --for=condition=ready pod \
    --selector=app.kubernetes.io/component=controller \
    --timeout=120s 2>/dev/null || log_warn "Ingress controller may still be starting"

# Add local DNS entries
log_info "Add these entries to /etc/hosts for local testing:"
echo ""
echo -e "  ${GREEN}127.0.0.1  dev.app.example.com${NC}"
echo -e "  ${GREEN}127.0.0.1  staging.app.example.com${NC}"
echo -e "  ${GREEN}127.0.0.1  app.example.com${NC}"
echo ""

log_ok "Setup complete!"
echo ""
echo "Next steps:"
echo "  1. Build the Docker image:  make build"
echo "  2. Deploy to development:   make k8s-dev"
echo "  3. Check status:           make status"
echo ""
