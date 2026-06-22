# CI/CD Pipeline Documentation

## Overview

CI/CD pipeline menggunakan GitHub Actions dengan 8 jobs utama yang berurutan.

## File Location

```
.github/workflows/ci-cd.yml
```

## Trigger Events

```yaml
on:
  push:
    branches: [main, develop, "release/**"]
  pull_request:
    branches: [main, develop]
```

| Event | Trigger |
|-------|---------|
| Push ke `main` | Full pipeline (lint -> test -> security -> build) |
| Push ke `develop` | Full pipeline + deploy ke Development |
| Push ke `release/*` | Full pipeline + deploy ke Staging + Production |
| PR ke `main`/`develop` | CI only (lint -> test -> security) |

## Job Details

### Job 1: Lint & Code Quality

**Runner**: `ubuntu-latest`
**Dependencies**: None

| Step | Tool | Command |
|------|------|---------|
| Checkout | actions/checkout@v4 | - |
| Setup Python | actions/setup-python@v5 | python-version: 3.12 |
| Cache pip | actions/cache@v4 | key: pip hash |
| Install deps | pip | pip install -r app/requirements.txt |
| Lint | ruff | ruff check app/src/ app/tests/ |
| Format check | ruff | ruff format --check app/src/ app/tests/ |
| Type check | mypy | mypy app/src/ --ignore-missing-imports |

### Job 2: Unit Tests

**Runner**: `ubuntu-latest`
**Dependencies**: `lint`
**Matrix**: Python 3.11, 3.12

| Step | Command |
|------|---------|
| Install deps | pip install -r app/requirements.txt |
| Run tests | pytest tests/ -v --cov=src --cov-report=xml --cov-fail-under=80 |
| Upload coverage | actions/upload-artifact@v4 |

### Job 3: Security Scan

**Runner**: `ubuntu-latest`
**Dependencies**: `lint`

| Step | Tool | Command |
|------|------|---------|
| Bandit scan | bandit | bandit -r app/src/ -f json -o bandit-report.json |
| Bandit output | bandit | bandit -r app/src/ -ll |
| Safety check | safety | safety check -r app/requirements.txt |
| Trivy FS scan | trivy | scan-type: fs, severity: CRITICAL,HIGH |

### Job 4: Build & Push Docker Image

**Runner**: `ubuntu-latest`
**Dependencies**: `test`, `security`
**Condition**: Only on push (not PR)

| Step | Action |
|------|--------|
| Setup Buildx | docker/setup-buildx-action@v3 |
| Login to GHCR | docker/login-action@v3 |
| Extract metadata | docker/metadata-action@v5 |
| Build & push | docker/build-push-action@v5 |
| Trivy image scan | aquasecurity/trivy-action@master |

**Image Tags Generated:**
- `ghcr.io/owner/repo:latest` (on main branch)
- `ghcr.io/owner/repo:develop` (on develop branch)
- `ghcr.io/owner/repo:sha-abc123` (on every push)
- `ghcr.io/owner/repo:1.0.0` (on tag v1.0.0)

### Job 5: Deploy to Development

**Runner**: `ubuntu-latest`
**Dependencies**: `build`
**Condition**: `github.ref == 'refs/heads/develop'`
**Environment**: `development`

| Step | Command |
|------|---------|
| Setup kubectl | azure/setup-kubectl@v4 |
| Configure kubeconfig | echo secrets.KUBE_CONFIG_DEV | base64 -d |
| Set image tag | kustomize edit set image app-image=... |
| Apply manifests | kustomize build . | kubectl apply -f - |
| Wait for rollout | kubectl rollout status deployment/devops-demo -n dev --timeout=300s |
| Smoke tests | curl health + api endpoints |

### Job 6: Deploy to Staging

**Runner**: `ubuntu-latest`
**Dependencies**: `build`
**Condition**: `startsWith(github.ref, 'refs/heads/release/')`
**Environment**: `staging`

