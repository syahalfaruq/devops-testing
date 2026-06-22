# Monitoring Documentation

## Overview

Stack monitoring menggunakan Prometheus untuk metrics collection dan Grafana untuk visualization.

## Arsitektur Monitoring

```
┌─────────────────────────────────────────────────────────────────────┐
│                        RKE2 Cluster                                 │
│                                                                     │
│  ┌──────────────┐                                                  │
│  │  devops-demo  │  /metrics                                       │
│  │  Pods         │──────────┐                                      │
│  └──────────────┘          │                                      │
│                            ▼                                      │
│  ┌──────────────────────────────────┐                             │
│  │         Prometheus               │                             │
│  │         :9090                    │                             │
│  │                                  │                             │
│  │  - Scrape app metrics (10s)     │                             │
│  │  - Scrape K8s pods (15s)        │                             │
│  │  - Scrape K8s nodes (15s)       │                             │
│  │  - Evaluate alert rules (30s)   │                             │
│  │  - Storage: 15 days retention   │                             │
│  └──────────────┬───────────────────┘                             │
│                 │                                                    │
│                 │ Query (PromQL)                                    │
│                 ▼                                                    │
│  ┌──────────────────────────────────┐                             │
│  │         Grafana                  │                             │
│  │         :3000                    │                             │
│  │                                  │                             │
│  │  - Dashboard: DevOps Demo        │                             │
│  │  - Data source: Prometheus       │                             │
│  │  - Login: admin / admin123       │                             │
│  └──────────────────────────────────┘                             │
└─────────────────────────────────────────────────────────────────────┘
```

---

## Prometheus

### Configuration

File: `monitoring/prometheus/prometheus.yml`

```yaml
global:
  scrape_interval: 15s
  evaluation_interval: 15s
  scrape_timeout: 10s

rule_files:
  - "alerts.yml"

scrape_configs:
  - job_name: "prometheus"
    static_configs:
      - targets: ["localhost:9090"]

  - job_name: "devops-demo"
    metrics_path: "/metrics"
    scrape_interval: 10s
    static_configs:
      - targets: ["app:8080"]

  - job_name: "kubernetes-pods"
    kubernetes_sd_configs:
      - role: pod
    relabel_configs:
      - source_labels: [__meta_kubernetes_pod_annotation_prometheus_io_scrape]
        action: keep
        regex: true
```

### Scrape Targets

| Job | Targets | Interval | Metrics Path |
|-----|---------|----------|--------------|
| `prometheus` | localhost:9090 | 15s | /metrics |
| `devops-demo` | app:8080 | 10s | /metrics |
| `kubernetes-pods` | auto-discovery | 15s | /metrics |
| `kubernetes-nodes` | auto-discovery | 15s | /metrics |

### Prometheus Queries (PromQL)

#### Request Rate
```promql
# Total request rate
sum(rate(http_requests_total[5m]))

# Request rate by status
sum(rate(http_requests_total[5m])) by (status)

# Request rate by endpoint
sum(rate(http_requests_total[5m])) by (endpoint)
```

#### Latency
```promql
# p50 latency
histogram_quantile(0.50, sum(rate(http_request_duration_seconds_bucket[5m])) by (le))

# p95 latency
histogram_quantile(0.95, sum(rate(http_request_duration_seconds_bucket[5m])) by (le))

# p99 latency
histogram_quantile(0.99, sum(rate(http_request_duration_seconds_bucket[5m])) by (le))
```

#### Error Rate
```promql
# Error rate percentage
sum(rate(http_requests_total{status=~"5.."}[5m])) / sum(rate(http_requests_total[5m])) * 100

# Error count
sum(rate(http_requests_total{status=~"5.."}[5m]))
```

#### Resource Usage
```promql
# CPU usage per pod
rate(container_cpu_usage_seconds_total{pod=~"devops-demo.*"}[5m])

# Memory usage per pod
container_memory_working_set_bytes{pod=~"devops-demo.*"}

# Pod restart rate
rate(kube_pod_container_status_restarts_total[15m])
```

### Alert Rules

File: `monitoring/prometheus/alerts.yml`

| Alert | Expression | Duration | Severity |
|-------|-----------|----------|----------|
| `HighErrorRate` | error_rate > 5% | 2m | critical |
| `HighLatency` | p95 > 2s | 5m | warning |
| `PodCrashLooping` | restart_rate > 0 | 5m | critical |
| `HighCPUUsage` | cpu > 80% | 5m | warning |
| `HighMemoryUsage` | memory > 85% | 5m | warning |
| `DeploymentReplicasMismatch` | spec != ready | 10m | warning |
| `PodNotReady` | ready == 0 | 5m | warning |

