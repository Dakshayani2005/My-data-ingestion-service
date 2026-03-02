# Pre-Deployment Checklist

Use this checklist to ensure everything is ready before deploying to AWS.

## Prerequisites ✓

- [ ] Git installed and repository initialized
- [ ] Docker and Docker Compose installed
- [ ] AWS account with billing enabled
- [ ] AWS CLI v2 installed and configured
- [ ] Terraform 1.0+ installed
- [ ] Python 3.9+ installed
- [ ] MySQL client installed (optional, for database verification)
- [ ] Text editor or IDE for editing files

## Local Setup ✓

- [ ] Read GETTING_STARTED.md
- [ ] Copied .env.example to .env
- [ ] Docker daemon is running
- [ ] `docker-compose up -d` starts all services successfully
- [ ] All services are healthy: `docker-compose ps`
- [ ] Can connect to MySQL: `mysql -h localhost -u ingest_user -p...`
- [ ] Can access LocalStack: `aws --endpoint-url=http://localhost:4566 s3 ls`

## Terraform Validation ✓

- [ ] All files in terraform/ directory are present
- [ ] All modules in terraform/modules/ are complete
  - [ ] vpc/ directory has main.tf, variables.tf, outputs.tf
  - [ ] sqs/ directory has main.tf, variables.tf, outputs.tf
  - [ ] rds/ directory has main.tf, variables.tf, outputs.tf
  - [ ] lambda/ directory has main.tf, variables.tf, outputs.tf
- [ ] `cd terraform && terraform validate` returns success
- [ ] `terraform fmt -recursive` formats all files correctly
- [ ] No syntax errors or warnings

## Lambda Function ✓

- [ ] src/lambda_handler.py exists and has no syntax errors
- [ ] src/requirements.txt lists pymysql and python-dotenv
- [ ] Lambda function can be packaged: `python -m py_compile src/lambda_handler.py`
- [ ] All environment variables are documented in .env.example
- [ ] Error handling is implemented
- [ ] Logging is configured

## Database Schema ✓

- [ ] localstack-init/init.sql exists
- [ ] Schema creates ingested_data table with all required columns
- [ ] Schema creates event_log table for audit trail
- [ ] Proper indexes are defined
- [ ] Character set is utf8mb4

## Testing ✓

- [ ] tests/functional_test.py exists
- [ ] tests/functional_test.sh exists
- [ ] Test scripts can be executed
- [ ] Test scripts have appropriate permissions: `chmod +x tests/functional_test.sh`
- [ ] Both test scripts check for required dependencies

## Documentation ✓

- [ ] README.md is complete with 800+ lines
- [ ] DEPLOYMENT.md has step-by-step AWS instructions
- [ ] QUICKREF.md has command reference
- [ ] IMPLEMENTATION.md documents what was built
- [ ] GETTING_STARTED.md provides quick start guide
- [ ] All documentation is formatted in markdown
- [ ] All code examples in documentation work

## Configuration Files ✓

- [ ] .env.example has all required variables
- [ ] .gitignore excludes sensitive files
- [ ] Makefile has all necessary targets
- [ ] docker-compose.yml has all services configured
- [ ] Dockerfile.lambda builds successfully: `docker build -f Dockerfile.lambda -t data-ingestion-lambda .`

## Security ✓

- [ ] No hardcoded credentials in any file
- [ ] No AWS access keys in code
- [ ] RDS password is strong (20+ characters, mixed types)
- [ ] .env file is in .gitignore
- [ ] Secrets are passed via environment variables
- [ ] IAM policy follows least privilege
- [ ] Security groups restrict access appropriately
- [ ] Network ACLs are configured
- [ ] No public RDS access allowed

## Local Testing ✓

- [ ] `cd terraform && terraform init` completes successfully
- [ ] `terraform plan` shows all resources to be created
- [ ] `terraform apply -auto-approve` deploys successfully
- [ ] `terraform output` shows all expected values
- [ ] `cd ../tests && python functional_test.py` runs successfully
- [ ] Test messages appear in database
- [ ] Lambda logs show successful processing
- [ ] DLQ properly configured and tested

