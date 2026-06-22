# Setup Checklist - DevOps Demo Project

Checklist lengkap untuk menjalankan project ini di Mac kamu.

## Status Environment Saat Ini

| Tool | Status | Catatan |
|------|--------|---------|
| macOS 26.5 | OK | - |
| Docker 28.5.1 | Installed | Desktop version |
| Docker Compose v2.40 | Installed | - |
| kubectl v1.34.1 | Installed | Tidak ada cluster |
| kustomize v5.7.1 | Bundled di kubectl | - |
| helm | PERLU INSTALL | - |
| Python 3.9.6 | Installed | System Python |
| pip 21.2.4 | Installed | Perlu upgrade |
| Git 2.50.1 | Installed | - |
| Homebrew | PERLU INSTALL | - |
| GitHub CLI | PERLU INSTALL | - |
| Kubernetes Cluster | BELUM ADA | Perlu setup |

---

## Fase 1: Install Prerequisites (WAJIB)

### 1.1 Install Homebrew

Homebrew adalah package manager untuk Mac. Semua tool lain akan diinstall melalui Homebrew.

```bash
# Install Homebrew
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# Verify
brew --version
```

### 1.2 Install Helm

```bash
brew install helm

# Verify
helm version
```

### 1.3 Install GitHub CLI

```bash
brew install gh

# Verify
gh --version

# Login ke GitHub
gh auth login
# Pilih: GitHub.com → HTTPS → Yes → Login with browser
```

### 1.4 Upgrade pip

```bash
python3 -m pip install --upgrade pip
```

### 1.5 Install Python venv (Recommended)

```bash
# Buat virtual environment untuk project
cd /Users/syahalfaruq/devops-demo
python3 -m venv .venv
source .venv/bin/activate

# Install dependencies
pip install -r app/requirements.txt
```

---

## Fase 2: Local Development (TANPA Kubernetes)

Bagian ini bisa dijalankan TANPA cluster Kubernetes.

### 2.1 Run Aplikasi Lokal

```bash
# Pastikan venv aktif
source .venv/bin/activate

# Run development server
make dev

# Atau langsung
cd app && python -m src.main
```

Buka browser: http://localhost:8080

### 2.2 Run Tests

```bash
# Pastikan venv aktif
source .venv/bin/activate

# Run tests
make test
```

### 2.3 Run Full Stack dengan Docker Compose

```bash
# Pastikan Docker Desktop sudah berjalan
# Buka aplikasi Docker Desktop, tunggu sampai "Running"

# Start semua services
make run-all

# Cek status
docker compose -f docker/docker-compose.yml ps

# Akses:
# - App:        http://localhost:8080
# - Nginx:      http://localhost:80
# - Prometheus: http://localhost:9090
# - Grafana:    http://localhost:3000 (admin/admin123)

# Stop
make stop
```

### 2.4 Simulasi CI/CD Lokal

```bash
# Pastikan venv aktif
source .venv/bin/activate

# Run simulasi
./scripts/run-cicd-local.sh
```

---

## Fase 3: Kubernetes Cluster (PILIH SALAH SATU)

### Opsi A: k3d (Recommended untuk Local Development)

k3d adalah lightweight Kubernetes runner menggunakan Docker.

```bash
# Install k3d
brew install k3d

# Setup cluster (otomatis install ingress + cert-manager)
./scripts/setup-rke2.sh

# Verify
kubectl get nodes
kubectl get pods -A
```

### Opsi B: Docker Desktop Kubernetes

```bash
# Buka Docker Desktop
# Preferences → Kubernetes → Enable Kubernetes → Apply & Restart

# Tunggu sampai Kubernetes running
kubectl cluster-info
kubectl get nodes
```

### Opsi C: RKE2 Server (Production-like)

Jika punya server Linux terpisah:

```bash
# Di server Linux (Ubuntu 22.04)
curl -sfL https://get.rke2.io | sh -
systemctl enable rke2-server.service
systemctl start rke2-server.service

# Copy kubeconfig ke Mac
scp root@<SERVER_IP>:/etc/rancher/rke2/rke2.yaml ~/.kube/config
# Edit server address di kubeconfig
```

---

## Fase 4: Deploy ke Kubernetes

### 4.1 Build & Push Docker Image

```bash
# Build image
make build

# Untuk k3d, load image ke cluster
k3d image import devops-demo:local -c devops-demo

# Atau push ke registry (jika punya)
# docker tag devops-demo:local ghcr.io/YOUR_USERNAME/devops-demo:latest
# docker push ghcr.io/YOUR_USERNAME/devops-demo:latest
```

### 4.2 Update Image di Kustomize

Edit file overlay sesuai environment:

```bash
# Buka file overlay
# k8s/overlays/development/kustomization.yaml

# Ganti image name:
# images:
#   - name: app-image
#     newName: devops-demo    # untuk k3d local
#     newTag: latest
```

### 4.3 Deploy

