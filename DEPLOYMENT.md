# Deployment Guide

This guide provides step-by-step instructions for deploying the Data Ingestion Service to AWS.

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [Local Testing (Recommended First Step)](#local-testing)
3. [AWS Account Setup](#aws-account-setup)
4. [Prepare for Deployment](#prepare-for-deployment)
5. [Deploy to AWS](#deploy-to-aws)
6. [Verify Deployment](#verify-deployment)
7. [Production Checklist](#production-checklist)
8. [Monitoring & Maintenance](#monitoring--maintenance)

## Prerequisites

### Software

```bash
# Check AWS CLI installation
aws --version
# AWS CLI 2.x required

# Check Terraform installation
terraform version
# Terraform 1.0+ required

# Check Python
python3 --version
# Python 3.9+ required

# Optional: MySQL client for database verification
mysql --version
```

### AWS Account Requirements

- Active AWS account with billing enabled
- IAM user with appropriate permissions (see IAM Policy below)
- No existing resources that would conflict with naming

### IAM Permissions Required

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "ec2:*",
        "rds:*",
        "lambda:*",
        "sqs:*",
        "iam:*",
        "logs:*",
        "cloudwatch:*",
        "s3:*",
        "dynamodb:*"
      ],
      "Resource": "*"
    }
  ]
}
```

## Local Testing

**Highly recommended** - Test locally before AWS deployment.

```bash
# 1. Start local environment
docker-compose up -d

# 2. Initialize Terraform
cd terraform
terraform init

# 3. Plan deployment
terraform plan

# 4. Apply to LocalStack
terraform apply -auto-approve

# 5. Run functional tests
cd ../tests
python functional_test.py

# 6. Verify everything works
cd ..
docker-compose logs -f
```

All tests passing? Great! Proceed to AWS deployment.

## AWS Account Setup

### Step 1: Configure AWS Credentials

```bash
# Configure AWS CLI
aws configure

# Follow prompts:
# AWS Access Key ID: [Your access key]
# AWS Secret Access Key: [Your secret key]
# Default region: us-east-1
# Default output format: json

# Verify configuration
aws sts get-caller-identity

# Output should show your Account ID, User ARN, etc.
```

### Step 2: Create Terraform State Backend

The state backend stores Terraform state securely in AWS.

```bash
# 1. Create S3 bucket for state
BUCKET_NAME="my-tf-state-$(date +%s)"
aws s3 mb s3://$BUCKET_NAME --region us-east-1

# 2. Enable versioning (for backup)
aws s3api put-bucket-versioning \
  --bucket $BUCKET_NAME \
  --versioning-configuration Status=Enabled

# 3. Enable encryption
aws s3api put-bucket-encryption \
  --bucket $BUCKET_NAME \
  --server-side-encryption-configuration '{
    "Rules": [{
      "ApplyServerSideEncryptionByDefault": {
        "SSEAlgorithm": "AES256"
      }
    }]
  }'

# 4. Block public access
aws s3api put-public-access-block \
  --bucket $BUCKET_NAME \
  --public-access-block-configuration \
  "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"

# 5. Create DynamoDB table for state locking
aws dynamodb create-table \
  --table-name terraform-state-lock \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --provisioned-throughput ReadCapacityUnits=5,WriteCapacityUnits=5 \
  --region us-east-1

# 6. Save bucket name for later
echo "TERRAFORM_STATE_BUCKET=$BUCKET_NAME" >> ~/.bashrc
source ~/.bashrc
```

## Prepare for Deployment

### Step 1: Update Backend Configuration

Edit `terraform/backend.tf`:

```hcl
terraform {
  backend "s3" {
    bucket         = "my-tf-state-1234567890"  # Replace with your bucket
    key            = "data-ingestion/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "terraform-state-lock"
    encrypt        = true
  }
}
```

### Step 2: Create Terraform Variables File

Create `terraform/terraform.tfvars`:

```hcl
# AWS Configuration
aws_region     = "us-east-1"
environment    = "prod"
project_name   = "data-ingestion-service"
use_localstack = false

# VPC Configuration (defaults are fine)
vpc_cidr_block = "10.0.0.0/16"

# RDS Configuration - IMPORTANT: Change password!
rds_engine                = "mysql"
rds_engine_version        = "8.0.35"
rds_instance_class        = "db.t3.micro"    # Or larger for production
rds_allocated_storage     = 20               # GB
rds_db_name               = "ingestion_db"
rds_username              = "ingest_user"
rds_password              = "GenerateStrongPassword123!!"  # CHANGE THIS!
rds_multi_az              = true             # For production
rds_storage_encrypted     = true
rds_backup_retention_days = 30               # For production

# Lambda Configuration
lambda_memory_size                     = 512
lambda_timeout                         = 60
lambda_reserved_concurrent_executions  = 100
lambda_log_retention_days              = 30
```

### Step 3: Generate Strong RDS Password

```bash
# Generate a random password
openssl rand -base64 32

# Output example: "aBcD1234efgh5678ijkL9012mnop+QrS/t=="
# Copy this and update terraform.tfvars
```

### Step 4: Initialize Terraform with Backend

```bash
cd terraform

# Initialize with backend
terraform init

# When prompted about existing state, you can safely remove it:
# "Do you want to copy existing state to the new backend?"
# Answer: yes (if you have local state from testing)

# Validate configuration
terraform validate

# Plan deployment
terraform plan -out=tfplan
```

## Deploy to AWS

### Step 1: Review the Plan

```bash
# The terraform plan output shows what will be created:
# - VPC with public/private subnets
# - RDS database instance
# - SQS queue and DLQ
# - Lambda function and IAM roles
# - CloudWatch log groups
# - Security groups and NACLs

# Review carefully and ensure everything looks correct
```

### Step 2: Apply Configuration

```bash
cd terraform

# Apply the plan
terraform apply tfplan

# This will take approximately 15-20 minutes
# Wait for "Apply complete!" message

# Save the outputs
terraform output > outputs.txt
```

### Step 3: Build and Deploy Lambda

```bash
# Go back to project root
cd ..

# Create Lambda deployment package
zip -r lambda_function.zip src/lambda_handler.py src/requirements.txt

# Get Lambda function name
FUNCTION_NAME=$(cd terraform && terraform output -raw lambda_function_name)

# Update Lambda code
aws lambda update-function-code \
  --function-name $FUNCTION_NAME \
  --zip-file fileb://lambda_function.zip

# Update Lambda configuration (if needed)
aws lambda update-function-configuration \
  --function-name $FUNCTION_NAME \
  --timeout 60 \
  --memory-size 512 \
  --environment Variables={LOG_LEVEL=INFO}
```

### Step 4: Wait for RDS to Initialize

```bash
# The RDS instance takes 5-10 minutes to become available
# Check status:
aws rds describe-db-instances \
  --db-instance-identifier data-ingestion-service-prod-db \
  --query 'DBInstances[0].DBInstanceStatus'

# Wait for: "available"

# Once available, you can optionally verify connectivity:
RDS_ENDPOINT=$(cd terraform && terraform output -raw rds_endpoint)
mysql -h $RDS_ENDPOINT \
  -u ingest_user \
  -p"YourPassword" \
  -e "SELECT DATABASE();"
```

## Verify Deployment

### Step 1: Check All Resources

```bash
# Check Lambda
aws lambda get-function --function-name data-ingestion-service-prod-function

# Check SQS Queue
QUEUE_URL=$(cd terraform && terraform output -raw sqs_queue_url)
aws sqs get-queue-attributes --queue-url $QUEUE_URL --attribute-names All

# Check RDS
aws rds describe-db-instances \
  --db-instance-identifier data-ingestion-service-prod-db \
  --query 'DBInstances[0].[DBInstanceIdentifier,DBInstanceStatus,Engine]'

# Check VPC
aws ec2 describe-vpcs --filters "Name=tag:Name,Values=*data-ingestion*"
```

### Step 2: Send Test Message

```bash
# Get queue URL
QUEUE_URL=$(cd terraform && terraform output -raw sqs_queue_url)

# Send test message
aws sqs send-message \
  --queue-url $QUEUE_URL \
  --message-body '{
    "user_id": "test-user-001",
    "event_type": "login",
    "timestamp": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
    "details": {
      "ip": "192.168.1.1",
      "browser": "Chrome"
    }
  }'

# Output will show MessageId
```

### Step 3: Verify in Database

```bash
# Wait 5-10 seconds for Lambda to process

# Check records in database
RDS_ENDPOINT=$(cd terraform && terraform output -raw rds_endpoint | cut -d: -f1)

mysql -h $RDS_ENDPOINT \
  -u ingest_user \
  -p"YourPassword" \
  ingestion_db \
  -e "SELECT COUNT(*) as total_records FROM ingested_data;"

# Should show 1 record
```

### Step 4: Check Lambda Logs

```bash
# Get log group name
LOG_GROUP=$(cd terraform && terraform output -raw lambda_cloudwatch_log_group)

# View latest logs
aws logs tail $LOG_GROUP --follow

# Or search for specific log streams
aws logs describe-log-streams --log-group-name $LOG_GROUP

# Get recent log events
aws logs get-log-events \
  --log-group-name $LOG_GROUP \
  --log-stream-name $(aws logs describe-log-streams \
    --log-group-name $LOG_GROUP \
    --order-by LastEventTime \
    --descending \
    --max-items 1 \
    --query 'logStreams[0].logStreamName' \
    --output text)
```

## Production Checklist

Before going live, verify:

- [ ] All resources created successfully
- [ ] Lambda function can access RDS
- [ ] Test messages process correctly
- [ ] DLQ configured with max receive count = 3
- [ ] CloudWatch logs enabled with 30-day retention
- [ ] RDS Multi-AZ enabled
- [ ] RDS automated backups enabled (30 days)
- [ ] Security groups restrict RDS to Lambda only
- [ ] NACLs configured for private subnets
- [ ] No hardcoded credentials in code
- [ ] Monitoring/alarms configured
- [ ] Disaster recovery plan documented

### Enable Monitoring

```bash
# Create CloudWatch Alarm for Lambda errors
aws cloudwatch put-metric-alarm \
  --alarm-name data-ingestion-lambda-errors \
  --alarm-description "Alert on Lambda function errors" \
  --metric-name Errors \
  --namespace AWS/Lambda \
  --statistic Sum \
  --period 300 \
  --threshold 5 \
  --comparison-operator GreaterThanOrEqualToThreshold \
  --evaluation-periods 1

# Create alarm for SQS queue age
aws cloudwatch put-metric-alarm \
  --alarm-name data-ingestion-queue-age \
  --alarm-description "Alert when messages are old" \
  --metric-name ApproximateAgeOfOldestMessage \
  --namespace AWS/SQS \
  --statistic Maximum \
  --period 300 \
  --threshold 3600 \
  --comparison-operator GreaterThanThreshold \
  --evaluation-periods 2
```

## Monitoring & Maintenance

### Regular Checks

```bash
# Daily: Check error rates
aws cloudwatch get-metric-statistics \
  --namespace AWS/Lambda \
  --metric-name Errors \
  --start-time $(date -u -d '1 day ago' +%Y-%m-%dT%H:%M:%S) \
  --end-time $(date -u +%Y-%m-%dT%H:%M:%S) \
  --period 3600 \
  --statistics Sum

# Weekly: Check database size
aws rds describe-db-instances \
  --db-instance-identifier data-ingestion-service-prod-db \
  --query 'DBInstances[0].AllocatedStorage'

# Monthly: Review Lambda performance
# - Check duration metrics
# - Review error patterns
# - Adjust memory/timeout if needed
```

### Updating Lambda Code

```bash
# 1. Make code changes
# 2. Rebuild package
zip -r lambda_function.zip src/

# 3. Update function
aws lambda update-function-code \
  --function-name data-ingestion-service-prod-function \
  --zip-file fileb://lambda_function.zip

# 4. Verify update
aws lambda get-function \
  --function-name data-ingestion-service-prod-function \
  --query 'Configuration.[LastModified,CodeSize]'
```

### Scaling Up

```bash
# To handle more messages, increase:

# 1. Lambda memory/concurrency
terraform apply -var="lambda_memory_size=1024" -var="lambda_reserved_concurrent_executions=500"

# 2. RDS instance class (requires downtime)
terraform apply -var="rds_instance_class=db.t3.small"

# 3. SQS visibility timeout (if needed)
terraform apply -var="sqs_visibility_timeout=600"
```

### Disaster Recovery

```bash
# 1. Backup database
aws rds create-db-snapshot \
  --db-instance-identifier data-ingestion-service-prod-db \
  --db-snapshot-identifier manual-backup-$(date +%Y%m%d-%H%M%S)

# 2. Monitor DLQ for messages
aws sqs get-queue-attributes \
  --queue-url $(cd terraform && terraform output -raw sqs_dlq_url) \
  --attribute-names ApproximateNumberOfMessages

# 3. If needed, restore from backup
aws rds restore-db-instance-from-db-snapshot \
  --db-instance-identifier data-ingestion-service-restored \
  --db-snapshot-identifier manual-backup-TIMESTAMP
```

## Troubleshooting

### Lambda cannot connect to RDS

```bash
# 1. Check security groups
aws ec2 describe-security-groups \
  --filters "Name=tag:Name,Values=*rds*"

# 2. Verify Lambda is in correct VPC/subnets
aws lambda get-function-configuration \
  --function-name data-ingestion-service-prod-function \
  --query 'VpcConfig'

# 3. Check RDS security group allows inbound from Lambda SG
aws ec2 describe-security-group-rules \
  --filters "Name=group-id,Values=<rds-sg-id>"
```

### Messages not processing

```bash
# 1. Check Lambda execution
aws cloudwatch get-metric-statistics \
  --namespace AWS/Lambda \
  --metric-name Invocations \
  --start-time $(date -u -d '1 hour ago' +%Y-%m-%dT%H:%M:%S) \
  --end-time $(date -u +%Y-%m-%dT%H:%M:%S) \
  --period 60 \
  --statistics Sum

# 2. Check Lambda logs for errors
aws logs tail /aws/lambda/data-ingestion-service-prod-function --follow

# 3. Verify event source mapping
aws lambda list-event-source-mappings \
  --function-name data-ingestion-service-prod-function
```

---

**Last Updated**: January 2026
**Questions?** See README.md for additional resources.
