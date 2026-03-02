# VPC Outputs
output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "vpc_cidr_block" {
  description = "VPC CIDR block"
  value       = module.vpc.vpc_cidr_block
}

output "private_subnet_ids" {
  description = "Private subnet IDs"
  value       = module.vpc.private_subnet_ids
}

output "public_subnet_ids" {
  description = "Public subnet IDs"
  value       = module.vpc.public_subnet_ids
}

# SQS Outputs
output "sqs_queue_url" {
  description = "SQS queue URL"
  value       = module.sqs_ingestion.queue_url
}

output "sqs_queue_arn" {
  description = "SQS queue ARN"
  value       = module.sqs_ingestion.queue_arn
}

output "sqs_dlq_url" {
  description = "SQS Dead-Letter Queue URL"
  value       = module.sqs_ingestion.dlq_url
}

output "sqs_dlq_arn" {
  description = "SQS Dead-Letter Queue ARN"
  value       = module.sqs_ingestion.dlq_arn
}

# RDS Outputs
output "rds_endpoint" {
  description = "RDS database endpoint"
  value       = module.rds_db.db_instance_endpoint
  sensitive   = true
}

output "rds_database_name" {
  description = "RDS database name"
  value       = module.rds_db.db_instance_name
}

output "rds_port" {
  description = "RDS database port"
  value       = module.rds_db.db_instance_port
}

output "rds_security_group_id" {
  description = "RDS security group ID"
  value       = module.rds_db.rds_security_group_id
}

# Lambda Outputs
output "lambda_function_name" {
  description = "Lambda function name"
  value       = module.data_ingestion_lambda.function_name
}

output "lambda_function_arn" {
  description = "Lambda function ARN"
  value       = module.data_ingestion_lambda.function_arn
}

output "lambda_role_arn" {
  description = "Lambda IAM role ARN"
  value       = module.data_ingestion_lambda.role_arn
}

output "lambda_cloudwatch_log_group" {
  description = "Lambda CloudWatch log group name"
  value       = module.data_ingestion_lambda.log_group_name
}

# Summary Output
# rds_endpoint is omitted here because it is sensitive; retrieve it via:
#   terraform output -raw rds_endpoint
output "deployment_summary" {
  description = "Deployment summary (non-sensitive fields only)"
  value = {
    region               = var.aws_region
    environment          = var.environment
    sqs_queue_url        = module.sqs_ingestion.queue_url
    lambda_function      = module.data_ingestion_lambda.function_name
    cloudwatch_log_group = module.data_ingestion_lambda.log_group_name
  }
  sensitive = false
}