```bash
# Development
make k8s-dev

# Atau dengan script
./scripts/deploy.sh development deploy

# Cek status
kubectl get all -n dev

# Port forward untuk testing
kubectl port-forward svc/dev-devops-demo 8080:8080 -n dev

# Test
curl http://localhost:8080/health
```

### 4.4 Deploy dengan Helm

```bash
# Development
make helm-install-dev

# Cek status
helm list -n dev
kubectl get all -n dev

# Uninstall
make helm-uninstall-dev
```

---

## Fase 5: GitHub Actions (OPSIONAL - untuk CI/CD otomatis)

### 5.1 Setup GitHub Repository

```bash
# Initialize git (jika belum)
cd /Users/syahalfaruq/devops-demo
git init
git add .
git commit -m "Initial commit"

# Create repo di GitHub
gh repo create devops-demo --public --source=. --push

# Atau push ke existing repo
git remote add origin https://github.com/YOUR_USERNAME/devops-demo.git
git push -u origin main
```

### 5.2 Setup GitHub Secrets

```bash
# Buka GitHub repo → Settings → Secrets and variables → Actions

# Tambah secrets berikut:
# 1. GITHUB_TOKEN - otomatis tersedia, tidak perlu tambah manual

# 2. KUBE_CONFIG_DEV (jika punya dev cluster)
cat ~/.kube/config | base64
# Paste ke secret KUBE_CONFIG_DEV

# 3. KUBE_CONFIG_STAGING (jika punya staging cluster)
# 4. KUBE_CONFIG_PROD (jika punya production cluster)
```

### 5.3 Setup Container Registry

```bash
# GitHub Container Registry (GHCR) - otomatis dengan GITHUB_TOKEN
# Image akan di-push ke: ghcr.io/YOUR_USERNAME/devops-demo

# Atau Docker Hub
# Tambah secrets: DOCKER_USERNAME, DOCKER_PASSWORD
```

### 5.4 Test Pipeline

```bash
# Push ke branch develop untuk trigger deploy dev
git checkout -b develop
git push origin develop

# Monitor di GitHub → Actions tab
```

---

## Fase 6: Monitoring (OPSIONAL)

### 6.1 Via Docker Compose (Termasuk di `make run-all`)

```bash
make run-all

# Prometheus: http://localhost:9090
# Grafana:    http://localhost:3000 (admin/admin123)
```

### 6.2 Deploy ke Kubernetes

```bash
# Install kube-prometheus-stack via Helm
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update

helm upgrade --install monitoring prometheus-community/kube-prometheus-stack \
  --namespace monitoring --create-namespace \
  --set grafana.adminPassword=admin123 \
  --wait --timeout=600s

# Access Grafana
kubectl port-forward svc/monitoring-grafana 3000:80 -n monitoring
# http://localhost:3000 (admin/admin123)

# Access Prometheus
kubectl port-forward svc/monitoring-kube-prometheus-prometheus 9090:9090 -n monitoring
# http://localhost:9090
```

---

## Ringkasan Perintah Cepat

```bash
# === SETUP AWAL ===
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
brew install helm gh k3d
gh auth login
python3 -m venv .venv && source .venv/bin/activate
pip install -r app/requirements.txt

# === DEVELOPMENT LOKAL ===
make dev                    # Run app
make test                   # Run tests
make run-all                # Full stack (Docker)
./scripts/run-cicd-local.sh # Simulasi CI/CD

# === KUBERNETES ===
./scripts/setup-rke2.sh     # Setup cluster
make build                  # Build Docker image
k3d image import devops-demo:local -c devops-demo  # Load ke k3d
make k8s-dev                # Deploy ke dev
kubectl get all -n dev      # Cek status
make k8s-delete-dev         # Hapus deployment

# === GITHUB ===
gh repo create devops-demo --public --source=. --push
git checkout -b develop && git push origin develop
```

---

## Troubleshooting

### Docker tidak jalan
```
ERROR: Cannot connect to the Docker daemon
```
**Solusi**: Buka aplikasi Docker Desktop, tunggu sampai status "Running"

### Kubernetes tidak connect
```
The connection to the server 127.0.0.1:6443 was refused
```
**Solusi**: Setup cluster dulu dengan `./scripts/setup-rke2.sh` atau enable Kubernetes di Docker Desktop

### ImagePullBackOff di Kubernetes
```
Failed to pull image "ghcr.io/..."
```
**Solusi**: Ganti image di overlay dengan image local:
```bash
cd k8s/overlays/development
kustomize edit set image app-image=devops-demo:latest
```

### Port sudah dipakai
```
bind: address already in use
```
**Solusi**: Matikan service yang pakai port yang sama:
```bash
# Cek port
lsof -i :8080
lsof -i :9090
lsof -i :3000

# Stop
make stop
```

### Python module not found
```
ModuleNotFoundError: No module named 'flask'
```
**Solusi**: Aktifkan virtual environment:
```bash
source .venv/bin/activate
pip install -r app/requirements.txt
```
