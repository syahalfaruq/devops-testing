#!/usr/bin/env bash
# ============================================================
# run-cicd-local.sh - Simulate CI/CD pipeline locally
# ============================================================

set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_DIR"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

PASS=0
FAIL=0

step() {
    echo ""
    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${BLUE}  STEP: $1${NC}"
    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
}

pass() { echo -e "${GREEN}[PASS]${NC} $1"; ((PASS++)); }
fail() { echo -e "${RED}[FAIL]${NC} $1"; ((FAIL++)); }

echo ""
echo -e "${BLUE}╔══════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║  DevOps Demo - Local CI/CD Simulation       ║${NC}"
echo -e "${BLUE}╚══════════════════════════════════════════════╝${NC}"
echo ""
echo "Starting at: $(date)"
echo ""

# ---- Stage 1: Lint ----
step "1/7 - Lint & Code Quality"
if python -m ruff check app/src/ app/tests/ 2>/dev/null; then
    pass "Ruff linting"
else
    fail "Ruff linting"
fi

if python -m ruff format --check app/src/ app/tests/ 2>/dev/null; then
    pass "Ruff formatting"
else
    fail "Ruff formatting"
fi

# ---- Stage 2: Type Check ----
step "2/7 - Type Checking"
if python -m mypy app/src/ --ignore-missing-imports 2>/dev/null; then
    pass "MyPy type checking"
else
    fail "MyPy type checking"
fi

# ---- Stage 3: Security ----
step "3/7 - Security Scanning"
if python -m bandit -r app/src/ -ll 2>/dev/null; then
    pass "Bandit security scan"
else
    fail "Bandit security scan"
fi

# ---- Stage 4: Unit Tests ----
step "4/7 - Unit Tests"
if cd app && python -m pytest tests/ -v --cov=src --cov-report=term-missing --cov-fail-under=80 2>/dev/null; then
    pass "Unit tests"
else
    fail "Unit tests"
fi
cd "$PROJECT_DIR"

# ---- Stage 5: Build Docker Image ----
step "5/7 - Build Docker Image"
IMAGE="devops-demo:local"
if docker build -f docker/Dockerfile -t "$IMAGE" --target production . 2>/dev/null; then
    pass "Docker build"
else
    fail "Docker build"
fi

# ---- Stage 6: Container Smoke Test ----
step "6/7 - Container Smoke Test"
CONTAINER_ID=$(docker run -d -p 18080:8080 "$IMAGE" 2>/dev/null)
sleep 5

if curl -sf http://localhost:18080/health >/dev/null 2>&1; then
    pass "Health check"
else
    fail "Health check"
fi

if curl -sf http://localhost:18080/api/v1/hello >/dev/null 2>&1; then
    pass "API endpoint"
else
    fail "API endpoint"
fi

# Cleanup container
docker stop "$CONTAINER_ID" >/dev/null 2>&1
docker rm "$CONTAINER_ID" >/dev/null 2>&1

# ---- Stage 7: Validate K8s Manifests ----
step "7/7 - Validate Kubernetes Manifests"
if kubectl apply --dry-run=client -k k8s/base 2>/dev/null; then
    pass "K8s base manifests"
else
    fail "K8s base manifests (kubectl may not be available)"
fi

# ---- Summary ----
echo ""
echo -e "${BLUE}╔══════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║  CI/CD Pipeline Summary                     ║${NC}"
echo -e "${BLUE}╚══════════════════════════════════════════════╝${NC}"
echo ""
echo -e "  ${GREEN}Passed: $PASS${NC}"
echo -e "  ${RED}Failed: $FAIL${NC}"
echo ""

if [ "$FAIL" -gt 0 ]; then
    echo -e "${RED}Pipeline completed with failures.${NC}"
    exit 1
else
    echo -e "${GREEN}Pipeline completed successfully!${NC}"
    echo ""
    echo "Next steps:"
    echo "  make run-all     # Start full stack locally"
    echo "  make k8s-dev     # Deploy to Kubernetes"
    echo ""
fi
