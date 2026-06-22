#!/usr/bin/env bash
# ============================================================
# deploy.sh - Deployment script for RKE2
# Supports: development, staging, production
# ============================================================

set -euo pipefail

# ---- Configuration ----
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
APP_NAME="devops-demo"
IMAGE_REGISTRY="${IMAGE_REGISTRY:-ghcr.io/your-org}"
IMAGE_TAG="${IMAGE_TAG:-$(git rev-parse --short HEAD 2>/dev/null || echo 'latest')}"
IMAGE="${IMAGE_REGISTRY}/${APP_NAME}:${IMAGE_TAG}"
ENVIRONMENT="${1:-development}"
ACTION="${2:-deploy}"
KUSTOMIZE_DIR="${PROJECT_DIR}/k8s/overlays/${ENVIRONMENT}"
HELM_CHART="${PROJECT_DIR}/helm/myapp"

# ---- Colors ----
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info()  { echo -e "${BLUE}[INFO]${NC} $1"; }
log_ok()    { echo -e "${GREEN}[OK]${NC} $1"; }
log_warn()  { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# ---- Functions ----
usage() {
    echo "Usage: $0 <environment> <action>"
    echo ""
    echo "Environments: development, staging, production"
    echo "Actions:      deploy, delete, status, logs"
    echo ""
    echo "Examples:"
    echo "  $0 development deploy"
    echo "  $0 production status"
    echo "  $0 staging delete"
    exit 1
}

check_prerequisites() {
    log_info "Checking prerequisites..."

    command -v kubectl >/dev/null 2>&1 || { log_error "kubectl not found"; exit 1; }
    command -v kustomize >/dev/null 2>&1 || { log_error "kustomize not found"; exit 1; }

    if ! kubectl cluster-info >/dev/null 2>&1; then
        log_error "Cannot connect to Kubernetes cluster"
        exit 1
    fi

    if [ ! -d "$KUSTOMIZE_DIR" ]; then
        log_error "Kustomize directory not found: $KUSTOMIZE_DIR"
        exit 1
    fi

    log_ok "Prerequisites check passed"
}

deploy_kustomize() {
    log_info "Deploying to ${ENVIRONMENT} using Kustomize..."
    log_info "Image: ${IMAGE}"

    cd "$KUSTOMIZE_DIR"
    kustomize edit set image app-image="${IMAGE}"

    log_info "Applying manifests..."
    kustomize build . | kubectl apply -f -

    log_info "Waiting for rollout..."
    local prefix=""
    case "$ENVIRONMENT" in
        development) prefix="dev-" ;;
        staging)     prefix="staging-" ;;
        production)  prefix="prod-" ;;
    esac

    kubectl rollout status deployment/${prefix}${APP_NAME} -n "$ENVIRONMENT" --timeout=300s

    log_ok "Deployment to ${ENVIRONMENT} completed!"
    show_status
}

deploy_helm() {
    log_info "Deploying to ${ENVIRONMENT} using Helm..."

    local values_file="${HELM_CHART}/values.yaml"
    case "$ENVIRONMENT" in
        development) values_file="${HELM_CHART}/values-dev.yaml" ;;
        production)  values_file="${HELM_CHART}/values-prod.yaml" ;;
    esac

    local release_name="${APP_NAME}-${ENVIRONMENT}"

    helm upgrade --install "$release_name" "$HELM_CHART" \
        --namespace "$ENVIRONMENT" --create-namespace \
        --values "$values_file" \
        --set image.tag="$IMAGE_TAG" \
        --set image.repository="${IMAGE_REGISTRY}/${APP_NAME}" \
        --wait --timeout=300s

    log_ok "Helm deployment to ${ENVIRONMENT} completed!"
}

delete_deployment() {
    log_warn "Deleting deployment in ${ENVIRONMENT}..."
    kubectl delete -k "$KUSTOMIZE_DIR"
    log_ok "Deployment deleted"
}

show_status() {
    log_info "Status for ${ENVIRONMENT}:"
    echo ""
    kubectl get all -n "$ENVIRONMENT" -l app.kubernetes.io/name="$APP_NAME" 2>/dev/null || \
        log_warn "No resources found in namespace ${ENVIRONMENT}"
    echo ""
}

show_logs() {
    log_info "Logs for ${ENVIRONMENT}:"
    local prefix=""
    case "$ENVIRONMENT" in
        development) prefix="dev-" ;;
        staging)     prefix="staging-" ;;
        production)  prefix="prod-" ;;
    esac
    kubectl logs -l app.kubernetes.io/name="$APP_NAME" -n "$ENVIRONMENT" --tail=50 -f 2>/dev/null || \
        log_warn "No pods found"
}

# ---- Main ----
if [ $# -lt 1 ]; then
    usage
fi

if [[ ! "$ENVIRONMENT" =~ ^(development|staging|production)$ ]]; then
    log_error "Invalid environment: $ENVIRONMENT"
    usage
fi

echo ""
echo -e "${BLUE}╔══════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║  DevOps Demo - Deployment Script             ║${NC}"
echo -e "${BLUE}╚══════════════════════════════════════════════╝${NC}"
echo ""
log_info "Environment: ${ENVIRONMENT}"
log_info "Image:       ${IMAGE}"
log_info "Action:      ${ACTION}"
echo ""

check_prerequisites

case "$ACTION" in
    deploy)  deploy_kustomize ;;
    helm)    deploy_helm ;;
    delete)  delete_deployment ;;
    status)  show_status ;;
    logs)    show_logs ;;
    *)
        log_error "Invalid action: $ACTION"
        usage
        ;;
esac
