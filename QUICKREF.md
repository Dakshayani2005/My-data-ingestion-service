# Quick Reference Guide

## Common Commands

### Local Development

```bash
# Start environment
docker-compose up -d

# Stop environment
docker-compose down

# View logs
docker-compose logs -f

# Check service status
docker-compose ps
```

### Terraform

```bash
# Initialize
cd terraform && terraform init

# Plan
terraform plan

# Apply
terraform apply -auto-approve

# Destroy
terraform destroy -auto-approve

# Show outputs
terraform output

# Get specific value
terraform output -raw sqs_queue_url

# Format code
terraform fmt -recursive

# Validate
terraform validate
```

### Testing

```bash
# Python test
cd tests && python functional_test.py

# Bash test
cd tests && bash functional_test.sh

# Send test message
aws --endpoint-url=http://localhost:4566 sqs send-message \
  --queue-url $QUEUE_URL \
  --message-body '{"user_id":"test","event":"login"}'
```

### Database

```bash
# Connect to local MySQL
mysql -h localhost -u ingest_user -pSecurePassword123! ingestion_db

# Query records
mysql -h localhost -u ingest_user -pSecurePassword123! ingestion_db \
  -e "SELECT * FROM ingested_data LIMIT 10;"

# Count records
mysql -h localhost -u ingest_user -pSecurePassword123! ingestion_db \
  -e "SELECT COUNT(*) FROM ingested_data;"

# Connect to AWS RDS
RDS_ENDPOINT=$(cd terraform && terraform output -raw rds_endpoint | cut -d: -f1)
mysql -h $RDS_ENDPOINT -u ingest_user -pPassword ingestion_db
```

### AWS CLI

```bash
# List SQS queues
aws --endpoint-url=http://localhost:4566 sqs list-queues

# Get queue URL
aws --endpoint-url=http://localhost:4566 sqs get-queue-url \
  --queue-name data-ingestion-service-dev-queue

# Get queue attributes
aws --endpoint-url=http://localhost:4566 sqs get-queue-attributes \
  --queue-url $QUEUE_URL \
  --attribute-names All

# Receive message (for debugging)
aws --endpoint-url=http://localhost:4566 sqs receive-message \
  --queue-url $QUEUE_URL

# List Lambda functions
aws --endpoint-url=http://localhost:4566 lambda list-functions

# Invoke Lambda (test)
aws --endpoint-url=http://localhost:4566 lambda invoke \
  --function-name data-ingestion-service-dev-function \
  --payload '{"Records":[]}' \
  response.json
```

## Variable Reference

### VPC
- `vpc_cidr_block`: VPC network range (default: 10.0.0.0/16)
- `private_subnet_cidrs`: Private subnet ranges (default: [10.0.1.0/24, 10.0.2.0/24])
- `public_subnet_cidrs`: Public subnet ranges (default: [10.0.10.0/24])

### RDS
- `rds_engine`: mysql or postgres (default: mysql)
- `rds_instance_class`: db.t3.micro to db.r6g.16xlarge (default: db.t3.micro)
- `rds_allocated_storage`: GB (default: 20)
- `rds_multi_az`: true/false for high availability (default: false)
- `rds_backup_retention_days`: 1-35 (default: 7)

### Lambda
- `lambda_memory_size`: 128-10240 MB (default: 512)
- `lambda_timeout`: seconds (default: 60)
- `lambda_reserved_concurrent_executions`: (default: 100)
- `lambda_log_retention_days`: (default: 14)

### SQS
- `sqs_visibility_timeout`: seconds (default: 300)
- `sqs_message_retention_period`: seconds (default: 1209600 = 14 days)
- `sqs_max_receive_count`: retries before DLQ (default: 3)

## Environment Variables

