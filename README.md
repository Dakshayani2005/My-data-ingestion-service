# Data Ingestion Service on AWS

A production-ready Infrastructure as Code (IaC) solution for a scalable, serverless data ingestion service on AWS. This project demonstrates cloud architecture best practices, security patterns, and complete automation using Terraform.

## 📋 Table of Contents

- [Overview](#overview)
- [Architecture](#architecture)
- [Features](#features)
- [Prerequisites](#prerequisites)
- [Project Structure](#project-structure)
- [Local Development Setup](#local-development-setup)
- [AWS Deployment](#aws-deployment)
- [Testing](#testing)
- [Security Considerations](#security-considerations)
- [Troubleshooting](#troubleshooting)
- [Cost Optimization](#cost-optimization)

## 🎯 Overview

The Data Ingestion Service is a fully automated, scalable solution for ingesting data from various sources into a centralized database. It leverages AWS serverless technologies (Lambda, SQS) combined with managed databases (RDS) to provide a reliable, cost-effective pipeline for handling large volumes of incoming data.

**Use Cases:**
- Real-time event processing and analytics
- Data pipeline for ETL operations
- Log aggregation from multiple sources
- Data warehousing and analytics feeds

## 🏗️ Architecture

### Diagram

```
┌─────────────────────────────────────────────────────────────┐
│                         AWS Cloud                           │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  ┌────────────┐         ┌──────────────┐                    │
│  │    SQS     │────────▶│   Lambda     │                    │
│  │   Queue    │         │  Function    │                    │
│  └────────────┘         └──────┬───────┘                    │
│       ▲                        │                            │
│       │                        │                            │
│   Messages            VPC Connectivity                      │
│   (JSON)             (Private Subnets)                      │
│       │                        │                            │
│       │                        ▼                            │
│  ┌────────────┐         ┌──────────────┐                    │
│  │    DLQ     │◀────────│     RDS      │                    │
│  │  (SQS)     │         │   MySQL/     │                    │
│  └────────────┘         │   Postgres   │                    │
│                         └──────────────┘                    │
│                                                              │
│  ┌─────────────────────────────────────┐                   │
│  │        VPC (10.0.0.0/16)            │                   │
│  │  ┌──────────────────────────────┐   │                   │
│  │  │  Private Subnets (x2)        │   │                   │
│  │  │  - Lambda ENIs               │   │                   │
│  │  │  - RDS Instance              │   │                   │
│  │  └──────────────────────────────┘   │                   │
│  │  ┌──────────────────────────────┐   │                   │
│  │  │  Public Subnets (x1)         │   │                   │
│  │  │  - NAT Gateway               │   │                   │
│  │  └──────────────────────────────┘   │                   │
│  └─────────────────────────────────────┘                   │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

## ✨ Features

- ✅ **100% Terraform IaC**: Complete infrastructure defined as code
- ✅ **Serverless**: Lambda + SQS for automatic scaling
- ✅ **Resilient**: DLQ, retry policies, error handling
- ✅ **Secure**: VPC isolation, least-privilege IAM, encryption
- ✅ **Observable**: CloudWatch logs, metrics, detailed logging
- ✅ **Local Dev**: Docker Compose with LocalStack for testing
- ✅ **Modular**: Reusable Terraform modules for each component
- ✅ **Production-Ready**: Multi-AZ capable, backup enabled

## 📦 Prerequisites

### Local Development
- Docker & Docker Compose
- Git
- Bash/Shell (WSL2 on Windows)

### AWS Deployment
- AWS Account with billing enabled
- AWS CLI v2 configured
- Terraform 1.0+
- Python 3.9+

## 📁 Project Structure

```
my-data-ingestion-service/
├── .env.example                 # Environment variables template
├── Dockerfile.lambda            # Lambda container image
├── docker-compose.yml           # Local development stack
├── README.md
│
├── src/
│   ├── lambda_handler.py        # Lambda function code
│   └── requirements.txt         # Python dependencies
│
├── terraform/
│   ├── main.tf                  # Main orchestration
│   ├── variables.tf             # Input variables
│   ├── outputs.tf               # Outputs
│   ├── providers.tf             # AWS provider
│   ├── backend.tf               # State backend
│   └── modules/
│       ├── vpc/                 # VPC, subnets, NACLs
│       ├── sqs/                 # Queue and DLQ
│       ├── rds/                 # Database and security
│       └── lambda/              # Function and IAM
│
├── tests/
│   ├── functional_test.sh       # Bash test script
│   └── functional_test.py       # Python test script
│
└── localstack-init/
    ├── bootstrap.sh             # LocalStack setup
    └── init.sql                 # Database schema
```

## 🚀 Quick Start

### 1. Local Development Setup

```bash
# Clone and navigate
cd my-data-ingestion-service

# Copy environment file
cp .env.example .env

# Start local services
docker-compose up -d

# Verify services
docker-compose ps
```

### 2. Deploy to LocalStack

```bash
cd terraform
terraform init
terraform plan
terraform apply -auto-approve
```

### 3. Run Tests

```bash
cd tests
python functional_test.py
# or
bash functional_test.sh
```

### 4. Send Test Message

```bash
QUEUE_URL=$(cd terraform && terraform output -raw sqs_queue_url)

aws --endpoint-url=http://localhost:4566 sqs send-message \
  --queue-url $QUEUE_URL \
  --message-body '{"user_id":"test","event":"login"}'
```

### 5. Verify in Database

```bash
mysql -h localhost -u ingest_user -pSecurePassword123! ingestion_db \
  -e "SELECT COUNT(*) FROM ingested_data;"
```

## ☁️ AWS Production Deployment

### 1. Configure AWS Credentials

```bash
aws configure
```

### 2. Set Up Terraform Backend

```bash
# Create S3 bucket
aws s3 mb s3://my-tf-state-$(date +%s) --region us-east-1

# Create DynamoDB table
aws dynamodb create-table \
  --table-name terraform-state-lock \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --provisioned-throughput ReadCapacityUnits=5,WriteCapacityUnits=5
```

### 3. Update Backend Configuration

Edit `terraform/backend.tf` with your bucket name and region.

### 4. Deploy Infrastructure

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

### 5. Package the Lambda Function

The Terraform configuration expects `terraform/lambda_function.zip` to exist **before** running `terraform apply`. Build it from the project root:

```bash
# Install dependencies into package/ then zip everything
pip install -r src/requirements.txt -t package/
cd package && zip -r ../terraform/lambda_function.zip . && cd ..
zip -g terraform/lambda_function.zip src/lambda_handler.py
```

Or use the Makefile shortcut:

```bash
make package-lambda
```

## 🔐 Security Highlights

- **Network**: VPC isolation, private subnets, security groups, NACLs
- **Identity**: Least-privilege IAM roles, resource-scoped permissions
- **Data**: RDS encryption, encrypted backups, SSL/TLS connections
- **Secrets**: Environment variables (use AWS Secrets Manager in production)
- **Audit**: CloudWatch Logs, CloudTrail integration, structured logging

## 🧪 Testing

### Functional Test (Python)

```bash
cd tests
python functional_test.py \
  --aws-endpoint http://localhost:4566 \
  --db-host localhost \
  --wait-time 15
```

### Manual SQS Message

```bash
aws --endpoint-url=http://localhost:4566 sqs send-message \
  --queue-url <QUEUE_URL> \
  --message-body '{
    "user_id":"test-001",
    "event":"page_view",
    "timestamp":"2026-01-28T12:00:00Z"
  }'
```

### Check Logs

```bash
aws logs tail /aws/lambda/data-ingestion-service-dev-function --follow
```

## 🐛 Troubleshooting

| Issue | Solution |
|-------|----------|
| Docker not running | Start Docker daemon: `docker-compose up` |
| Terraform init fails | Check AWS credentials: `aws sts get-caller-identity` |
| Lambda timeout | Increase `lambda_timeout` in variables.tf |
| DB connection failed | Verify security groups and subnet routing |
| No messages in database | Check Lambda logs, verify SQS message format |

## 💰 Cost Optimization

**Development**: Use LocalStack (free, local only)

**Production** (Monthly Estimate for 1M messages):
- Lambda: ~$20 (1M invocations)
- SQS: ~$0.40 (40 request units)
- RDS: ~$30-100 (db.t3.micro to small)
- Data Transfer: ~$1-5 (depends on volume)
- **Total**: ~$51-126/month

Optimize with:
- Lambda reserved concurrency for predictable loads
- RDS Reserved Instances (1-3 year commitment)
- SQS batch operations
- CloudWatch log retention policies

## 📚 Documentation

- [Lambda Best Practices](https://docs.aws.amazon.com/lambda/latest/dg/best-practices.html)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest)
- [RDS Security](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/UsingWithRDS.html)
- [VPC Best Practices](https://docs.aws.amazon.com/vpc/latest/userguide/vpc-best-practices.html)

