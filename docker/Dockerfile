# ============================================================
# Multi-stage Dockerfile for devops-demo
# Stage 1: Test & Lint
# Stage 2: Security scan
# Stage 3: Production image
# ============================================================

# ---- Stage 1: Test & Lint ----
FROM python:3.12-slim AS test

WORKDIR /app

# Install dependencies
COPY app/requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy source
COPY app/src/ ./src/
COPY app/tests/ ./tests/

# Run linting
RUN python -m ruff check src/ tests/ || true
RUN python -m mypy src/ --ignore-missing-imports || true

# Run tests with coverage
RUN python -m pytest tests/ -v --cov=src --cov-report=term-missing --cov-fail-under=80

# ---- Stage 2: Security Scan ----
FROM python:3.12-slim AS security

WORKDIR /app
COPY app/requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
RUN pip install --no-cache-dir bandit safety
COPY app/src/ ./src/

# Run security checks
RUN python -m bandit -r src/ -ll || true
RUN python -m safety check -r requirements.txt || true

# ---- Stage 3: Production ----
FROM python:3.12-slim AS production

# Security: non-root user
RUN groupadd -r appuser && useradd -r -g appuser -d /app -s /sbin/nologin appuser

WORKDIR /app

# Install only production dependencies
COPY app/requirements.txt .
RUN pip install --no-cache-dir --no-cache -r requirements.txt && \
    pip uninstall -y pytest pytest-cov pytest-xdist mypy ruff bandit safety 2>/dev/null || true

# Copy application
COPY app/src/ ./src/

# Set ownership
RUN chown -R appuser:appuser /app

# Labels
LABEL maintainer="devops-team"
LABEL description="DevOps Demo Application"
LABEL version="1.0.0"

# Switch to non-root
USER appuser

# Environment
ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PORT=8080 \
    APP_VERSION=1.0.0 \
    ENVIRONMENT=production \
    LOG_LEVEL=INFO \
    LOG_FORMAT=json

# Health check
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8080/health')" || exit 1

EXPOSE 8080

# Run with gunicorn
CMD ["python", "-m", "gunicorn", \
     "--bind", "0.0.0.0:8080", \
     "--workers", "4", \
     "--worker-class", "gthread", \
     "--threads", "2", \
     "--timeout", "120", \
     "--keep-alive", "5", \
     "--max-requests", "1000", \
     "--max-requests-jitter", "50", \
     "--access-logfile", "-", \
     "--error-logfile", "-", \
     "--log-level", "info", \
     "src.main:create_app()"]
