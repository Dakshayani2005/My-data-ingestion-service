.PHONY: help local-up local-down package-lambda tf-init tf-plan tf-apply tf-destroy test-python test-bash test clean docker-build docker-push lint fmt validate

# Default target
help:
	@echo "Data Ingestion Service - Makefile targets"
	@echo ""
	@echo "Local Development:"
	@echo "  make local-up          - Start local development environment (docker-compose up)"
	@echo "  make local-down        - Stop local development environment"
	@echo "  make local-logs        - View logs from local services"
	@echo ""
	@echo "Terraform:"
	@echo "  make tf-init           - Initialize Terraform (terraform init)"
	@echo "  make tf-plan           - Plan infrastructure changes"
	@echo "  make tf-apply          - Apply infrastructure changes"
	@echo "  make tf-destroy        - Destroy infrastructure"
	@echo "  make tf-output         - Show Terraform outputs"
	@echo ""
	@echo "Testing:"
	@echo "  make test              - Run all tests"
	@echo "  make test-python       - Run Python functional test"
	@echo "  make test-bash         - Run Bash functional test"
	@echo ""
	@echo "Code Quality:"
	@echo "  make fmt               - Format Terraform code"
	@echo "  make validate          - Validate Terraform configuration"
	@echo "  make lint              - Lint Python code (if pylint installed)"
	@echo ""
	@echo "Utilities:"
	@echo "  make env               - Create .env from .env.example"
	@echo "  make clean             - Clean up temporary files"
	@echo "  make docker-build      - Build Lambda Docker image"
	@echo ""

# Local Development
local-up:
	@echo "Starting local development environment..."
	docker-compose up -d
	@echo "Services starting... checking health..."
	docker-compose ps

local-down:
	@echo "Stopping local development environment..."
	docker-compose down

local-logs:
	docker-compose logs -f

# Environment setup
env:
	@if [ ! -f .env ]; then cp .env.example .env && echo "Created .env file"; else echo ".env already exists"; fi

# Terraform targets
package-lambda:
	@echo "Packaging Lambda function..."
	pip install -r src/requirements.txt -t package/ --quiet
	cd package && zip -r ../terraform/lambda_function.zip . -x "*.pyc" -x "*/__pycache__/*"
	zip -g terraform/lambda_function.zip src/lambda_handler.py
	@echo "Lambda package ready at terraform/lambda_function.zip"

tf-init:
	@echo "Initializing Terraform..."
	cd terraform && terraform init

tf-plan:
	@echo "Planning infrastructure changes..."
	cd terraform && terraform plan -out=tfplan

tf-apply:
	@echo "Applying infrastructure changes..."
	cd terraform && terraform apply -auto-approve

tf-destroy:
	@echo "WARNING: This will destroy all infrastructure!"
	@echo "Press Ctrl+C to cancel, or wait 5 seconds to proceed..."
	@sleep 5
	cd terraform && terraform destroy -auto-approve

tf-output:
	@echo "Terraform Outputs:"
	cd terraform && terraform output

fmt:
	@echo "Formatting Terraform code..."
	cd terraform && terraform fmt -recursive

validate:
	@echo "Validating Terraform configuration..."
	cd terraform && terraform validate

# Testing
test: test-python

test-python:
	@echo "Running Python functional tests..."
	cd tests && python functional_test.py

test-bash:
	@echo "Running Bash functional tests..."
	cd tests && bash functional_test.sh

test-send-message:
	@echo "Sending test message to SQS..."
	@QUEUE_URL=$$(cd terraform && terraform output -raw sqs_queue_url); \
	aws --endpoint-url=http://localhost:4566 sqs send-message \
		--queue-url $$QUEUE_URL \
		--message-body '{"user_id":"test-$(shell date +%s)","event":"test","data":{"action":"login"}}'

test-query-db:
	@echo "Querying database for ingested records..."
	mysql -h localhost -u ingest_user -pSecurePassword123! ingestion_db \
		-e "SELECT COUNT(*) as total_records FROM ingested_data; SELECT * FROM ingested_data LIMIT 5;"

# Code quality
lint:
	@command -v pylint >/dev/null 2>&1 || { echo "pylint not installed, skipping..."; exit 0; }
	@echo "Linting Python code..."
	pylint src/lambda_handler.py tests/functional_test.py

# Docker
docker-build:
	@echo "Building Lambda Docker image..."
	docker build -f Dockerfile.lambda -t data-ingestion-lambda:latest .

docker-build-push:
	@echo "Building and pushing Lambda Docker image..."
	@echo "Please specify REGISTRY (e.g., make docker-build-push REGISTRY=123456789012.dkr.ecr.us-east-1.amazonaws.com)"
	docker build -f Dockerfile.lambda -t $(REGISTRY)/data-ingestion-lambda:latest .
	docker push $(REGISTRY)/data-ingestion-lambda:latest

# Utility targets
clean:
	@echo "Cleaning up temporary files..."
	@find . -type d -name __pycache__ -exec rm -rf {} + 2>/dev/null || true
	@find . -type f -name "*.pyc" -delete
	@rm -f lambda_function.zip
	@rm -f terraform/tfplan
	@rm -rf .pytest_cache/ .coverage htmlcov/
	@echo "Cleanup complete"

setup: env local-up tf-init
	@echo "Setup complete! Run 'make tf-apply' to deploy infrastructure"

full-test: local-up tf-init tf-apply test

# Quick local development workflow
quick-start: env local-up
	@echo ""
	@echo "Local environment is running!"
	@echo "Next steps:"
	@echo "  1. cd terraform && terraform init && terraform apply"
	@echo "  2. cd ../tests && python functional_test.py"
	@echo ""

# View queue messages
queue-check:
	@echo "Checking SQS queue..."
	@QUEUE_URL=$$(cd terraform && terraform output -raw sqs_queue_url); \
	aws --endpoint-url=http://localhost:4566 sqs get-queue-attributes \
		--queue-url $$QUEUE_URL \
		--attribute-names All

# View Lambda logs
logs:
	@LOG_GROUP=$$(cd terraform && terraform output -raw lambda_cloudwatch_log_group 2>/dev/null); \
	if [ -n "$$LOG_GROUP" ]; then \
		aws logs tail $$LOG_GROUP --follow; \
	else \
		echo "Lambda not deployed yet. Run 'make tf-apply' first."; \
	fi
