# DevOps Demo - Documentation Index

Selamat datang di dokumentasi lengkap DevOps Demo Project.

## Dokumentasi

| File | Deskripsi |
|------|-----------|
| [README.md](README.md) | Dokumentasi utama - overview, quick start, semua fitur |
| [CI_CD.md](CI_CD.md) | CI/CD Pipeline - GitHub Actions workflow detail |
| [KUBERNETES.md](KUBERNETES.md) | Kubernetes & RKE2 - deployment, operations, networking |
| [MONITORING.md](MONITORING.md) | Monitoring - Prometheus, Grafana, alerting |
| [SECURITY.md](SECURITY.md) | Security - container, K8s, CI/CD security |

## Quick Links

### Untuk Pemula

1. Mulai dari [README.md](README.md) - Quick Start
2. Pelajari [CI/CD Pipeline](CI_CD.md) - Bagaimana otomatisasi bekerja
3. Setup [Kubernetes](KUBERNETES.md) - Deploy ke cluster

### Untuk DevOps Engineers

1. [Kubernetes Deployment](KUBERNETES.md) - Kustomize & Helm
2. [Monitoring Setup](MONITORING.md) - Prometheus & Grafana
3. [Security Configuration](SECURITY.md) - Security best practices

### Untuk Security Team

1. [Security Documentation](SECURITY.md) - Full security guide
2. [CI/CD Security](CI_CD.md) - Pipeline security checks
3. [Container Security](SECURITY.md#container-security) - Dockerfile security

## Project Structure

```
devops-demo/
├── docs/                               # Dokumentasi
│   ├── README.md                       # Dokumentasi utama
│   ├── CI_CD.md                        # CI/CD pipeline
│   ├── KUBERNETES.md                   # Kubernetes & RKE2
│   ├── MONITORING.md                   # Monitoring stack
│   └── SECURITY.md                     # Security guide
├── app/                                # Aplikasi
├── docker/                             # Docker config
├── k8s/                                # Kubernetes manifests
├── helm/                               # Helm chart
├── .github/workflows/                  # CI/CD pipeline
├── monitoring/                         # Monitoring config
├── scripts/                            # Automation scripts
└── Makefile                            # Commands
```

## Architecture Overview

```
Developer ──► Git Push ──► GitHub Actions ──► Build ──► Push Image
                                                        │
                                    ┌───────────────────┼───────────────────┐
                                    ▼                   ▼                   ▼
                              Development           Staging            Production
                              (RKE2)                (RKE2)             (RKE2)
                                    │                   │                   │
                                    └───────────────────┼───────────────────┘
                                                        ▼
                                              Prometheus + Grafana
```

## Key Commands

```bash
# Quick start
make install                 # Install dependencies
make test                    # Run tests
make dev                     # Run locally
make run-all                 # Run full stack (Docker)

# CI/CD
make ci                      # Run CI pipeline locally
./scripts/run-cicd-local.sh  # Full CI/CD simulation

# Kubernetes
make k8s-dev                 # Deploy to dev
make k8s-staging             # Deploy to staging
make k8s-prod                # Deploy to production

# Helm
make helm-install-dev        # Helm install dev
make helm-install-prod       # Helm install prod

# Monitoring
make run-all                 # Includes Prometheus + Grafana
```

## Technology Stack

| Layer | Technology |
|-------|-----------|
| Language | Python 3.12 |
| Framework | Flask |
| WSGI Server | Gunicorn |
| Container | Docker (multi-stage) |
| Orchestration | Docker Compose (local), Kubernetes RKE2 (prod) |
| CI/CD | GitHub Actions |
| Deployment | Kustomize, Helm |
| Ingress | NGINX Ingress Controller |
| TLS | cert-manager (Let's Encrypt) |
| Monitoring | Prometheus, Grafana |
| Autoscaling | HPA |
| Security | Bandit, Safety, Trivy |

## Support

Untuk pertanyaan atau issues:
1. Cek [Troubleshooting](README.md#14-troubleshooting) di README
2. Cek dokumentasi terkait di atas
3. Review logs dengan `make logs` atau `kubectl logs`