| Step | Command |
|------|---------|
| Setup kubectl | azure/setup-kubectl@v4 |
| Configure kubeconfig | echo secrets.KUBE_CONFIG_STAGING | base64 -d |
| Set image tag | kustomize edit set image app-image=... |
| Apply manifests | kustomize build . | kubectl apply -f - |
| Wait for rollout | kubectl rollout status deployment/devops-demo -n staging --timeout=300s |
| Integration tests | (custom integration test commands) |

### Job 7: Deploy to Production

**Runner**: `ubuntu-latest`
**Dependencies**: `deploy-staging`
**Condition**: `startsWith(github.ref, 'refs/heads/release/')`
**Environment**: `production`

| Step | Command |
|------|---------|
| Setup kubectl | azure/setup-kubectl@v4 |
| Configure kubeconfig | echo secrets.KUBE_CONFIG_PROD | base64 -d |
| Set image tag | kustomize edit set image app-image=... |
| Apply manifests | kustomize build . | kubectl apply -f - |
| Wait for rollout | kubectl rollout status deployment/devops-demo -n production --timeout=600s |
| Verify deployment | (verification commands) |

### Job 8: Notify

**Runner**: `ubuntu-latest`
**Dependencies**: `deploy-dev`, `deploy-staging`, `deploy-production`
**Condition**: `always()` (runs regardless of success/failure)

| Step | Condition |
|------|-----------|
| Notify success | if: success() |
| Notify failure | if: failure() |

## Required GitHub Secrets

| Secret | Description | How to Generate |
|--------|-------------|-----------------|
| `GITHUB_TOKEN` | Auto-generated | Provided by GitHub Actions |
| `KUBE_CONFIG_DEV` | Dev cluster kubeconfig | `cat ~/.kube/config \| base64` |
| `KUBE_CONFIG_STAGING` | Staging cluster kubeconfig | `cat ~/.kube/config \| base64` |
| `KUBE_CONFIG_PROD` | Production cluster kubeconfig | `cat ~/.kube/config \| base64` |

### Generate Kubeconfig Secret

```bash
# Di Mac/Linux
cat ~/.kube/config | base64 | pbcopy
# Paste ke GitHub > Settings > Secrets > Actions

# Atau untuk RKE2
sudo cat /etc/rancher/rke2/rke2.yaml | base64 | pbcopy
```

## Concurrency Control

```yaml
concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: true
```

Ini membatalkan run yang sedang berjalan jika ada push baru ke branch yang sama.

## Pipeline Flow Diagram

```
                    ┌─────────────┐
                    │  Push/PR    │
                    └──────┬──────┘
                           │
                    ┌──────▼──────┐
                    │    Lint     │
                    └──────┬──────┘
                           │
              ┌────────────┼────────────┐
              ▼            ▼            ▼
        ┌──────────┐ ┌──────────┐ ┌──────────┐
        │   Test   │ │ Security │ │ (PR end) │
        │ (matrix) │ │   Scan   │ └──────────┘
        └────┬─────┘ └────┬─────┘
             │             │
             └──────┬──────┘
                    │ (push only)
             ┌──────▼──────┐
             │    Build    │
             │  & Push     │
             └──────┬──────┘
                    │
        ┌───────────┼───────────┐
        ▼           ▼           ▼
   ┌─────────┐ ┌─────────┐ ┌─────────┐
   │   Dev   │ │ Staging │ │  Prod   │
   │ (auto)  │ │(release)│ │(release)│
   └────┬────┘ └────┬────┘ └────┬────┘
        │           │           │
        └───────────┼───────────┘
                    │
             ┌──────▼──────┐
             │   Notify    │
             └─────────────┘
```

## Local CI/CD Simulation

Untuk menjalankan pipeline CI/CD secara lokal:

```bash
./scripts/run-cicd-local.sh
```

Script ini menjalankan:
1. Lint (Ruff)
2. Type check (MyPy)
3. Security scan (Bandit)
4. Unit tests (pytest)
5. Docker build
6. Container smoke test
7. K8s manifest validation