### Access Prometheus

```bash
# Via Docker Compose (local)
# URL: http://localhost:9090

# Via kubectl port-forward
kubectl port-forward svc/prometheus 9090:9090 -n monitoring

# Check targets
# http://localhost:9090/targets

# Check alerts
# http://localhost:9090/alerts

# Query metrics
# http://localhost:9090/graph
```

---

## Grafana

### Dashboard

File: `monitoring/grafana/dashboards/devops-demo.json`

#### Panels

| # | Panel | Type | Query |
|---|-------|------|-------|
| 1 | Request Rate | Time series | `sum(rate(http_requests_total[5m])) by (status)` |
| 2 | Response Time (p95/p50) | Time series | `histogram_quantile(0.95, ...)` |
| 3 | Error Rate (%) | Stat | `rate(5xx) / rate(total) * 100` |
| 4 | Active Requests | Stat | `http_active_requests` |
| 5 | Pod CPU Usage | Time series | `container_cpu_usage_seconds_total` |
| 6 | Pod Memory Usage | Time series | `container_memory_working_set_bytes` |

### Access Grafana

```bash
# Via Docker Compose (local)
# URL: http://localhost:3000
# Login: admin / admin123

# Via kubectl port-forward
kubectl port-forward svc/grafana 3000:3000 -n monitoring
```

### Grafana Configuration

#### Data Source Setup

Jika menggunakan deployment manual (bukan Docker Compose):

1. Login ke Grafana: `http://localhost:3000`
2. Go to: Configuration > Data Sources > Add data source
3. Select: Prometheus
4. URL: `http://prometheus:9090`
5. Save & Test

#### Import Dashboard

1. Go to: Create > Import
2. Upload: `monitoring/grafana/dashboards/devops-demo.json`
3. Select Prometheus data source
4. Import

---

## Application Metrics

### Metrics Exposed by Application

Aplikasi Flask mengekspos metrics di endpoint `/metrics` menggunakan `prometheus-client`.

#### Counter: http_requests_total

Total HTTP requests, labeled dengan method, endpoint, dan status code.

```
# HELP http_requests_total Total HTTP requests
# TYPE http_requests_total counter
http_requests_total{method="GET",endpoint="health",status="200"} 42.0
http_requests_total{method="GET",endpoint="api_v1_hello",status="200"} 15.0
http_requests_total{method="POST",endpoint="api_v1_echo",status="200"} 3.0
http_requests_total{method="GET",endpoint="api_v1_hello",status="404"} 1.0
```

#### Histogram: http_request_duration_seconds

HTTP request latency distribution.

```
# HELP http_request_duration_seconds HTTP request latency
# TYPE http_request_duration_seconds histogram
http_request_duration_seconds_bucket{le="0.005"} 35.0
http_request_duration_seconds_bucket{le="0.01"} 40.0
http_request_duration_seconds_bucket{le="0.025"} 42.0
http_request_duration_seconds_bucket{le="0.05"} 43.0
http_request_duration_seconds_bucket{le="0.1"} 43.0
http_request_duration_seconds_bucket{le="0.25"} 43.0
http_request_duration_seconds_bucket{le="0.5"} 43.0
http_request_duration_seconds_bucket{le="1.0"} 43.0
http_request_duration_seconds_bucket{le="2.5"} 43.0
http_request_duration_seconds_bucket{le="5.0"} 43.0
http_request_duration_seconds_bucket{le="10.0"} 43.0
http_request_duration_seconds_bucket{le="+Inf"} 43.0
http_request_duration_seconds_sum 0.254
http_request_duration_seconds_count 43.0
```

#### Gauge: http_active_requests

Jumlah request yang sedang diproses.

```
# HELP http_active_requests Number of active HTTP requests
# TYPE http_active_requests gauge
http_active_requests 2.0
```

#### Gauge: app_info

Informasi aplikasi.

```
# HELP app_info Application info
# TYPE app_info gauge
app_info{version="1.0.0",environment="production"} 1.0
```

### Custom Metrics

Untuk menambahkan custom metrics di aplikasi:

