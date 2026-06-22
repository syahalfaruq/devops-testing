# DevOps Demo Project

Production-ready DevOps project dengan CI/CD pipeline, Kubernetes manifests, Helm chart, monitoring, dan automation scripts.

## Quick Start

### Install Semua Prerequisites (One-liner)

```bash
# Jalankan script otomatis
./scripts/install-prerequisites.sh
```

Script ini akan install: Homebrew, Helm, GitHub CLI, k3d, Python venv + dependencies.

### Manual Quick Start

```bash
# 1. Install dependencies
make install

# 2. Run locally
make dev

# 3. Run full stack (Docker Compose)
make run-all

# 4. Run CI/CD simulation locally
./scripts/run-cicd-local.sh
```

### Setup Checklist Lengkap

Lihat [docs/SETUP_CHECKLIST.md](docs/SETUP_CHECKLIST.md) untuk panduan step-by-step.

## Project Structure

```
devops-demo/
├── app/                        # Application source code
│   ├── src/
│   │   └── main.py             # Flask API application
│   ├── tests/
│   │   ├── conftest.py         # Test configuration
│   │   └── test_app.py         # Unit tests
│   └── requirements.txt        # Python dependencies
├── docker/
│   ├── Dockerfile              # Multi-stage Docker build
│   ├── docker-compose.yml      # Full stack orchestration
│   ├── .dockerignore
│   └── nginx.conf              # Nginx reverse proxy config
├── k8s/
│   ├── base/                   # Base Kustomize manifests
│   │   ├── namespace.yaml
│   │   ├── deployment.yaml
│   │   ├── service.yaml
│   │   ├── configmap.yaml
│   │   ├── ingress.yaml
│   │   ├── hpa.yaml
│   │   ├── pdb.yaml
│   │   └── kustomization.yaml
│   └── overlays/
│       ├── development/        # Dev environment overlay
│       ├── staging/            # Staging environment overlay
│       └── production/         # Production environment overlay
├── helm/
│   └── myapp/                  # Helm chart
│       ├── Chart.yaml
│       ├── values.yaml         # Default values
│       ├── values-dev.yaml     # Dev values
│       ├── values-prod.yaml    # Production values
│       └── templates/          # Helm templates
├── .github/
│   └── workflows/
│       └── ci-cd.yml           # GitHub Actions CI/CD pipeline
├── monitoring/
│   ├── prometheus/
│   │   ├── prometheus.yml      # Prometheus config
│   │   └── alerts.yml          # Alert rules
│   └── grafana/
│       └── dashboards/         # Grafana dashboards
├── scripts/
│   ├── deploy.sh               # Deployment script
│   ├── setup-rke2.sh           # RKE2 cluster setup
│   └── run-cicd-local.sh       # Local CI/CD simulation
├── Makefile                    # Automation commands
└── .gitignore
```

## CI/CD Pipeline

```
Push/PR ──► Lint ──► Test ──► Security ──► Build ──► Push Image ──► Deploy Dev ──► Deploy Staging ──► Deploy Prod
```

### Pipeline Stages

1. **Lint & Code Quality** - Ruff, MyPy
2. **Unit Tests** - pytest with coverage (min 80%)
3. **Security Scan** - Bandit, Safety, Trivy
4. **Build & Push** - Docker multi-stage build, push to GHCR
5. **Deploy Development** - Auto deploy on `develop` branch
6. **Deploy Staging** - Auto deploy on `release/*` branch
7. **Deploy Production** - After staging passes
8. **Notify** - Slack/Teams notification

## Makefile Commands

| Command | Description |
|---------|-------------|
| `make install` | Install Python dependencies |
| `make dev` | Run development server |
| `make test` | Run unit tests |
| `make lint` | Run linters |
| `make security` | Run security scans |
| `make build` | Build Docker image |
| `make run-all` | Start full stack with Docker Compose |
| `make k8s-dev` | Deploy to development namespace |
| `make k8s-staging` | Deploy to staging namespace |
| `make k8s-prod` | Deploy to production namespace |
| `make helm-install-dev` | Install Helm chart (dev) |
| `make helm-install-prod` | Install Helm chart (prod) |
| `make ci` | Run full CI pipeline locally |
| `make smoke-test` | Run smoke tests |
| `make clean` | Clean up everything |

## Deployment

### Using Kustomize (Recommended for RKE2)

```bash
# Deploy to development
./scripts/deploy.sh development deploy

# Deploy to staging
./scripts/deploy.sh staging deploy

# Deploy to production
./scripts/deploy.sh production deploy

# Check status
./scripts/deploy.sh production status

# View logs
./scripts/deploy.sh production logs

# Delete deployment
./scripts/deploy.sh development delete
```

### Using Helm

```bash
# Install to development
make helm-install-dev

# Install to production
make helm-install-prod

# Uninstall
make helm-uninstall-dev
make helm-uninstall-prod
```

## RKE2 Setup

```bash
# Setup local cluster (uses k3d for development)
./scripts/setup-rke2.sh

# Add to /etc/hosts
127.0.0.1  dev.app.example.com
127.0.0.1  staging.app.example.com
127.0.0.1  app.example.com
```

## API Endpoints

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/` | GET | App info & available endpoints |
| `/health` | GET | Health check |
| `/ready` | GET | Readiness check |
| `/metrics` | GET | Prometheus metrics |
| `/api/v1/hello` | GET | Hello endpoint (param: `name`) |
| `/api/v1/info` | GET | App & request info |
| `/api/v1/echo` | POST | Echo back JSON payload |

## Monitoring

- **Prometheus**: http://localhost:9090
- **Grafana**: http://localhost:3000 (admin/admin123)
- **App Metrics**: http://localhost:8080/metrics

## Security Features

- Non-root Docker container
- Read-only root filesystem
- Security scanning (Bandit, Safety, Trivy)
- Network policies ready
- Pod Security Standards (restricted)
- TLS via cert-manager
- Rate limiting on ingress
