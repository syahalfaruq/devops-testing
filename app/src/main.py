"""
Simple Flask API Application
Production-ready microservice with health checks, metrics, and structured logging.
"""

import os
import time
import logging
import json
from datetime import datetime, timezone
from functools import wraps

from flask import Flask, jsonify, request, g
from prometheus_client import (
    Counter, Histogram, Gauge, generate_latest, CONTENT_TYPE_LATEST
)

# ---------------------------------------------------------------------------
# Logging setup
# ---------------------------------------------------------------------------
LOG_LEVEL = os.getenv("LOG_LEVEL", "INFO").upper()
LOG_FORMAT = os.getenv("LOG_FORMAT", "json").lower()

if LOG_FORMAT == "json":
    class JSONFormatter(logging.Formatter):
        def format(self, record):
            log_entry = {
                "timestamp": datetime.now(timezone.utc).isoformat(),
                "level": record.levelname,
                "logger": record.name,
                "message": record.getMessage(),
                "module": record.module,
                "function": record.funcName,
                "line": record.lineno,
            }
            if record.exc_info and record.exc_info[0]:
                log_entry["exception"] = self.formatException(record.exc_info)
            return json.dumps(log_entry)
    handler = logging.StreamHandler()
    handler.setFormatter(JSONFormatter())
else:
    handler = logging.StreamHandler()
    handler.setFormatter(
        logging.Formatter("[%(asctime)s] %(levelname)s %(name)s: %(message)s")
    )

root_logger = logging.getLogger()
root_logger.setLevel(LOG_LEVEL)
root_logger.addHandler(handler)
logger = logging.getLogger(__name__)

# ---------------------------------------------------------------------------
# Prometheus metrics
# ---------------------------------------------------------------------------
REQUEST_COUNT = Counter(
    "http_requests_total", "Total HTTP requests", ["method", "endpoint", "status"]
)
REQUEST_LATENCY = Histogram(
    "http_request_duration_seconds", "HTTP request latency", ["method", "endpoint"]
)
ACTIVE_REQUESTS = Gauge(
    "http_active_requests", "Number of active HTTP requests"
)
APP_INFO = Gauge(
    "app_info", "Application info", ["version", "environment"]
)

# ---------------------------------------------------------------------------
# App factory
# ---------------------------------------------------------------------------
def create_app(config=None):
    app = Flask(__name__)

    # Configuration
    app.config.update(
        APP_NAME=os.getenv("APP_NAME", "devops-demo"),
        APP_VERSION=os.getenv("APP_VERSION", "1.0.0"),
        ENVIRONMENT=os.getenv("ENVIRONMENT", "development"),
        SECRET_KEY=os.getenv("SECRET_KEY", "dev-secret-key-change-in-production"),
    )
    if config:
        app.config.update(config)

    # Set app info metric
    APP_INFO.labels(
        version=app.config["APP_VERSION"],
        environment=app.config["ENVIRONMENT"],
    ).set(1)

    # Request hooks
    @app.before_request
    def before_request():
        g.start_time = time.time()
        ACTIVE_REQUESTS.inc()

    @app.after_request
    def after_request(response):
        latency = time.time() - g.get("start_time", time.time())
        ACTIVE_REQUESTS.dec()
        REQUEST_COUNT.labels(
            method=request.method,
            endpoint=request.endpoint or "unknown",
            status=response.status_code,
        ).inc()
        REQUEST_LATENCY.labels(
            method=request.method,
            endpoint=request.endpoint or "unknown",
        ).observe(latency)
        response.headers["X-Request-ID"] = request.headers.get(
            "X-Request-ID", "none"
        )
        response.headers["X-Response-Time"] = f"{latency:.4f}s"
        return response

    # Error handlers
    @app.errorhandler(404)
    def not_found(e):
        return jsonify({"error": "Not found", "status": 404}), 404

    @app.errorhandler(500)
    def internal_error(e):
        logger.exception("Internal server error")
        return jsonify({"error": "Internal server error", "status": 500}), 500

    # Routes
    @app.route("/")
    def index():
        return jsonify({
            "name": app.config["APP_NAME"],
            "version": app.config["APP_VERSION"],
            "environment": app.config["ENVIRONMENT"],
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "endpoints": {
                "health": "/health",
                "ready": "/ready",
                "metrics": "/metrics",
                "api": "/api/v1/hello",
                "info": "/api/v1/info",
            },
        })

    @app.route("/health")
    def health():
        return jsonify({
            "status": "healthy",
            "timestamp": datetime.now(timezone.utc).isoformat(),
        })

    @app.route("/ready")
    def ready():
        return jsonify({
            "status": "ready",
            "checks": {
                "application": "ok",
            },
            "timestamp": datetime.now(timezone.utc).isoformat(),
        })

    @app.route("/metrics")
    def metrics():
        return generate_latest(), 200, {"Content-Type": CONTENT_TYPE_LATEST}

    @app.route("/api/v1/hello")
    def hello():
        name = request.args.get("name", "World")
        return jsonify({
            "message": f"Hello, {name}!",
            "timestamp": datetime.now(timezone.utc).isoformat(),
        })

    @app.route("/api/v1/info")
    def info():
        return jsonify({
            "app": app.config["APP_NAME"],
            "version": app.config["APP_VERSION"],
            "environment": app.config["ENVIRONMENT"],
            "python_version": os.sys.version,
            "request_headers": dict(request.headers),
            "timestamp": datetime.now(timezone.utc).isoformat(),
        })

    @app.route("/api/v1/echo", methods=["POST"])
    def echo():
        data = request.get_json(silent=True) or {}
        return jsonify({
            "echo": data,
            "timestamp": datetime.now(timezone.utc).isoformat(),
        })

    logger.info(
        "App created: %s v%s [%s]",
        app.config["APP_NAME"],
        app.config["APP_VERSION"],
        app.config["ENVIRONMENT"],
    )
    return app


# ---------------------------------------------------------------------------
# Entry point
# ---------------------------------------------------------------------------
if __name__ == "__main__":
    port = int(os.getenv("PORT", 8080))
    debug = os.getenv("FLASK_DEBUG", "false").lower() == "true"
    app = create_app()
    logger.info("Starting server on port %d (debug=%s)", port, debug)
    app.run(host="0.0.0.0", port=port, debug=debug)