Key environment variables for Lambda:
- `DB_HOST`: RDS endpoint hostname
- `DB_PORT`: Database port (3306 for MySQL, 5432 for PostgreSQL)
- `DB_NAME`: Database name (ingestion_db)
- `DB_USER`: Database username (ingest_user)
- `DB_PASSWORD`: Database password
- `LOG_LEVEL`: Logging level (INFO, DEBUG, WARNING, ERROR)

## Database Schema

### ingested_data Table
```sql
CREATE TABLE ingested_data (
  id VARCHAR(36) PRIMARY KEY,        -- UUID
  timestamp DATETIME(6),             -- ISO format
  payload_json JSON,                 -- Original message
  status VARCHAR(50),                -- SUCCESS, FAILED, PENDING
  created_at TIMESTAMP,              -- Record creation
  updated_at TIMESTAMP               -- Last update
);
```

### event_log Table
```sql
CREATE TABLE event_log (
  id INT AUTO_INCREMENT PRIMARY KEY,
  data_id VARCHAR(36),
  event_type VARCHAR(50),
  event_message TEXT,
  created_at TIMESTAMP
);
```

## Troubleshooting Quick Fixes

| Problem | Quick Fix |
|---------|-----------|
| Docker containers won't start | `docker-compose down -v` then `docker-compose up` |
| Terraform init fails | Delete `.terraform` directory, try again |
| Lambda timeout | Increase `lambda_timeout` in variables |
| DB connection fails | Check security groups allow traffic |
| No messages in DB | Check Lambda logs: `docker-compose logs lambda` |
| LocalStack unhealthy | `docker-compose restart localstack` |
| Port already in use | Check `netstat -tlnp` and kill conflicting process |

## File Locations

```
Lambda code:         src/lambda_handler.py
Terraform main:      terraform/main.tf
VPC module:          terraform/modules/vpc/
RDS module:          terraform/modules/rds/
SQS module:          terraform/modules/sqs/
Lambda module:       terraform/modules/lambda/
Test script (Python): tests/functional_test.py
Test script (Bash):  tests/functional_test.sh
Local database:      Docker container (mysql)
LocalStack:          Docker container (localstack)
Environment file:    .env (created from .env.example)
```

## Useful Links

- [Terraform AWS Provider Docs](https://registry.terraform.io/providers/hashicorp/aws/latest)
- [AWS Lambda Documentation](https://docs.aws.amazon.com/lambda/)
- [AWS SQS Documentation](https://docs.aws.amazon.com/sqs/)
- [AWS RDS Documentation](https://docs.aws.amazon.com/rds/)
- [LocalStack Documentation](https://docs.localstack.cloud/)

## Getting Help

1. Check CloudWatch logs: `docker-compose logs -f` or `aws logs tail <log-group>`
2. Review Terraform state: `cd terraform && terraform state list`
3. Check resource attributes: `terraform state show <resource_path>`
4. Enable debug: `export TF_LOG=DEBUG` before running Terraform
5. Review README.md for detailed documentation

## Performance Tuning

### Lambda
- **Duration**: Monitor in CloudWatch, aim for <10s
- **Memory**: Test with 256-1024 MB, check cost vs performance
- **Concurrency**: Monitor throttles, increase if needed

### RDS
- **Connections**: Monitor max_connections limit
- **Storage**: Monitor free space, increase if trending
- **IOPS**: For high throughput, use provisioned IOPS

### SQS
- **Batch Size**: Adjust in Lambda event source mapping (default: 10)
- **Visibility Timeout**: Should be > Lambda timeout
- **Message Size**: Max 256 KB per message

## Security Reminders

✅ DO:
- Use strong passwords (20+ characters, mix of types)
- Store secrets in AWS Secrets Manager
- Enable encryption at rest and in transit
- Use VPC for database isolation
- Review IAM policies regularly
- Enable CloudTrail logging
- Set up CloudWatch alarms

❌ DON'T:
- Commit .env to git
- Hardcode passwords
- Use default passwords
- Make RDS publicly accessible
- Grant wildcard (*) permissions
- Ignore security group warnings
- Skip backups
- Disable encryption
