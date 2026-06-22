# DevOps Demo Project

Production-ready DevOps project dengan CI/CD pipeline, Kubernetes manifests, Helm chart, monitoring, dan automation scripts.

## Daftar Isi

- [1. Overview](#1-overview)
- [2. Arsitektur](#2-arsitektur)
- [3. Struktur Project](#3-struktur-project)
- [4. Quick Start](#4-quick-start)
- [5. Aplikasi](#5-aplikasi)
- [6. Docker](#6-docker)
- [7. CI/CD Pipeline](#7-cicd-pipeline)
- [8. Kubernetes (RKE2)](#8-kubernetes-rke2)
- [9. Helm Chart](#9-helm-chart)
- [10. Monitoring](#10-monitoring)
- [11. Makefile Commands](#11-makefile-commands)
- [12. Scripts](#12-scripts)
- [13. Security](#13-security)
- [14. Troubleshooting](#14-troubleshooting)

---

## 1. Overview

Project ini adalah simulasi DevOps production-ready yang mencakup:

| Komponen | Teknologi |
|----------|-----------|
| Aplikasi | Python Flask API |
| Container | Docker (multi-stage build) |
| Orchestration | Docker Compose (local), Kubernetes RKE2 (production) |
| CI/CD | GitHub Actions |
| Deployment | Kustomize + Helm |
| Monitoring | Prometheus + Grafana |
| Ingress | NGINX Ingress Controller |
| TLS | cert-manager (Let's Encrypt) |
| Autoscaling | HPA (Horizontal Pod Autoscaler) |

---

## 2. Arsitektur

### Arsitektur CI/CD

```
┌─────────────────────────────────────────────────────────────────────┐
│                        GitHub Repository                            │
│                                                                     │
│  Push/PR ──► .github/workflows/ci-cd.yml                           │
└─────────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│                        CI Pipeline                                  │
│                                                                     │
│  ┌──────┐   ┌──────┐   ┌──────────┐   ┌───────┐   ┌───────────┐  │
│  │ Lint │──►│ Test │──►│ Security │──►│ Build │──►│Push Image │  │
│  └──────┘   └──────┘   └──────────┘   └───────┘   └───────────┘  │
└─────────────────────────────────────────────────────────────────────┘
                              │
              ┌───────────────┼───────────────┐
              ▼               ▼               ▼
┌─────────────────┐ ┌─────────────────┐ ┌─────────────────┐
│   Development   │ │    Staging      │ │   Production    │
│   (develop)     │ │   (release/*)   │ │   (release/*)   │
│                 │ │                 │ │                 │
│ 1 replica       │ │ 2 replicas      │ │ 3+ replicas     │
│ CPU: 200m       │ │ CPU: 300m       │ │ CPU: 1000m      │
│ Mem: 128Mi      │ │ Mem: 256Mi      │ │ Mem: 512Mi      │
│ DEBUG log       │ │ INFO log        │ │ WARN log        │
└─────────────────┘ └─────────────────┘ └─────────────────┘
              │               │               │
              ▼               ▼               ▼
┌─────────────────────────────────────────────────────────────────────┐
│                        RKE2 Cluster                                 │
│                                                                     │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐                │
│  │   NGINX     │  │  devops-    │  │ Prometheus  │                │
│  │   Ingress   │  │  demo app   │  │ + Grafana   │                │
│  └─────────────┘  └─────────────┘  └─────────────┘                │
└─────────────────────────────────────────────────────────────────────┘
```

### Arsitektur Aplikasi

```
Client Request
      │
      ▼
┌──────────┐     ┌──────────┐     ┌──────────────────────┐
│  NGINX   │────►│  Flask   │────►│  /health, /ready     │
│  :80     │     │  :8080   │     │  /metrics            │
│          │     │          │     │  /api/v1/hello       │
│ Rate     │     │ Gunicorn │     │  /api/v1/info        │
│ Limiting │     │ 4 workers│     │  /api/v1/echo        │
│ TLS      │     │ 2 threads│     └──────────────────────┘
└──────────┘     └──────────┘
```

---

## 3. Struktur Project

```
devops-demo/
├── app/                                # Aplikasi
│   ├── src/
│   │   └── main.py                     # Flask API (86 baris)
│   ├── tests/
│   │   ├── __init__.py
│   │   ├── conftest.py                 # Test configuration
│   │   └── test_app.py                 # 18 unit tests
│   └── requirements.txt                # Python dependencies
│
├── docker/                             # Docker configuration
│   ├── Dockerfile                      # Multi-stage build
│   ├── docker-compose.yml              # Full stack orchestration
│   ├── .dockerignore
│   └── nginx.conf                      # Reverse proxy config
│
├── k8s/                                # Kubernetes manifests
│   ├── base/                           # Base Kustomize
│   │   ├── namespace.yaml
│   │   ├── deployment.yaml
│   │   ├── service.yaml
│   │   ├── configmap.yaml
│   │   ├── ingress.yaml
│   │   ├── hpa.yaml
│   │   ├── pdb.yaml
│   │   └── kustomization.yaml
│   └── overlays/                       # Environment overlays
│       ├── development/
│       │   └── kustomization.yaml
│       ├── staging/
│       │   └── kustomization.yaml
│       └── production/
│           └── kustomization.yaml
│
├── helm/myapp/                         # Helm chart
│   ├── Chart.yaml
│   ├── values.yaml                     # Default values
│   ├── values-dev.yaml                 # Development values
│   ├── values-prod.yaml                # Production values
│   └── templates/
│       ├── _helpers.tpl
│       ├── deployment.yaml
│       ├── service.yaml
│       ├── serviceaccount.yaml
│       ├── configmap.yaml
│       ├── ingress.yaml
│       ├── hpa.yaml
│       └── pdb.yaml
│
├── .github/workflows/
│   └── ci-cd.yml                       # GitHub Actions pipeline
│
├── monitoring/                         # Monitoring stack
│   ├── prometheus/
│   │   ├── prometheus.yml              # Scrape config
│   │   └── alerts.yml                  # Alert rules
│   └── grafana/
│       └── dashboards/
│           └── devops-demo.json        # Grafana dashboard
│
├── scripts/                            # Automation scripts
│   ├── deploy.sh                       # Deploy ke RKE2
│   ├── setup-rke2.sh                   # Setup cluster
│   └── run-cicd-local.sh               # Simulasi CI/CD lokal
│
├── Makefile                            # Automation commands
├── README.md                           # Quick start guide
└── .gitignore
```

---

## 4. Quick Start

### Prerequisites

| Tool | Versi | Keperluan |
|------|-------|-----------|
| Python | 3.11+ | Run app & tests |
| Docker | 24+ | Build & run containers |
| Docker Compose | 2+ | Full stack lokal |
| kubectl | 1.31+ | Kubernetes CLI |
| kustomize | 5+ | K8s manifest management |
| helm | 3.16+ | Helm chart deployment |

### Instalasi Cepat

```bash
# Clone / masuk ke project
cd /Users/syahalfaruq/devops-demo

# 1. Install Python dependencies
make install

# 2. Run tests
make test

# 3. Run aplikasi lokal
make dev

# 4. Run full stack (butuh Docker)
make run-all

# 5. Simulasi CI/CD lokal
./scripts/run-cicd-local.sh
```

---

## 5. Aplikasi

### Deskripsi

Aplikasi Flask sederhana dengan fitur production-ready:
- Structured logging (JSON format)
- Prometheus metrics
- Health & readiness probes
- Graceful error handling

### API Endpoints

| Endpoint | Method | Deskripsi | Contoh |
|----------|--------|-----------|--------|
| `/` | GET | Info aplikasi & daftar endpoint | `curl http://localhost:8080/` |
| `/health` | GET | Health check (liveness) | `curl http://localhost:8080/health` |
| `/ready` | GET | Readiness check | `curl http://localhost:8080/ready` |
| `/metrics` | GET | Prometheus metrics | `curl http://localhost:8080/metrics` |
| `/api/v1/hello` | GET | Hello endpoint | `curl "http://localhost:8080/api/v1/hello?name=DevOps"` |
| `/api/v1/info` | GET | Info aplikasi & request | `curl http://localhost:8080/api/v1/info` |
| `/api/v1/echo` | POST | Echo JSON payload | `curl -X POST -d '{"key":"val"}' http://localhost:8080/api/v1/echo` |

### Contoh Response

**GET /**
```json
{
  "name": "devops-demo",
  "version": "1.0.0",
  "environment": "development",
  "timestamp": "2025-01-15T10:30:00.000000+00:00",
  "endpoints": {
    "health": "/health",
    "ready": "/ready",
    "metrics": "/metrics",
    "api": "/api/v1/hello",
    "info": "/api/v1/info"
  }
}
```

**GET /health**
```json
{
  "status": "healthy",
  "timestamp": "2025-01-15T10:30:00.000000+00:00"
}
```

**GET /api/v1/hello?name=DevOps**
```json
{
  "message": "Hello, DevOps!",
  "timestamp": "2025-01-15T10:30:00.000000+00:00"
}
```

### Environment Variables

| Variable | Default | Deskripsi |
|----------|---------|-----------|
| `APP_NAME` | `devops-demo` | Nama aplikasi |
| `APP_VERSION` | `1.0.0` | Versi aplikasi |
| `ENVIRONMENT` | `development` | Environment name |
| `LOG_LEVEL` | `INFO` | Logging level |
| `LOG_FORMAT` | `json` | Format log (`json` atau `text`) |
| `PORT` | `8080` | Port server |
| `FLASK_DEBUG` | `false` | Debug mode |

### Menjalankan Tests

```bash
# Run semua tests
make test

# Run tests dengan coverage report
cd app && python -m pytest tests/ -v --cov=src --cov-report=term-missing

# Run tests paralel (cepat)
make test-fast

# Run tests untuk CI (dengan XML report)
make test-ci
```

### Test Coverage

```
Name          Stmts   Miss  Cover   Missing
-------------------------------------------
src/main.py      86     10    88%   37, 42-43, 122-123, 203-207
-------------------------------------------
TOTAL            86     10    88%
```

---

## 6. Docker

### Dockerfile Stages

```
┌─────────────────────────────────────────────────────────────┐
│ Stage 1: test (python:3.12-slim)                            │
│   - Install dependencies                                    │
│   - Run Ruff linter                                         │
│   - Run MyPy type checker                                   │
│   - Run pytest (coverage >= 80%)                            │
└─────────────────────────────────────────────────────────────┘
                          │
                          ▼
┌─────────────────────────────────────────────────────────────┐
│ Stage 2: security (python:3.12-slim)                        │
│   - Run Bandit security scan                                │
│   - Run Safety dependency check                             │
└─────────────────────────────────────────────────────────────┘
                          │
                          ▼
┌─────────────────────────────────────────────────────────────┐
│ Stage 3: production (python:3.12-slim)                      │
│   - Non-root user (appuser)                                 │
│   - Read-only root filesystem                               │
│   - Gunicorn WSGI server (4 workers, 2 threads)            │
│   - Health check configured                                 │
│   - Resource: 500m CPU, 256Mi memory                        │
└─────────────────────────────────────────────────────────────┘
```

### Build Image

```bash
# Build production image
make build

# Build dengan custom tag
IMAGE_TAG=v1.0.0 make build

# Build test stage saja
make build-test
```

### Docker Compose Services

| Service | Port | Deskripsi |
|---------|------|-----------|
| `app` | 8080 | Flask API application |
| `nginx` | 80 | Reverse proxy + load balancer |
| `prometheus` | 9090 | Metrics collection |
| `grafana` | 3000 | Visualization dashboard |

```bash
# Start semua services
make run-all

# Start hanya aplikasi
make run

# Lihat logs
make logs

# Stop semua
make stop
```

### Docker Compose Network

```
┌──────────────────────────────────────────────────────────────┐
│                     devops-net (bridge)                       │
│                                                              │
│  ┌────────┐     ┌────────┐     ┌──────────┐                │
│  │ nginx  │────►│  app   │     │ prometheus│                │
│  │  :80   │     │ :8080  │     │  :9090   │                │
│  └────────┘     └────────┘     └──────────┘                │
│       │              │              │                        │
│       │              └──────────────┘                        │
│       │                   │                                  │
│  ┌────────┐          ┌──────────┐                           │
│  │ grafana│◄─────────│ metrics  │                           │
│  │ :3000  │          │ endpoint │                           │
│  └────────┘          └──────────┘                           │
└──────────────────────────────────────────────────────────────┘
```

---

## 7. CI/CD Pipeline

### GitHub Actions Workflow

File: `.github/workflows/ci-cd.yml`

### Pipeline Stages

```
┌─────────────────────────────────────────────────────────────────────┐
│                        TRIGGER                                      │
│  - push ke main / develop / release/*                              │
│  - pull_request ke main / develop                                  │
└─────────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│  JOB 1: lint                                                        │
│  ┌───────────────────────────────────────────────────────────────┐  │
│  │ 1. Checkout code                                              │  │
│  │ 2. Setup Python 3.12                                          │  │
│  │ 3. Cache pip dependencies                                     │  │
│  │ 4. Install dependencies                                       │  │
│  │ 5. Run Ruff linter                                            │  │
│  │ 6. Run Ruff formatter check                                   │  │
│  │ 7. Run MyPy type checking                                     │  │
│  └───────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│  JOB 2: test (matrix: Python 3.11, 3.12)                           │
│  ┌───────────────────────────────────────────────────────────────┐  │
│  │ 1. Checkout code                                              │  │
│  │ 2. Setup Python                                               │  │
│  │ 3. Install dependencies                                       │  │
│  │ 4. Run pytest with coverage (>= 80%)                          │  │
│  │ 5. Upload coverage & test reports                             │  │
│  └───────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│  JOB 3: security                                                    │
│  ┌───────────────────────────────────────────────────────────────┐  │
│  │ 1. Run Bandit security scan                                   │  │
│  │ 2. Run Safety dependency check                                │  │
│  │ 3. Run Trivy filesystem scan                                  │  │
│  │ 4. Upload security reports                                    │  │
│  └───────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│  JOB 4: build (hanya pada push)                                    │
│  ┌───────────────────────────────────────────────────────────────┐  │
│  │ 1. Setup Docker Buildx                                        │  │
│  │ 2. Login ke GHCR                                              │  │
│  │ 3. Extract metadata (tags)                                    │  │
│  │ 4. Build & push Docker image                                  │  │
│  │ 5. Scan image dengan Trivy                                    │  │
│  └───────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────┘
                              │
          ┌───────────────────┼───────────────────┐
          ▼                   ▼                   ▼
┌─────────────────┐ ┌─────────────────┐ ┌─────────────────┐
│  JOB 5:         │ │  JOB 6:         │ │  JOB 7:         │
│  deploy-dev     │ │  deploy-staging │ │  deploy-prod    │
│                 │ │                 │ │                 │
│  Trigger:       │ │  Trigger:       │ │  Trigger:       │
│  branch: develop│ │  branch:        │ │  branch:        │
│                 │ │  release/*      │ │  release/*      │
│  Steps:         │ │                 │ │  Needs:         │
│  - kubectl      │ │  Steps:         │ │  deploy-staging │
│  - kustomize    │ │  - kubectl      │ │                 │
│  - rollout      │ │  - kustomize    │ │  Steps:         │
│  - smoke test   │ │  - rollout      │ │  - kubectl      │
│                 │ │  - integration  │ │  - kustomize    │
│                 │ │    test         │ │  - rollout      │
│                 │ │                 │ │  - verify       │
└─────────────────┘ └─────────────────┘ └─────────────────┘
                                                  │
                                                  ▼
                                        ┌─────────────────┐
                                        │  JOB 8:         │
                                        │  notify         │
                                        │                 │
                                        │  - Slack/Teams  │
                                        │  - Success/     │
                                        │    Failure      │
                                        └─────────────────┘
```

### Image Tags

| Event | Tags |
|-------|------|
| Push ke `main` | `latest`, `sha-<commit>` |
| Push ke `develop` | `develop`, `sha-<commit>` |
| Push ke `release/v1.0` | `release-v1.0`, `sha-<commit>` |
| Tag `v1.0.0` | `1.0.0`, `1.0`, `1`, `latest` |

### GitHub Secrets yang Dibutuhkan

| Secret | Deskripsi |
|--------|-----------|
| `GITHUB_TOKEN` | Auto-generated, untuk push ke GHCR |
| `KUBE_CONFIG_DEV` | Base64-encoded kubeconfig untuk dev cluster |
| `KUBE_CONFIG_STAGING` | Base64-encoded kubeconfig untuk staging cluster |
| `KUBE_CONFIG_PROD` | Base64-encoded kubeconfig untuk production cluster |

```bash
# Generate kubeconfig secret
cat ~/.kube/config | base64 | pbcopy
# Paste ke GitHub Secrets
```

---

## 8. Kubernetes (RKE2)

### Namespace Strategy

| Namespace | Environment | Replicas | Resources |
|-----------|-------------|----------|-----------|
| `dev` | Development | 1 | 50m CPU / 64Mi mem |
| `staging` | Staging | 2 | 100m CPU / 128Mi mem |
| `production` | Production | 3+ | 200m CPU / 256Mi mem |

### Deployment Configuration

```yaml
Strategy: RollingUpdate
  maxSurge: 1
  maxUnavailable: 0

Probes:
  startupProbe:  /health  (5s interval, 12 retries)
  livenessProbe: /health  (15s interval, 3 retries)
  readinessProbe: /ready  (10s interval, 3 retries)

Security:
  runAsNonRoot: true
  runAsUser: 1000
  readOnlyRootFilesystem: true
  capabilities: ALL dropped

Topology:
  spreadConstraints: kubernetes.io/hostname (maxSkew: 1)
```

### Horizontal Pod Autoscaler

```yaml
minReplicas: 2
maxReplicas: 10
metrics:
  - cpu: 70% target
  - memory: 80% target
scaleDown:
  stabilization: 300s
scaleUp:
  stabilization: 30s
```

### Pod Disruption Budget

```yaml
minAvailable: 1
```

### Deploy dengan Kustomize

```bash
# Development
make k8s-dev

# Staging
make k8s-staging

# Production
make k8s-prod

# Delete
make k8s-delete-dev
make k8s-delete-staging
make k8s-delete-prod
```

### Deploy dengan Script

```bash
# Deploy
./scripts/deploy.sh development deploy
./scripts/deploy.sh staging deploy
./scripts/deploy.sh production deploy

# Status
./scripts/deploy.sh production status

# Logs
./scripts/deploy.sh production logs

# Delete
./scripts/deploy.sh development delete
```

### Manual kubectl Commands

```bash
# Apply base manifests
kubectl apply -k k8s/base

# Apply development overlay
kubectl apply -k k8s/overlays/development

# Check status
kubectl get all -n dev -l app.kubernetes.io/name=devops-demo

# Check pods
kubectl get pods -n dev -w

# View logs
kubectl logs -l app.kubernetes.io/name=devops-demo -n dev -f

# Port forward (untuk testing)
kubectl port-forward svc/devops-demo 8080:8080 -n dev

# Check rollout
kubectl rollout status deployment/devops-demo -n dev

# Rollback
kubectl rollout undo deployment/devops-demo -n dev
```

### RKE2 Specific Notes

RKE2 (Rancher Kubernetes Engine 2) adalah Kubernetes distribution yang:
- CIS Kubernetes Benchmark compliant
- Menggunakan containerd sebagai CRI
- Menggunakan etcd untuk storage
- Mendukung HelmChart CRD

Untuk deploy ke RKE2:

```bash
# 1. Export kubeconfig dari RKE2
export KUBECONFIG=/etc/rancher/rke2/rke2.yaml

# 2. Atau copy ke lokal
sudo cp /etc/rancher/rke2/rke2.yaml ~/.kube/config
sudo chown $(whoami) ~/.kube/config

# 3. Deploy
./scripts/deploy.sh production deploy
```

---

## 9. Helm Chart

### Chart Structure

```
helm/myapp/
├── Chart.yaml           # Chart metadata
├── values.yaml          # Default values
├── values-dev.yaml      # Development override
├── values-prod.yaml     # Production override
└── templates/
    ├── _helpers.tpl     # Template helpers
    ├── deployment.yaml
    ├── service.yaml
    ├── serviceaccount.yaml
    ├── configmap.yaml
    ├── ingress.yaml
    ├── hpa.yaml
    └── pdb.yaml
```

### Install dengan Helm

```bash
# Lint chart
make helm-lint

# Preview rendered templates
make helm-template

# Install ke development
make helm-install-dev

# Install ke production
make helm-install-prod

# Uninstall
make helm-uninstall-dev
make helm-uninstall-prod
```

### Helm Values Comparison

| Parameter | Dev | Production |
|-----------|-----|------------|
| `replicaCount` | 1 | 3 |
| `image.pullPolicy` | IfNotPresent | IfNotPresent |
| `resources.requests.cpu` | 50m | 200m |
| `resources.requests.memory` | 64Mi | 256Mi |
| `resources.limits.cpu` | 200m | 1000m |
| `resources.limits.memory` | 128Mi | 512Mi |
| `autoscaling.enabled` | false | true |
| `autoscaling.minReplicas` | - | 3 |
| `autoscaling.maxReplicas` | - | 20 |
| `pdb.enabled` | false | true |
| `pdb.minAvailable` | - | 2 |
| `ingress.enabled` | true | true |
| `env.LOG_LEVEL` | DEBUG | WARN |
| `env.LOG_FORMAT` | text | json |

### Custom Helm Install

```bash
# Dengan custom values
helm upgrade --install myapp-dev helm/myapp \
  --namespace dev --create-namespace \
  --values helm/myapp/values-dev.yaml \
  --set image.repository=ghcr.io/your-org/devops-demo \
  --set image.tag=sha-abc123 \
  --set replicaCount=2 \
  --wait --timeout=300s

# Dengan values file custom
helm upgrade --install myapp-prod helm/myapp \
  --namespace production --create-namespace \
  -f my-custom-values.yaml \
  --wait --timeout=600s
```

---

## 10. Monitoring

### Prometheus

**URL**: http://localhost:9090

#### Scrape Targets

| Job | Target | Interval |
|-----|--------|----------|
| `prometheus` | localhost:9090 | 15s |
| `devops-demo` | app:8080 | 10s |
| `kubernetes-pods` | auto-discovery | 15s |
| `kubernetes-nodes` | auto-discovery | 15s |

#### Alert Rules

| Alert | Condition | Severity |
|-------|-----------|----------|
| `HighErrorRate` | Error rate > 5% for 2m | critical |
| `HighLatency` | p95 latency > 2s for 5m | warning |
| `PodCrashLooping` | Restart rate > 0 for 15m | critical |
| `HighCPUUsage` | CPU > 80% for 5m | warning |
| `HighMemoryUsage` | Memory > 85% for 5m | warning |
| `DeploymentReplicasMismatch` | Replicas mismatch for 10m | warning |
| `PodNotReady` | Pod not ready for 5m | warning |

### Grafana

**URL**: http://localhost:3000
**Login**: admin / admin123

#### Dashboard Panels

| Panel | Metric | Type |
|-------|--------|------|
| Request Rate | `rate(http_requests_total[5m])` | Time series |
| Response Time (p95) | `histogram_quantile(0.95, ...)` | Time series |
| Error Rate (%) | `rate(5xx) / rate(total)` | Stat |
| Active Requests | `http_active_requests` | Stat |
| Pod CPU Usage | `container_cpu_usage_seconds_total` | Time series |
| Pod Memory Usage | `container_memory_working_set_bytes` | Time series |

### Metrics Endpoint

Aplikasi mengekspos metrics di `/metrics`:

```
# HELP http_requests_total Total HTTP requests
# TYPE http_requests_total counter
http_requests_total{method="GET",endpoint="health",status="200"} 42.0

# HELP http_request_duration_seconds HTTP request latency
# TYPE http_request_duration_seconds histogram
http_request_duration_seconds_bucket{le="0.005"} 35.0
http_request_duration_seconds_bucket{le="0.01"} 40.0
...

# HELP http_active_requests Number of active HTTP requests
# TYPE http_active_requests gauge
http_active_requests 2.0

# HELP app_info Application info
# TYPE app_info gauge
app_info{version="1.0.0",environment="production"} 1.0
```

---

## 11. Makefile Commands

### Development

| Command | Deskripsi |
|---------|-----------|
| `make help` | Tampilkan semua perintah |
| `make install` | Install Python dependencies |
| `make dev` | Run development server |

### Testing

| Command | Deskripsi |
|---------|-----------|
| `make test` | Run unit tests dengan coverage |
| `make test-fast` | Run tests paralel |
| `make test-ci` | Run tests untuk CI (XML report) |
| `make smoke-test` | Smoke test terhadap running app |
| `make load-test` | Load test (butuh `hey`) |

### Code Quality

| Command | Deskripsi |
|---------|-----------|
| `make lint` | Run Ruff linter & formatter check |
| `make lint-fix` | Fix lint issues otomatis |
| `make typecheck` | Run MyPy type checking |

### Security

| Command | Deskripsi |
|---------|-----------|
| `make security` | Run Bandit + Safety |
| `make security-report` | Generate security report (JSON) |

### Docker

| Command | Deskripsi |
|---------|-----------|
| `make build` | Build Docker image |
| `make build-test` | Build test stage |
| `make run` | Run app dengan Docker Compose |
| `make run-all` | Run full stack |
| `make stop` | Stop semua services |
| `make logs` | View logs |
| `make push` | Push image ke registry |

### Kubernetes

| Command | Deskripsi |
|---------|-----------|
| `make k8s-validate` | Validate K8s manifests |
| `make k8s-dev` | Deploy ke development |
| `make k8s-staging` | Deploy ke staging |
| `make k8s-prod` | Deploy ke production |
| `make k8s-delete-dev` | Delete dev deployment |
| `make k8s-delete-staging` | Delete staging deployment |
| `make k8s-delete-prod` | Delete production deployment |

### Helm

| Command | Deskripsi |
|---------|-----------|
| `make helm-lint` | Lint Helm chart |
| `make helm-template` | Render templates |
| `make helm-install-dev` | Install ke dev |
| `make helm-install-prod` | Install ke production |
| `make helm-uninstall-dev` | Uninstall dev |
| `make helm-uninstall-prod` | Uninstall production |

### CI/CD

| Command | Deskripsi |
|---------|-----------|
| `make ci` | Run full CI pipeline |
| `make cd` | Run CI + build |

### Utilities

| Command | Deskripsi |
|---------|-----------|
| `make status` | Show status semua services |
| `make info` | Show project info |
| `make clean` | Clean up semuanya |

---

## 12. Scripts

### deploy.sh

Script deployment untuk RKE2 cluster.

```bash
# Usage
./scripts/deploy.sh <environment> <action>

# Environments: development, staging, production
# Actions: deploy, helm, delete, status, logs

# Contoh
./scripts/deploy.sh development deploy    # Deploy ke dev
./scripts/deploy.sh staging deploy        # Deploy ke staging
./scripts/deploy.sh production deploy     # Deploy ke production
./scripts/deploy.sh production status     # Cek status
./scripts/deploy.sh production logs       # Lihat logs
./scripts/deploy.sh development delete    # Hapus deployment
```

**Environment Variables:**
| Variable | Default | Deskripsi |
|----------|---------|-----------|
| `IMAGE_REGISTRY` | `ghcr.io/your-org` | Container registry |
| `IMAGE_TAG` | `git SHA` | Image tag |

### setup-rke2.sh

Setup local Kubernetes cluster menggunakan k3d.

```bash
./scripts/setup-rke2.sh
```

**Apa yang diinstall:**
- k3d cluster (1 server, 2 agents)
- NGINX Ingress Controller
- cert-manager

**Environment Variables:**
| Variable | Default | Deskripsi |
|----------|---------|-----------|
| `CLUSTER_NAME` | `devops-demo` | Nama cluster |
| `K3S_VERSION` | `v1.31.2-k3s1` | K3s version |

### run-cicd-local.sh

Simulasi CI/CD pipeline secara lokal.

```bash
./scripts/run-cicd-local.sh
```

**Stages:**
1. Lint & Code Quality (Ruff)
2. Type Checking (MyPy)
3. Security Scanning (Bandit)
4. Unit Tests (pytest)
5. Docker Build
6. Container Smoke Test
7. Kubernetes Manifest Validation

---

## 13. Security

### Security Features

| Feature | Implementation |
|---------|----------------|
| Non-root container | `USER appuser` di Dockerfile |
| Read-only filesystem | `readOnlyRootFilesystem: true` |
| Dropped capabilities | `capabilities.drop: [ALL]` |
| Seccomp profile | `type: RuntimeDefault` |
| No privilege escalation | `allowPrivilegeEscalation: false` |
| Service account token | `automountServiceAccountToken: false` |
| Security scanning | Bandit, Safety, Trivy |
| Dependency check | Safety |
| TLS | cert-manager + Let's Encrypt |
| Rate limiting | NGINX ingress annotation |

### Security Scanning

```bash
# Run semua security checks
make security

# Generate report
make security-report
```

### Pod Security Standards

Deployment mengikuti Pod Security Standards `restricted`:

```yaml
securityContext:
  runAsNonRoot: true
  runAsUser: 1000
  runAsGroup: 1000
  fsGroup: 1000
  seccompProfile:
    type: RuntimeDefault
  allowPrivilegeEscalation: false
  readOnlyRootFilesystem: true
  capabilities:
    drop:
      - ALL
```

---

## 14. Troubleshooting

### Common Issues

#### Docker tidak berjalan
```
ERROR: Cannot connect to the Docker daemon
```
**Solusi**: Jalankan Docker Desktop atau Colima:
```bash
colima start
```

#### Tests gagal - import error
```
ModuleNotFoundError: No module named 'app'
```
**Solusi**: Pastikan menjalankan tests dari folder `app/`:
```bash
cd app && python -m pytest tests/ -v
```

#### Kubernetes - pods tidak ready
```bash
# Cek pod status
kubectl get pods -n dev

# Cek events
kubectl describe pod <pod-name> -n dev

# Cek logs
kubectl logs <pod-name> -n dev

# Common causes:
# - Image pull error (cek image name/tag)
# - Resource limits (cek node resources)
# - Health check failing (cek /health endpoint)
```

#### Helm install gagal
```bash
# Debug dengan --dry-run
helm upgrade --install myapp helm/myapp \
  --namespace dev --create-namespace \
  --values helm/myapp/values-dev.yaml \
  --dry-run --debug

# Cek rendered templates
helm template myapp helm/myapp --values helm/myapp/values-dev.yaml
```

#### Ingress tidak bisa diakses
```bash
# Cek ingress controller
kubectl get pods -n ingress-nginx

# Cek ingress resource
kubectl get ingress -n dev

# Pastikan /etc/hosts sudah di-set
127.0.0.1  dev.app.example.com
```

#### Prometheus tidak scrape metrics
```bash
# Cek targets di Prometheus UI
# http://localhost:9090/targets

# Pastikan annotation di pod:
# prometheus.io/scrape: "true"
# prometheus.io/port: "8080"
# prometheus.io/path: "/metrics"
```

### Debug Commands

```bash
# Port forward ke pod
kubectl port-forward pod/<pod-name> 8080:8080 -n dev

# Exec ke pod
kubectl exec -it <pod-name> -n dev -- /bin/sh

# Check resource usage
kubectl top pods -n dev
kubectl top nodes

# Check events
kubectl get events -n dev --sort-by='.lastTimestamp'

# Describe resource
kubectl describe deployment devops-demo -n dev
kubectl describe svc devops-demo -n dev
kubectl describe ingress devops-demo -n dev
```

---

## Environment Variables Reference

### Aplikasi

| Variable | Default | Description |
|----------|---------|-------------|
| `APP_NAME` | `devops-demo` | Application name |
| `APP_VERSION` | `1.0.0` | Application version |
| `ENVIRONMENT` | `development` | Environment name |
| `LOG_LEVEL` | `INFO` | Log level (DEBUG, INFO, WARN, ERROR) |
| `LOG_FORMAT` | `json` | Log format (json, text) |
| `PORT` | `8080` | Server port |
| `FLASK_DEBUG` | `false` | Flask debug mode |

### Build

| Variable | Default | Description |
|----------|---------|-------------|
| `IMAGE_REGISTRY` | `ghcr.io/your-org` | Container registry |
| `IMAGE_TAG` | `latest` | Image tag |
| `APP_VERSION` | `1.0.0` | App version for build |

### Deployment

| Variable | Default | Description |
|----------|---------|-------------|
| `CLUSTER_NAME` | `devops-demo` | k3d cluster name |
| `K3S_VERSION` | `v1.31.2-k3s1` | k3s version |
| `KUBECONFIG` | `~/.kube/config` | kubeconfig path |

---

## License

MIT License - bebas digunakan untuk keperluan belajar dan production.
