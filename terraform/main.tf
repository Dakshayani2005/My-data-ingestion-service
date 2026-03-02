# VPC Module
module "vpc" {
  source = "./modules/vpc"

  project_name            = var.project_name
  environment             = var.environment
  vpc_cidr_block          = var.vpc_cidr_block
  private_subnet_cidrs    = var.private_subnet_cidrs
  public_subnet_cidrs     = var.public_subnet_cidrs
  common_tags             = var.common_tags
}

# SQS Module
module "sqs_ingestion" {
  source = "./modules/sqs"

  project_name                    = var.project_name
  environment                     = var.environment
  visibility_timeout              = var.sqs_visibility_timeout
  message_retention_period        = var.sqs_message_retention_period
  max_receive_count               = var.sqs_max_receive_count
  dlq_retention_period            = var.sqs_dlq_retention_period
  common_tags                     = var.common_tags
}

# RDS Module
module "rds_db" {
  source = "./modules/rds"

  project_name              = var.project_name
  environment               = var.environment
  vpc_id                    = module.vpc.vpc_id
  private_subnet_ids        = module.vpc.private_subnet_ids
  rds_engine                = var.rds_engine
  rds_engine_version        = var.rds_engine_version
  rds_instance_class        = var.rds_instance_class
  rds_allocated_storage     = var.rds_allocated_storage
  rds_db_name               = var.rds_db_name
  rds_username              = var.rds_username
  rds_password              = var.rds_password
  rds_multi_az              = var.rds_multi_az
  rds_storage_encrypted     = var.rds_storage_encrypted
  rds_backup_retention_days = var.rds_backup_retention_days
  common_tags               = var.common_tags
}

# Lambda Module
module "data_ingestion_lambda" {
  source = "./modules/lambda"

  project_name                       = var.project_name
  environment                        = var.environment
  sqs_queue_arn                      = module.sqs_ingestion.queue_arn
  sqs_queue_url                      = module.sqs_ingestion.queue_url
  rds_endpoint                       = module.rds_db.db_instance_endpoint
  rds_port                           = module.rds_db.db_instance_port
  rds_database_name                  = var.rds_db_name
  rds_username                       = var.rds_username
  rds_password                       = var.rds_password
  vpc_id                             = module.vpc.vpc_id
  subnet_ids                         = module.vpc.private_subnet_ids
  rds_security_group_id              = module.rds_db.rds_security_group_id
  lambda_memory_size                 = var.lambda_memory_size
  lambda_timeout                     = var.lambda_timeout
  lambda_reserved_concurrent_executions = var.lambda_reserved_concurrent_executions
  lambda_log_retention_days          = var.lambda_log_retention_days
  common_tags                        = var.common_tags

  depends_on = [module.rds_db]
}

# Initialize RDS Database Schema
resource "null_resource" "rds_schema_init" {
  triggers = {
    rds_endpoint = module.rds_db.db_instance_endpoint
  }

  provisioner "local-exec" {
    command = <<-EOT
      echo "Waiting for RDS to be ready..."
      sleep 60
      echo "Creating database schema..."
      mysql -h ${module.rds_db.db_instance_address} \
            -P ${module.rds_db.db_instance_port} \
            -u ${var.rds_username} \
            -p${var.rds_password} \
            -e "CREATE DATABASE IF NOT EXISTS ${var.rds_db_name}; \
                USE ${var.rds_db_name}; \
                CREATE TABLE IF NOT EXISTS ingested_data ( \
                  id VARCHAR(36) PRIMARY KEY, \
                  timestamp DATETIME, \
                  payload_json JSON, \
                  status VARCHAR(50) \
                );"
      echo "Schema creation complete."
    EOT
  }

  depends_on = [module.rds_db]
}