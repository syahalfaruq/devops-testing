#!/usr/bin/env bash
# ============================================================
# install-prerequisites.sh
# Script otomatis install semua prerequisites untuk DevOps Demo
# ============================================================

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info()  { echo -e "${BLUE}[INFO]${NC} $1"; }
log_ok()    { echo -e "${GREEN}[OK]${NC} $1"; }
log_warn()  { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }
log_step()  { echo ""; echo -e "${BLUE}━━━ $1 ━━━${NC}"; }

PROJECT_DIR="/Users/syahalfaruq/devops-demo"

echo ""
echo -e "${BLUE}╔══════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║  DevOps Demo - Prerequisites Installer       ║${NC}"
echo -e "${BLUE}╚══════════════════════════════════════════════╝${NC}"
echo ""

# ========================================
# 1. Homebrew
# ========================================
log_step "1/7 - Homebrew"

if command -v brew >/dev/null 2>&1; then
    log_ok "Homebrew sudah terinstall: $(brew --version | head -1)"
else
    log_info "Installing Homebrew..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    log_ok "Homebrew terinstall"
fi

# ========================================
# 2. Helm
# ========================================
log_step "2/7 - Helm"

if command -v helm >/dev/null 2>&1; then
    log_ok "Helm sudah terinstall: $(helm version --short 2>/dev/null)"
else
    log_info "Installing Helm..."
    brew install helm
    log_ok "Helm terinstall"
fi

# ========================================
# 3. GitHub CLI
# ========================================
log_step "3/7 - GitHub CLI"

if command -v gh >/dev/null 2>&1; then
    log_ok "GitHub CLI sudah terinstall: $(gh --version | head -1)"
else
    log_info "Installing GitHub CLI..."
    brew install gh
    log_ok "GitHub CLI terinstall"
fi

# ========================================
# 4. k3d
# ========================================
log_step "4/7 - k3d (Kubernetes local)"

if command -v k3d >/dev/null 2>&1; then
    log_ok "k3d sudah terinstall: $(k3d version | head -1)"
else
    log_info "Installing k3d..."
    brew install k3d
    log_ok "k3d terinstall"
fi

# ========================================
# 5. Docker Desktop check
# ========================================
log_step "5/5 - Docker Desktop"

if command -v docker >/dev/null 2>&1; then
    DOCKER_VERSION=$(docker --version 2>/dev/null)
    log_ok "Docker sudah terinstall: $DOCKER_VERSION"

    if docker info >/dev/null 2>&1; then
        log_ok "Docker daemon sedang berjalan"
    else
        log_warn "Docker daemon TIDAK berjalan"
        log_info "Silakan buka aplikasi Docker Desktop"
        log_info "Tunggu sampai status 'Running' lalu jalankan script ini lagi"
    fi
else
    log_error "Docker BELUM terinstall"
    log_info "Download Docker Desktop dari: https://www.docker.com/products/docker-desktop"
    log_info "Atau install via Homebrew: brew install --cask docker"
fi

# ========================================
# 6. Python Virtual Environment
# ========================================
log_step "6/7 - Python Virtual Environment"

cd "$PROJECT_DIR"

if [ -d ".venv" ]; then
    log_ok "Virtual environment sudah ada"
else
    log_info "Membuat virtual environment..."
    python3 -m venv .venv
    log_ok "Virtual environment dibuat"
fi

log_info "Installing Python dependencies..."
source .venv/bin/activate
pip install --upgrade pip -q
pip install -r app/requirements.txt -q
log_ok "Dependencies terinstall"

# ========================================
# 7. Git setup
# ========================================
log_step "7/7 - Git"

if command -v git >/dev/null 2>&1; then
    log_ok "Git sudah terinstall: $(git --version)"

    # Check if already a git repo
    if [ -d ".git" ]; then
        log_ok "Git repository sudah di-init"
    else
        log_info "Initializing git repository..."
        git init
        git add .
        git commit -m "Initial commit - DevOps Demo Project" 2>/dev/null || true
        log_ok "Git repository di-init"
    fi
else
    log_warn "Git tidak tersedia"
fi

# ========================================
# Summary
# ========================================
echo ""
echo -e "${BLUE}╔══════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║  Installation Summary                       ║${NC}"
echo -e "${BLUE}╚══════════════════════════════════════════════╝${NC}"
echo ""

check_tool() {
    if command -v "$1" >/dev/null 2>&1; then
        echo -e "  ${GREEN}✓${NC} $1"
    else
        echo -e "  ${RED}✗${NC} $1"
    fi
}

echo "Tools:"
check_tool brew
check_tool helm
check_tool gh
check_tool k3d
check_tool docker
check_tool kubectl
check_tool python3
check_tool git

echo ""
echo "Python packages:"
source .venv/bin/activate
for pkg in flask gunicorn pytest prometheus_client bandit safety ruff mypy; do
    if pip show "$pkg" >/dev/null 2>&1; then
        echo -e "  ${GREEN}✓${NC} $pkg"
    else
        echo -e "  ${RED}✗${NC} $pkg"
    fi
done

echo ""
echo -e "${GREEN}Setup selesai!${NC}"
echo ""
echo "Next steps:"
echo "  1. Pastikan Docker Desktop berjalan"
echo "  2. Run tests:              make test"
echo "  3. Run app lokal:          make dev"
echo "  4. Run full stack:         make run-all"
echo "  5. Setup K8s cluster:      ./scripts/setup-rke2.sh"
echo "  6. Deploy ke K8s:          make k8s-dev"
echo ""
echo "Untuk GitHub Actions:"
echo "  1. Login:                  gh auth login"
echo "  2. Create repo:            gh repo create devops-demo --public --source=. --push"
echo ""
