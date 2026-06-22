# ============================================================
# DevOps Demo - Makefile
# ============================================================

.PHONY: help install test lint security build run deploy clean

# Variables
APP_NAME    := devops-demo
APP_VERSION ?= 1.0.0
IMAGE_REGISTRY ?= ghcr.io/your-org
IMAGE_TAG   ?= $(shell git rev-parse --short HEAD 2>/dev/null || echo "latest")
IMAGE       := $(IMAGE_REGISTRY)/$(APP_NAME):$(IMAGE_TAG)
IMAGE_LATEST := $(IMAGE_REGISTRY)/$(APP_NAME):latest
COMPOSE_FILE := docker/docker-compose.yml
K8S_BASE    := k8s/base
HELM_CHART  := helm/myapp

# Colors
BLUE   := \033[36m
GREEN  := \033[32m
YELLOW := \033[33m
RED    := \033[31m
RESET  := \033[0m

help: ## Show this help
	@echo ""
	@echo "$(BLUE)╔══════════════════════════════════════════════╗$(RESET)"
	@echo "$(BLUE)║     DevOps Demo - Makefile Commands          ║$(RESET)"
	@echo "$(BLUE)╚══════════════════════════════════════════════╝$(RESET)"
	@echo ""
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  $(GREEN)%-20s$(RESET) %s\n", $$1, $$2}'
	@echo ""

# ========================================
# Development
# ========================================

install: ## Install Python dependencies
	@echo "$(BLUE)Installing dependencies...$(RESET)"
	pip install -r app/requirements.txt

dev: ## Run application locally
	@echo "$(BLUE)Starting development server...$(RESET)"
	cd app && APP_VERSION=$(APP_VERSION) ENVIRONMENT=development LOG_FORMAT=text \
		python -m src.main

# ========================================
# Testing
# ========================================

test: ## Run unit tests
	@echo "$(BLUE)Running tests...$(RESET)"
	cd app && python -m pytest tests/ -v --cov=src --cov-report=term-missing --cov-fail-under=80

test-fast: ## Run tests in parallel
	@echo "$(BLUE)Running tests in parallel...$(RESET)"
	cd app && python -m pytest tests/ -v -n auto --cov=src

test-ci: ## Run tests for CI (with reports)
	@echo "$(BLUE)Running CI tests...$(RESET)"
	cd app && python -m pytest tests/ -v \
		--cov=src --cov-report=xml:coverage.xml \
		--cov-report=html:htmlcov \
		--cov-fail-under=80 \
		--junitxml=test-results.xml

# ========================================
# Code Quality
# ========================================

lint: ## Run linters
	@echo "$(BLUE)Running linters...$(RESET)"
	python -m ruff check app/src/ app/tests/
	python -m ruff format --check app/src/ app/tests/

lint-fix: ## Fix linting issues
	@echo "$(BLUE)Fixing lint issues...$(RESET)"
	python -m ruff check --fix app/src/ app/tests/
	python -m ruff format app/src/ app/tests/

typecheck: ## Run type checking
	@echo "$(BLUE)Running type checks...$(RESET)"
	python -m mypy app/src/ --ignore-missing-imports

# ========================================
# Security
# ========================================

security: ## Run security scans
	@echo "$(BLUE)Running security scans...$(RESET)"
	python -m bandit -r app/src/ -ll
	python -m safety check -r app/requirements.txt

security-report: ## Generate security report
	@echo "$(BLUE)Generating security report...$(RESET)"
	python -m bandit -r app/src/ -f json -o bandit-report.json
	python -m safety check -r app/requirements.txt --json > safety-report.json 2>/dev/null || true
	@echo "$(GREEN)Reports: bandit-report.json, safety-report.json$(RESET)"

# ========================================
# Docker
# ========================================

build: ## Build Docker image
	@echo "$(BLUE)Building Docker image: $(IMAGE)$(RESET)"
	docker build -f docker/Dockerfile -t $(IMAGE) -t $(IMAGE_LATEST) --target production .

build-test: ## Build Docker test stage
	@echo "$(BLUE)Building Docker test image...$(RESET)"
	docker build -f docker/Dockerfile -t $(APP_NAME):test --target test .

run: ## Run application with Docker Compose
	@echo "$(BLUE)Starting application with Docker Compose...$(RESET)"
	docker compose -f $(COMPOSE_FILE) up -d app

run-all: ## Run full stack with Docker Compose
	@echo "$(BLUE)Starting full stack...$(RESET)"
	docker compose -f $(COMPOSE_FILE) up -d
	@echo ""
	@echo "$(GREEN)Services:$(RESET)"
	@echo "  App:        http://localhost:8080"
	@echo "  Nginx:      http://localhost:80"
	@echo "  Prometheus: http://localhost:9090"
	@echo "  Grafana:    http://localhost:3000 (admin/admin123)"

stop: ## Stop Docker Compose
	@echo "$(BLUE)Stopping services...$(RESET)"
	docker compose -f $(COMPOSE_FILE) down

logs: ## View Docker Compose logs
	docker compose -f $(COMPOSE_FILE) logs -f

push: build ## Push Docker image to registry
	@echo "$(BLUE)Pushing image: $(IMAGE)$(RESET)"
	docker push $(IMAGE)
	docker push $(IMAGE_LATEST)

# ========================================
# Kubernetes (RKE2)
# ========================================

k8s-validate: ## Validate Kubernetes manifests
	@echo "$(BLUE)Validating K8s manifests...$(RESET)"
	kubectl apply --dry-run=client -k $(K8S_BASE)
	kubectl apply --dry-run=client -k k8s/overlays/development
	kubectl apply --dry-run=client -k k8s/overlays/staging
	kubectl apply --dry-run=client -k k8s/overlays/production

k8s-dev: ## Deploy to development namespace
	@echo "$(BLUE)Deploying to development...$(RESET)"
	cd k8s/overlays/development && \
		kustomize edit set image app-image=$(IMAGE) && \
		kustomize build . | kubectl apply -f -
	kubectl rollout status deployment/dev-devops-demo -n dev --timeout=300s

k8s-staging: ## Deploy to staging namespace
	@echo "$(BLUE)Deploying to staging...$(RESET)"
	cd k8s/overlays/staging && \
		kustomize edit set image app-image=$(IMAGE) && \
		kustomize build . | kubectl apply -f -
	kubectl rollout status deployment/staging-devops-demo -n staging --timeout=300s

k8s-prod: ## Deploy to production namespace
	@echo "$(YELLOW)Deploying to PRODUCTION...$(RESET)"
	cd k8s/overlays/production && \
		kustomize edit set image app-image=$(IMAGE) && \
		kustomize build . | kubectl apply -f -
	kubectl rollout status deployment/prod-devops-demo -n production --timeout=600s

k8s-delete-dev: ## Delete development deployment
	kubectl delete -k k8s/overlays/development

k8s-delete-staging: ## Delete staging deployment
	kubectl delete -k k8s/overlays/staging

k8s-delete-prod: ## Delete production deployment
	kubectl delete -k k8s/overlays/production

# ========================================
# Helm
# ========================================

helm-lint: ## Lint Helm chart
	@echo "$(BLUE)Linting Helm chart...$(RESET)"
	helm lint $(HELM_CHART)

helm-template: ## Render Helm templates
	@echo "$(BLUE)Rendering Helm templates...$(RESET)"
	helm template $(APP_NAME) $(HELM_CHART) --values $(HELM_CHART)/values-dev.yaml

helm-install-dev: ## Install Helm chart to development
	@echo "$(BLUE)Installing Helm chart (dev)...$(RESET)"
	helm upgrade --install $(APP_NAME)-dev $(HELM_CHART) \
		--namespace dev --create-namespace \
		--values $(HELM_CHART)/values-dev.yaml \
		--set image.tag=$(IMAGE_TAG) \
		--wait --timeout=300s

helm-install-prod: ## Install Helm chart to production
	@echo "$(YELLOW)Installing Helm chart (production)...$(RESET)"
	helm upgrade --install $(APP_NAME)-prod $(HELM_CHART) \
		--namespace production --create-namespace \
		--values $(HELM_CHART)/values-prod.yaml \
		--set image.tag=$(IMAGE_TAG) \
		--wait --timeout=600s

helm-uninstall-dev: ## Uninstall dev Helm release
	helm uninstall $(APP_NAME)-dev --namespace dev

helm-uninstall-prod: ## Uninstall prod Helm release
	helm uninstall $(APP_NAME)-prod --namespace production

# ========================================
# CI/CD Simulation
# ========================================

ci: lint typecheck security test-ci ## Run full CI pipeline locally
	@echo "$(GREEN)CI pipeline passed!$(RESET)"

cd: ci build ## Run CI + build image
	@echo "$(GREEN)CD pipeline completed!$(RESET)"

smoke-test: ## Run smoke tests against running app
	@echo "$(BLUE)Running smoke tests...$(RESET)"
	@echo "Testing health endpoint..."
	curl -sf http://localhost:8080/health | python -m json.tool
	@echo ""
	@echo "Testing API endpoint..."
	curl -sf http://localhost:8080/api/v1/hello | python -m json.tool
	@echo ""
	@echo "$(GREEN)Smoke tests passed!$(RESET)"

load-test: ## Run simple load test
	@echo "$(BLUE)Running load test...$(RESET)"
	@which hey > /dev/null 2>&1 && \
		hey -n 1000 -c 50 http://localhost:8080/api/v1/hello || \
		echo "$(YELLOW)Install 'hey' for load tests: go install github.com/rakyll/hey@latest$(RESET)"

# ========================================
# Utilities
# ========================================

status: ## Show status of all services
	@echo "$(BLUE)Docker containers:$(RESET)"
	docker compose -f $(COMPOSE_FILE) ps
	@echo ""
	@echo "$(BLUE)Kubernetes pods:$(RESET)"
	kubectl get pods -A -l app.kubernetes.io/name=$(APP_NAME) 2>/dev/null || echo "No K8s pods found"

clean: ## Clean up everything
	@echo "$(BLUE)Cleaning up...$(RESET)"
	docker compose -f $(COMPOSE_FILE) down -v --remove-orphans 2>/dev/null || true
	docker rmi $(IMAGE) $(IMAGE_LATEST) 2>/dev/null || true
	rm -rf app/htmlcov app/coverage.xml app/test-results.xml app/.pytest_cache
	rm -f bandit-report.json safety-report.json
	@echo "$(GREEN)Cleanup complete!$(RESET)"

info: ## Show project info
	@echo "$(BLUE)Project Information:$(RESET)"
	@echo "  App Name:    $(APP_NAME)"
	@echo "  Version:     $(APP_VERSION)"
	@echo "  Image:       $(IMAGE)"
	@echo "  Registry:    $(IMAGE_REGISTRY)"
	@echo ""
	@echo "$(BLUE)Available endpoints (when running):$(RESET)"
	@echo "  App:         http://localhost:8080"
	@echo "  Health:      http://localhost:8080/health"
	@echo "  Metrics:     http://localhost:8080/metrics"
	@echo "  API:         http://localhost:8080/api/v1/hello"
	@echo "  Prometheus:  http://localhost:9090"
	@echo "  Grafana:     http://localhost:3000"
