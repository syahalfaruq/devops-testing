# Kubernetes (RKE2) Documentation

## Overview

Dokumentasi lengkap untuk deployment ke RKE2 (Rancher Kubernetes Engine 2) menggunakan Kustomize dan Helm.

## Daftar Isi

- [RKE2 Overview](#rke2-overview)
- [Prerequisites](#prerequisites)
- [Cluster Setup](#cluster-setup)
- [Kustomize Deployment](#kustomize-deployment)
- [Helm Deployment](#helm-deployment)
- [Environment Configuration](#environment-configuration)
- [Networking](#networking)
- [Security](#security)
- [Operations](#operations)

---

## RKE2 Overview

RKE2 (Rancher Kubernetes Engine 2) adalah Kubernetes distribution dari Rancher yang:

- **CIS Kubernetes Benchmark** compliant
- Menggunakan **containerd** sebagai CRI (bukan Docker)
- Menggunakan **etcd** untuk distributed storage
- Mendukung **HelmChart** CRD
- **FIPS 140-2** compliant
- Bundled dengan **NGINX Ingress Controller**, **CoreDNS**, **Metrics Server**

### RKE2 vs K3s vs Vanilla K8s

| Feature | RKE2 | K3s | Vanilla K8s |
|---------|------|-----|-------------|
| CIS Compliant | Ya | Tidak | Manual |
| Production Ready | Ya | Dev/Test | Ya |
| Complexity | Medium | Low | High |
| Container Runtime | containerd | containerd | containerd |
| Default Ingress | NGINX | Traefik | None |

---

## Prerequisites

### Tools yang Dibutuhkan

| Tool | Minimum Version | Install Command |
|------|-----------------|-----------------|
| kubectl | 1.31 | `brew install kubectl` |
| kustomize | 5.0 | `brew install kustomize` |
| helm | 3.16 | `brew install helm` |

### RKE2 Cluster Requirements

| Resource | Minimum | Recommended |
|----------|---------|-------------|
| Nodes | 1 (all-in-one) | 3 (HA) |
| CPU per node | 2 cores | 4 cores |
| RAM per node | 4 GB | 8 GB |
| Disk per node | 20 GB | 50 GB SSD |
| OS | Ubuntu 22.04 | Ubuntu 22.04/24.04 |
| Network | Calico (default) | Calico/Cilium |

---

## Cluster Setup

### Setup dengan Script (Development)

```bash
# Jalankan setup script
./scripts/setup-rke2.sh
```

Script ini akan:
1. Install k3d (jika belum ada)
2. Create k3d cluster (1 server, 2 agents)
3. Install NGINX Ingress Controller
4. Install cert-manager

### Setup RKE2 Manual (Production)

```bash
# Di setiap node RKE2
curl -sfL https://get.rke2.io | sh -

# Start RKE2 server (di server node)
systemctl enable rke2-server.service
systemctl start rke2-server.service

# Start RKE2 agent (di worker nodes)
systemctl enable rke2-agent.service
systemctl start rke2-agent.service
```

### Get Kubeconfig

```bash
# Di RKE2 server
sudo cat /etc/rancher/rke2/rke2.yaml

# Copy ke lokal
mkdir -p ~/.kube
sudo cp /etc/rancher/rke2/rke2.yaml ~/.kube/config
sudo chown $(whoami):$(whoami) ~/.kube/config

# Update server address (ganti 127.0.0.1 dengan IP server)
sed -i 's/127.0.0.1/<SERVER_IP>/' ~/.kube/config
```

### Verify Cluster

```bash
# Check nodes
kubectl get nodes -o wide

# Check system pods
kubectl get pods -n kube-system

# Check cluster info
kubectl cluster-info
```

---

## Kustomize Deployment

### Struktur Kustomize

```
k8s/
├── base/                           # Base manifests
│   ├── kustomization.yaml          # Resource list
│   ├── namespace.yaml
│   ├── deployment.yaml
│   ├── service.yaml
│   ├── configmap.yaml
│   ├── ingress.yaml
│   ├── hpa.yaml
│   └── pdb.yaml
└── overlays/                       # Environment overlays
    ├── development/
    │   └── kustomization.yaml      # Patches + config
    ├── staging/
    │   └── kustomization.yaml
    └── production/
        └── kustomization.yaml
```

### Base Manifests

Base manifests berisi konfigurasi default yang digunakan semua environment:

```yaml
# k8s/base/kustomization.yaml
resources:
  - namespace.yaml
  - configmap.yaml
  - service.yaml
  - deployment.yaml
  - ingress.yaml
  - hpa.yaml
  - pdb.yaml
```

### Overlay Configuration

Setiap overlay menimpa (patch) konfigurasi base:

| Overlay | Namespace | Replicas | CPU Limit | Memory Limit | Log Level |
|---------|-----------|----------|-----------|--------------|-----------|
| development | dev | 1 | 200m | 128Mi | DEBUG |
| staging | staging | 2 | 300m | 256Mi | INFO |
| production | production | 3 | 1000m | 512Mi | WARN |

### Deploy dengan Kustomize

```bash
# Development
kubectl apply -k k8s/overlays/development

# Staging
kubectl apply -k k8s/overlays/staging

# Production
kubectl apply -k k8s/overlays/production
```

### Deploy dengan Custom Image

```bash
cd k8s/overlays/production

# Set image
kustomize edit set image app-image=ghcr.io/your-org/devops-demo:sha-abc123

# Build & apply
kustomize build . | kubectl apply -f -
```

### Dry Run

```bash
# Validate tanpa apply
kubectl apply --dry-run=client -k k8s/overlays/development

# Lihat rendered YAML
kustomize build k8s/overlays/development
```

---

## Helm Deployment

### Install Helm Chart

```bash
# Development
helm upgrade --install devops-demo-dev helm/myapp \
  --namespace dev --create-namespace \
  --values helm/myapp/values-dev.yaml \
  --set image.tag=latest \
  --wait --timeout=300s

# Production
helm upgrade --install devops-demo-prod helm/myapp \
  --namespace production --create-namespace \
  --values helm/myapp/values-prod.yaml \
  --set image.tag=v1.0.0 \
  --wait --timeout=600s
```

### Helm Operations

```bash
# List releases
helm list -A

# Status
helm status devops-demo-dev -n dev

# History
helm history devops-demo-dev -n dev

# Rollback
helm rollback devops-demo-dev 1 -n dev

# Uninstall
helm uninstall devops-demo-dev -n dev
```

### Helm Template Debug

```bash
# Render templates tanpa install
helm template devops-demo helm/myapp \
  --values helm/myapp/values-dev.yaml \
  --debug

# Render specific template
helm template devops-demo helm/myapp \
  --values helm/myapp/values-dev.yaml \
  -s templates/deployment.yaml
```

---

## Environment Configuration

### Namespace

```bash
# Create namespaces manually
kubectl create namespace dev
kubectl create namespace staging
kubectl create namespace production

# Label namespaces
kubectl label namespace dev environment=development
kubectl label namespace staging environment=staging
kubectl label namespace production environment=production
```

### ConfigMap per Environment

| Key | Dev | Staging | Production |
|-----|-----|---------|------------|
| `environment` | development | staging | production |
| `log_level` | DEBUG | INFO | WARN |

### Resource Quotas (Optional)

```yaml
apiVersion: v1
kind: ResourceQuota
metadata:
  name: dev-quota
  namespace: dev
spec:
  hard:
    requests.cpu: "1"
    requests.memory: 1Gi
    limits.cpu: "2"
    limits.memory: 2Gi
    pods: "10"
```

---

## Networking

### Ingress Configuration

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: devops-demo
  annotations:
    nginx.ingress.kubernetes.io/rewrite-target: /
    nginx.ingress.kubernetes.io/rate-limit: "100"
    nginx.ingress.kubernetes.io/rate-limit-window: "1m"
    cert-manager.io/cluster-issuer: "letsencrypt-prod"
spec:
  ingressClassName: nginx
  tls:
    - hosts:
        - app.example.com
      secretName: devops-demo-tls
  rules:
    - host: app.example.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: devops-demo
                port:
                  number: 8080
```

### DNS / Hosts

Untuk development lokal, tambahkan ke `/etc/hosts`:

```
127.0.0.1  dev.app.example.com
127.0.0.1  staging.app.example.com
127.0.0.1  app.example.com
```

### TLS dengan cert-manager

```bash
# Create ClusterIssuer (Let's Encrypt)
kubectl apply -f - <<EOF
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: letsencrypt-prod
spec:
  acme:
    server: https://acme-v02.api.letsencrypt.org/directory
    email: admin@example.com
    privateKeySecretRef:
      name: letsencrypt-prod
    solvers:
      - http01:
          ingress:
            class: nginx
EOF
```

---

## Security

### Pod Security

Deployment mengikuti Pod Security Standards `restricted`:

```yaml
# Pod level
securityContext:
  runAsNonRoot: true
  runAsUser: 1000
  runAsGroup: 1000
  fsGroup: 1000
  seccompProfile:
    type: RuntimeDefault

# Container level
securityContext:
  allowPrivilegeEscalation: false
  readOnlyRootFilesystem: true
  capabilities:
    drop:
      - ALL
```

### Network Policies (Optional)

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: devops-demo-netpol
  namespace: production
spec:
  podSelector:
    matchLabels:
      app.kubernetes.io/name: devops-demo
  policyTypes:
    - Ingress
    - Egress
  ingress:
    - from:
        - namespaceSelector:
            matchLabels:
              name: ingress-nginx
      ports:
        - protocol: TCP
          port: 8080
  egress:
    - to: []  # Allow all egress (customize as needed)
```

### RBAC

```yaml
# ServiceAccount (no token mounting)
apiVersion: v1
kind: ServiceAccount
metadata:
  name: devops-demo
automountServiceAccountToken: false
```

---

## Operations

### Scaling

```bash
# Manual scale
kubectl scale deployment devops-demo -n production --replicas=5

# Check HPA status
kubectl get hpa -n production

# Describe HPA
kubectl describe hpa devops-demo -n production
```

### Rolling Update

```bash
# Update image
kubectl set image deployment/devops-demo \
  app=ghcr.io/your-org/devops-demo:sha-newhash \
  -n production

# Watch rollout
kubectl rollout status deployment/devops-demo -n production

# Rollback
kubectl rollout undo deployment/devops-demo -n production

# Rollback to specific revision
kubectl rollout undo deployment/devops-demo -n production --to-revision=3
```

### Debugging

```bash
# Pod status
kubectl get pods -n production -l app.kubernetes.io/name=devops-demo

# Pod details
kubectl describe pod <pod-name> -n production

# Logs
kubectl logs <pod-name> -n production -f

# Previous container logs (if crashed)
kubectl logs <pod-name> -n production --previous

# Exec into container
kubectl exec -it <pod-name> -n production -- /bin/sh

# Port forward
kubectl port-forward svc/devops-demo 8080:8080 -n production

# Events
kubectl get events -n production --sort-by='.lastTimestamp'

# Resource usage
kubectl top pods -n production
kubectl top nodes
```

### Backup & Restore

```bash
# Export all manifests
kubectl get all -n production -o yaml > backup.yaml

# Export specific deployment
kubectl get deployment devops-demo -n production -o yaml > deployment-backup.yaml

# Restore
kubectl apply -f backup.yaml
```

### Cleanup

```bash
# Delete all resources in namespace
kubectl delete namespace dev

# Delete specific overlay
kubectl delete -k k8s/overlays/development

# Delete with grace period
kubectl delete deployment devops-demo -n production --grace-period=30
```