```python
from prometheus_client import Counter, Histogram, Gauge

# Counter
MY_COUNTER = Counter('my_counter_total', 'My custom counter', ['label'])

# Histogram
MY_HISTOGRAM = Histogram('my_histogram_seconds', 'My custom histogram')

# Gauge
MY_GAUGE = Gauge('my_gauge', 'My custom gauge')

# Usage
MY_COUNTER.labels(label='value').inc()
MY_HISTOGRAM.observe(0.5)
MY_GAUGE.set(42)
```

---

## Docker Compose Monitoring

### Services

```yaml
prometheus:
  image: prom/prometheus:v2.55.1
  ports:
    - "9090:9090"
  volumes:
    - ../monitoring/prometheus/prometheus.yml:/etc/prometheus/prometheus.yml:ro
    - ../monitoring/prometheus/alerts.yml:/etc/prometheus/alerts.yml:ro
  command:
    - "--config.file=/etc/prometheus/prometheus.yml"
    - "--storage.tsdb.retention.time=15d"
    - "--web.enable-lifecycle"

grafana:
  image: grafana/grafana:11.4.0
  ports:
    - "3000:3000"
  environment:
    - GF_SECURITY_ADMIN_USER=admin
    - GF_SECURITY_ADMIN_PASSWORD=***  - GF_USERS_ALLOW_SIGN_UP=false
```

### Start Monitoring Stack

```bash
# Start semua termasuk monitoring
make run-all

# Atau hanya monitoring
docker compose -f docker/docker-compose.yml up -d prometheus grafana
```

---

## Kubernetes Monitoring

### Deploy Prometheus & Grafana ke RKE2

#### Option 1: Helm (Recommended)

```bash
# Add prometheus-community repo
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update

# Install kube-prometheus-stack
helm upgrade --install monitoring prometheus-community/kube-prometheus-stack \
  --namespace monitoring --create-namespace \
  --set grafana.adminPassword=admin123 \
  --set prometheus.prometheusSpec.retention=15d \
  --wait --timeout=600s
```

#### Option 2: Manual Deployment

```bash
# Create namespace
kubectl create namespace monitoring

# Apply Prometheus
kubectl apply -f monitoring/prometheus/

# Apply Grafana
kubectl apply -f monitoring/grafana/
```

### ServiceMonitor (untuk Prometheus Operator)

```yaml
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: devops-demo
  namespace: monitoring
spec:
  selector:
    matchLabels:
      app.kubernetes.io/name: devops-demo
  namespaceSelector:
    matchNames:
      - dev
      - staging
      - production
  endpoints:
    - port: http
      path: /metrics
      interval: 10s
```

---

## Alerting

### Alertmanager Configuration

```yaml
# alertmanager.yml
global:
  resolve_timeout: 5m

route:
  group_by: ['alertname', 'namespace']
  group_wait: 30s
  group_interval: 5m
  repeat_interval: 4h
  receiver: 'default'

receivers:
  - name: 'default'
    slack_configs:
      - api_url: 'https://hooks.slack.com/services/XXX/YYY/ZZZ'
        channel: '#alerts'
        title: '{{ .GroupLabels.alertname }}'
        text: '{{ range .Alerts }}{{ .Annotations.description }}{{ end }}'
```

### Notification Channels

| Channel | Setup |
|---------|-------|
| Slack | Webhook URL di Alertmanager config |
| Email | SMTP config di Alertmanager |
| PagerDuty | Integration key di Alertmanager |
| Teams | Webhook URL di Alertmanager |

---

## Troubleshooting

### Prometheus tidak scrape metrics

```bash
# Check target status
# http://localhost:9090/targets

# Check pod annotations
kubectl get pod <pod> -o jsonpath='{.metadata.annotations}'

# Verify metrics endpoint
kubectl port-forward svc/devops-demo 8080:8080
curl http://localhost:8080/metrics

# Check Prometheus logs
kubectl logs -l app=prometheus -n monitoring
```

### Grafana tidak connect ke Prometheus

```bash
# Test connection dari Grafana pod
kubectl exec -it <grafana-pod> -n monitoring -- \
  curl http://prometheus:9090/api/v1/status/config

# Check data source config
# Grafana UI > Configuration > Data Sources > Prometheus > Save & Test
```

### Dashboard tidak muncul

```bash
# Import dashboard manually
# Grafana UI > Create > Import > Upload JSON

# Atau via API
curl -X POST http://admin:admin123@localhost:3000/api/dashboards/db \
  -H "Content-Type: application/json" \
  -d @monitoring/grafana/dashboards/devops-demo.json
```
