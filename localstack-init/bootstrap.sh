#!/bin/bash
# LocalStack Initialization Script
# This script sets up AWS resources for local development and testing

set -e

echo "=========================================="
echo "LocalStack Bootstrap - Initializing AWS Services"
echo "=========================================="

AWS_REGION=${AWS_REGION:-us-east-1}
ENDPOINT_URL=${LOCALSTACK_ENDPOINT_URL:-http://localhost:4566}

# Function to wait for LocalStack to be ready
wait_for_localstack() {
    echo "Waiting for LocalStack to be ready..."
    for i in {1..60}; do
        if awslocal kinesis list-streams > /dev/null 2>&1; then
            echo "LocalStack is ready!"
            return 0
        fi
        echo "Attempt $i/60: Waiting for LocalStack..."
        sleep 1
    done
    echo "LocalStack failed to start within 60 seconds"
    return 1
}

# Wait for LocalStack
wait_for_localstack

echo ""
echo "=========================================="
echo "Creating Terraform Backend Resources"
echo "=========================================="

# Create S3 bucket for Terraform state
echo "Creating S3 bucket: local-terraform-state"
awslocal s3 mb s3://local-terraform-state 2>/dev/null || echo "Bucket already exists"

# Create DynamoDB table for Terraform state locking
echo "Creating DynamoDB table: terraform-state-lock"
awslocal dynamodb create-table \
    --table-name terraform-state-lock \
    --attribute-definitions AttributeName=LockID,AttributeType=S \
    --key-schema AttributeName=LockID,KeyType=HASH \
    --provisioned-throughput ReadCapacityUnits=5,WriteCapacityUnits=5 \
    2>/dev/null || echo "Table already exists"

echo ""
echo "=========================================="
echo "Bootstrap Complete!"
echo "=========================================="
echo "LocalStack is ready for Terraform deployment"
echo "S3 Bucket: local-terraform-state"
echo "DynamoDB Table: terraform-state-lock"
echo "=========================================="