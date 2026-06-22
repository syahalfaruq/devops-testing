"""
Unit and integration tests for the Flask API.
"""

import os
import json
import pytest

# Ensure test environment
os.environ.setdefault("APP_VERSION", "test")
os.environ.setdefault("ENVIRONMENT", "testing")

from src.main import create_app


@pytest.fixture
def app():
    """Create application for testing."""
    app = create_app({"TESTING": True})
    yield app


@pytest.fixture
def client(app):
    """Create test client."""
    return app.test_client()


@pytest.fixture
def runner(app):
    """Create test CLI runner."""
    return app.test_cli_runner()


class TestIndex:
    def test_index_returns_200(self, client):
        response = client.get("/")
        assert response.status_code == 200

    def test_index_returns_json(self, client):
        response = client.get("/")
        data = response.get_json()
        assert data["name"] == "devops-demo"
        assert "version" in data
        assert "endpoints" in data

    def test_index_has_timestamp(self, client):
        response = client.get("/")
        data = response.get_json()
        assert "timestamp" in data


class TestHealth:
    def test_health_returns_200(self, client):
        response = client.get("/health")
        assert response.status_code == 200

    def test_health_status(self, client):
        response = client.get("/health")
        data = response.get_json()
        assert data["status"] == "healthy"


class TestReady:
    def test_ready_returns_200(self, client):
        response = client.get("/ready")
        assert response.status_code == 200

    def test_ready_status(self, client):
        response = client.get("/ready")
        data = response.get_json()
        assert data["status"] == "ready"


class TestMetrics:
    def test_metrics_returns_200(self, client):
        response = client.get("/metrics")
        assert response.status_code == 200

    def test_metrics_content_type(self, client):
        response = client.get("/metrics")
        assert "text/plain" in response.content_type


class TestHello:
    def test_hello_default(self, client):
        response = client.get("/api/v1/hello")
        data = response.get_json()
        assert data["message"] == "Hello, World!"

    def test_hello_with_name(self, client):
        response = client.get("/api/v1/hello?name=DevOps")
        data = response.get_json()
        assert data["message"] == "Hello, DevOps!"

    def test_hello_returns_200(self, client):
        response = client.get("/api/v1/hello")
        assert response.status_code == 200


class TestInfo:
    def test_info_returns_200(self, client):
        response = client.get("/api/v1/info")
        assert response.status_code == 200

    def test_info_has_app_data(self, client):
        response = client.get("/api/v1/info")
        data = response.get_json()
        assert "app" in data
        assert "version" in data
        assert "environment" in data


class TestEcho:
    def test_echo_post(self, client):
        payload = {"key": "value", "number": 42}
        response = client.post(
            "/api/v1/echo",
            data=json.dumps(payload),
            content_type="application/json",
        )
        data = response.get_json()
        assert data["echo"] == payload

    def test_echo_empty(self, client):
        response = client.post("/api/v1/echo")
        assert response.status_code == 200


class TestErrorHandling:
    def test_404(self, client):
        response = client.get("/nonexistent")
        assert response.status_code == 404
        data = response.get_json()
        assert "error" in data

    def test_response_headers(self, client):
        response = client.get("/")
        assert "X-Response-Time" in response.headers