## AWS Account Setup (Before Production) ✓

- [ ] AWS credentials configured: `aws sts get-caller-identity`
- [ ] Appropriate IAM permissions verified
- [ ] S3 bucket created for Terraform state
- [ ] DynamoDB table created for state locking
- [ ] S3 bucket has versioning enabled
- [ ] S3 bucket is encrypted
- [ ] S3 bucket is not publicly accessible

## Pre-Deployment Configuration (Before Production) ✓

- [ ] terraform/backend.tf updated with S3 bucket name
- [ ] terraform/terraform.tfvars created with production values
- [ ] RDS password updated to strong value (not default)
- [ ] Environment variable set: `export TF_VAR_rds_password=<strong-password>`
- [ ] AWS region selected and consistent
- [ ] Multi-AZ enabled in terraform.tfvars for production
- [ ] Backup retention set to 30 days or higher
- [ ] Lambda timeout is appropriate for workload
- [ ] Reserved concurrency set for expected load

## Code Quality ✓

- [ ] No Python syntax errors: `python -m py_compile src/lambda_handler.py`
- [ ] Lambda function has proper error handling
- [ ] Lambda function logs all operations
- [ ] All Terraform files are formatted consistently
- [ ] All variables have descriptions
- [ ] All outputs have descriptions
- [ ] Code includes comments for complex logic
- [ ] README includes architecture diagram

## Final Verification ✓

- [ ] All 26+ files are present
- [ ] Total lines of code/documentation: 4,650+
- [ ] All documentation files render correctly in markdown
- [ ] Test files are executable and documented
- [ ] Makefile targets work: `make help`
- [ ] No TODO items left in code
- [ ] No commented-out code blocks
- [ ] All imports are used in Python files
- [ ] All Terraform variables are used

## Ready to Deploy? ✓

- [ ] This entire checklist is complete
- [ ] Team has reviewed the architecture
- [ ] Security review is complete
- [ ] Cost estimate is acceptable
- [ ] Backup and recovery plan is documented
- [ ] Monitoring and alerting plan is documented
- [ ] Runbook for operations is created
- [ ] Deployment approved by stakeholders

## Post-Deployment (After AWS Deployment) ✓

- [ ] All resources created in AWS
- [ ] CloudWatch log groups are accessible
- [ ] Test messages processed successfully
- [ ] Data appears in RDS database
- [ ] Alarms and metrics are functioning
- [ ] Team is trained on operations
- [ ] Runbooks are accessible
- [ ] Backup and recovery tested
- [ ] Monitoring dashboard is set up
- [ ] Cost monitoring is active

---

## Quick Checklist for Fast Review

```
Local Setup:
  [ ] Docker running
  [ ] .env configured
  [ ] docker-compose up works
  [ ] Tests pass

Terraform:
  [ ] Validate passes
  [ ] Plan shows resources
  [ ] Apply succeeds
  [ ] Outputs correct

AWS (if deploying):
  [ ] Credentials configured
  [ ] Backend setup complete
  [ ] terraform.tfvars ready
  [ ] Security review done

Ready to Go:
  [ ] All documentation read
  [ ] This checklist complete
  [ ] Team trained
```

---

## Common Issues During Checklist

| Issue | Solution |
|-------|----------|
| Docker not running | Start Docker daemon |
| Terraform validate fails | Check syntax in .tf files |
| Tests can't connect to DB | Verify docker-compose up success |
| AWS credentials error | Run `aws configure` again |
| Backend creation fails | Check S3 bucket permissions |
| Lambda timeout | Increase `lambda_timeout` variable |

## Notes

- Print this checklist and keep it handy
- Check items off as you complete them
- Share with your team for deployment
- Keep in version control
- Update before each deployment

---

**Status**: Use this to verify readiness before deployment
**Last Updated**: January 2026
**Estimated Time to Complete**: 2-3 hours (first time), 30 min (subsequent)
