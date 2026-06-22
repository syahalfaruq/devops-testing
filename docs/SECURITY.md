# Security Documentation

## Overview

Dokumentasi keamanan untuk DevOps Demo Project mencakup container security, Kubernetes security, CI/CD security, dan security scanning.

## Daftar Isi

- [Security Principles](#security-principles)
- [Container Security](#container-security)
- [Kubernetes Security](#kubernetes-security)
- [CI/CD Security](#cicd-security)
- [Security Scanning](#security-scanning)
- [Network Security](#network-security)
- [Secrets Management](#secrets-management)
- [Compliance](#compliance)

---

## Security Principles

| Principle | Implementation |
|-----------|----------------|
| Least Privilege | Non-root user, minimal capabilities |
| Defense in Depth | Multiple security layers |
| Zero Trust | Verify everything, trust nothing |
| Shift Left | Security checks in CI pipeline |
| Immutable Infrastructure | Read-only containers |

---

## Container Security

### Dockerfile Security

#### Non-root User

```dockerfile
# Create non-root user
RUN groupadd -r appuser && \
    useradd -r -g appuser -d /app -s /sbin/nologin appuser

# Set ownership
RUN chown -R appuser:appuser /app

# Switch to non-root
USER appuser
```

#### Read-only Root Filesystem

```yaml
# Di Kubernetes deployment
securityContext:
  readOnlyRootFilesystem: true
```

Untuk temporary files, gunakan emptyDir volume:

```yaml
volumeMounts:
  - name: tmp
    mountPath: /tmp
volumes:
  - name: tmp
    emptyDir: {}
```

#### Minimal Base Image

```dockerfile
# Gunakan slim image
FROM python:3.12-slim

# Atau distroless untuk production
# FROM gcr.io/distroless/python3.12
```

#### Multi-stage Build

```
Stage 1: test    -> Install dev deps, run tests
Stage 2: security -> Run security scans
Stage 3: production -> Minimal image, hanya production deps
```

### Container Security Checklist

| Check | Status | Implementation |
|-------|--------|----------------|
| Non-root user | OK | `USER appuser` |
| Read-only filesystem | OK | `readOnlyRootFilesystem: true` |
| No privilege escalation | OK | `allowPrivilegeEscalation: false` |
| Drop all capabilities | OK | `capabilities.drop: [ALL]` |
| Seccomp profile | OK | `type: RuntimeDefault` |
| Resource limits | OK | CPU/Memory limits set |
| Health checks | OK | Liveness + Readiness probes |
| No secrets in image | OK | Environment variables |
| Minimal base image | OK | `python:3.12-slim` |
| Multi-stage build | OK | 3 stages |

---

## Kubernetes Security

### Pod Security Standards

Deployment mengikuti **Pod Security Standards (PSS)** level `restricted`:

```yaml
# Pod-level security context
securityContext:
  runAsNonRoot: true
  runAsUser: 1000
  runAsGroup: 1000
  fsGroup: 1000
  seccompProfile:
    type: RuntimeDefault

# Container-level security context
securityContext:
  allowPrivilegeEscalation: false
  readOnlyRootFilesystem: true
  capabilities:
    drop:
      - ALL
```

### Pod Security Standards Comparison

| Control | Privileged | Baseline | Restricted | Our Config |
|---------|-----------|----------|------------|------------|
| Host namespaces | Allowed | Forbidden | Forbidden | Forbidden |
| Privileged | Allowed | Allowed | Forbidden | Forbidden |
| Capabilities | All | NET_BIND_SERVICE | None | ALL dropped |
| Volume types | All | Most | Specific | emptyDir only |
| Run as root | Allowed | Allowed | Forbidden | Forbidden |
| Seccomp | Unconfined | Unconfined | RuntimeDefault | RuntimeDefault |
| AppArmor | Unconfined | RuntimeDefault | RuntimeDefault | RuntimeDefault |

### RBAC

#### ServiceAccount

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: devops-demo
automountServiceAccountToken: false  # Security: no token mounting
```

#### Least Privilege RBAC (jika diperlukan)

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: devops-demo-role
  namespace: production
rules:
  - apiGroups: [""]
    resources: ["configmaps"]
    verbs: ["get", "watch"]
    resourceNames: ["devops-demo-config"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: devops-demo-binding
  namespace: production
subjects:
  - kind: ServiceAccount
    name: devops-demo
    namespace: production
roleRef:
  kind: Role
  name: devops-demo-role
  apiGroup: rbac.authorization.k8s.io
```

### Network Policies

#### Default Deny (Recommended untuk Production)

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-all
  namespace: production
spec:
  podSelector: {}
  policyTypes:
    - Ingress
    - Egress
```

#### Allow Specific Traffic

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
    # Allow from ingress controller
    - from:
        - namespaceSelector:
            matchLabels:
              name: ingress-nginx
      ports:
        - protocol: TCP
          port: 8080
  egress:
    # Allow DNS
    - to: []
      ports:
        - protocol: UDP
          port: 53
        - protocol: TCP
          port: 53
```

### Security Context Constraints

```yaml
# Untuk OpenShift atau PSA (Pod Security Admission)
apiVersion: v1
kind: Namespace
metadata:
  name: production
  labels:
    pod-security.kubernetes.io/enforce: restricted
    pod-security.kubernetes.io/audit: restricted
    pod-security.kubernetes.io/warn: restricted
```

---

## CI/CD Security

### Pipeline Security

| Security Measure | Implementation |
|------------------|----------------|
| Branch protection | Required reviews untuk main |
| Secrets management | GitHub Secrets (encrypted) |
| Token scoping | Minimal permissions |
| Artifact signing | Docker image signing |
| Dependency scanning | Safety, Trivy |
| SAST | Bandit |
| Container scanning | Trivy image scan |

### GitHub Actions Security

```yaml
# Minimal permissions
permissions:
  contents: read
  packages: write

# Concurrency control (prevent race conditions)
concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: true

# Environment protection rules
environment:
  name: production
  # Requires manual approval
```

### Dependency Security

```bash
# Check for known vulnerabilities
make security

# Bandit (SAST)
python -m bandit -r app/src/ -ll

# Safety (dependency check)
python -m safety check -r app/requirements.txt

# Trivy (container + FS scan)
trivy fs .
trivy image devops-demo:latest
```

---

## Security Scanning

### Bandit (SAST - Static Application Security Testing)

```bash
# Run Bandit
python -m bandit -r app/src/ -ll

# Output format
python -m bandit -r app/src/ -f json -o bandit-report.json

# Severity levels: LOW, MEDIUM, HIGH
python -m bandit -r app/src/ -ll  # LOW and above
python -m bandit -r app/src/ -lll # HIGH only
```

#### Common Bandit Tests

| Test | Description |
|------|-------------|
| B105 | Hardcoded password string |
| B301 | Pickle usage |
| B303 | Insecure MD5/SHA1 |
| B307 | Eval usage |
| B311 | Random not cryptographically secure |
| B501 | Requests without timeout |
| B602 | Shell injection via subprocess |
| B605 | Command injection |
| B608 | SQL injection |

### Safety (Dependency Check)

```bash
# Check dependencies
python -m safety check -r app/requirements.txt

# JSON output
python -m safety check -r app/requirements.txt --json
```

### Trivy (Container & Filesystem Scan)

```bash
# Scan filesystem
trivy fs . --severity CRITICAL,HIGH

# Scan Docker image
trivy image devops-demo:latest --severity CRITICAL,HIGH

# Scan Kubernetes manifests
trivy config k8s/

# Output format
trivy image devops-demo:latest --format json -o trivy-report.json
```

### Security Scanning in CI

```
Pipeline Stage 3: Security
├── Bandit scan (SAST)
├── Safety check (dependencies)
└── Trivy scan (filesystem)
    └── Trivy scan (image) [after build]
```

---

## Network Security

### Ingress Security

```yaml
annotations:
  # Rate limiting
  nginx.ingress.kubernetes.io/rate-limit: "100"
  nginx.ingress.kubernetes.io/rate-limit-window: "1m"

  # SSL redirect
  nginx.ingress.kubernetes.io/force-ssl-redirect: "true"

  # Security headers
  nginx.ingress.kubernetes.io/configuration-snippet: |
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;
    add_header Content-Security-Policy "default-src 'self'" always;

  # TLS
  cert-manager.io/cluster-issuer: "letsencrypt-prod"
```

### Nginx Security Headers

```nginx
add_header X-Frame-Options "SAMEORIGIN" always;
add_header X-Content-Type-Options "nosniff" always;
add_header X-XSS-Protection "1; mode=block" always;
add_header Referrer-Policy "strict-origin-when-cross-origin" always;
add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;
```

### TLS Configuration

```yaml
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
```

---

## Secrets Management

### GitHub Secrets

| Secret | Usage | Rotation |
|--------|-------|----------|
| `GITHUB_TOKEN` | Push to GHCR | Auto-rotate |
| `KUBE_CONFIG_DEV` | Dev cluster access | 90 days |
| `KUBE_CONFIG_STAGING` | Staging cluster access | 90 days |
| `KUBE_CONFIG_PROD` | Production cluster access | 30 days |

### Kubernetes Secrets

```bash
# Create secret
kubectl create secret generic devops-demo-secrets \
  --from-literal=api-key=your-api-key \
  --from-literal=db-password=your-password \
  -n production

# Use in deployment
env:
  - name: API_KEY
    valueFrom:
      secretKeyRef:
        name: devops-demo-secrets
        key: api-key
```

### External Secrets Operator (Recommended untuk Production)

```yaml
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: devops-demo-secrets
  namespace: production
spec:
  refreshInterval: 1h
  secretStoreRef:
    name: aws-secrets-manager
    kind: ClusterSecretStore
  target:
    name: devops-demo-secrets
  data:
    - secretKey: api-key
      remoteRef:
        key: production/devops-demo
        property: api-key
```

### Secrets Best Practices

1. **Never commit secrets** ke Git
2. **Use external secrets manager** (AWS SM, HashiCorp Vault, Azure KV)
3. **Rotate secrets** secara berkala
4. **Encrypt secrets at rest** di Kubernetes
5. **Use sealed-secrets** atau **SOPS** untuk GitOps

---

## Compliance

### CIS Kubernetes Benchmark

RKE2 sudah CIS-compliant secara default. Verifikasi:

```bash
# Install kube-bench
kubectl apply -f https://raw.githubusercontent.com/aquasecurity/kube-bench/main/job.yaml

# Check results
kubectl logs -l app=kube-bench
```

### Security Checklist

#### Container

- [x] Non-root user
- [x] Read-only root filesystem
- [x] No privilege escalation
- [x] Drop all capabilities
- [x] Seccomp profile
- [x] Resource limits
- [x] Minimal base image
- [x] Multi-stage build
- [x] No secrets in image
- [x] Health checks

#### Kubernetes

- [x] Pod Security Standards (restricted)
- [x] RBAC with least privilege
- [x] ServiceAccount without token
- [x] Network policies ready
- [x] Ingress with TLS
- [x] Rate limiting
- [x] Security headers
- [x] HPA for availability
- [x] PDB for disruption budget
- [x] Topology spread constraints

#### CI/CD

- [x] Branch protection
- [x] Required reviews
- [x] Security scanning (SAST)
- [x] Dependency scanning
- [x] Container scanning
- [x] Secrets management
- [x] Artifact signing ready
- [x] Audit logging

#### Monitoring

- [x] Prometheus metrics
- [x] Alert rules
- [x] Grafana dashboards
- [x] Log aggregation ready
- [x] Audit logging

---

## Incident Response

### Security Incident Checklist

1. **Detect** - Alert triggered
2. **Assess** - Determine severity
3. **Contain** - Isolate affected resources
4. **Eradicate** - Remove threat
5. **Recover** - Restore service
6. **Learn** - Post-incident review

### Common Security Incidents

| Incident | Response |
|----------|----------|
| Vulnerable dependency | Update dependency, rebuild, redeploy |
| Container escape | Isolate node, investigate, patch |
| Secret rotation | Rotate secret, redeploy pods |
| Unauthorized access | Revoke credentials, audit logs |
| DDoS attack | Enable rate limit, scale up |
