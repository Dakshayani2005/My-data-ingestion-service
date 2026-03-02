locals {
  name_prefix = "${var.project_name}-${var.environment}"
}

# ============================================================================
# RDS Subnet Group
# ============================================================================
resource "aws_db_subnet_group" "this" {
  name       = "${local.name_prefix}-subnet-group"
  subnet_ids = var.private_subnet_ids

  tags = merge(
    var.common_tags,
    {
      Name = "${local.name_prefix}-subnet-group"
    }
  )
}

# ============================================================================
# Security Group for RDS
# ============================================================================
resource "aws_security_group" "rds" {
  name        = "${local.name_prefix}-rds-sg"
  description = "Security group for RDS database"
  vpc_id      = var.vpc_id

  # Egress rule: allow all outbound traffic
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    var.common_tags,
    {
      Name = "${local.name_prefix}-rds-sg"
    }
  )
}

# ============================================================================
# Allow inbound traffic from Lambda
# ============================================================================
resource "aws_security_group_rule" "rds_from_lambda" {
  type                     = "ingress"
  from_port                = local.db_port
  to_port                  = local.db_port
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.lambda.id
  security_group_id        = aws_security_group.rds.id
  description              = "Allow MySQL/PostgreSQL from Lambda"
}

# ============================================================================
# Security Group for Lambda
# ============================================================================
resource "aws_security_group" "lambda" {
  name        = "${local.name_prefix}-lambda-sg"
  description = "Security group for Lambda function"
  vpc_id      = var.vpc_id

  # Egress rule: allow all outbound traffic
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    var.common_tags,
    {
      Name = "${local.name_prefix}-lambda-sg"
    }
  )
}

# ============================================================================
# RDS Instance
# ============================================================================
resource "aws_db_instance" "this" {
  identifier            = "${local.name_prefix}-db"
  engine                = var.rds_engine
  engine_version        = var.rds_engine_version
  instance_class        = var.rds_instance_class
  allocated_storage     = var.rds_allocated_storage
  storage_type          = "gp2"
  storage_encrypted     = var.rds_storage_encrypted
  
  # Database configuration
  db_name  = var.rds_db_name
  username = var.rds_username
  password = var.rds_password
  port     = local.db_port
  
  # Network configuration
  db_subnet_group_name   = aws_db_subnet_group.this.name
  publicly_accessible    = false
  vpc_security_group_ids = [aws_security_group.rds.id]

  # Backup and maintenance
  backup_retention_period = var.rds_backup_retention_days
  backup_window           = "03:00-04:00"
  maintenance_window      = "mon:04:00-mon:05:00"
  
  # High availability
  multi_az = var.rds_multi_az

  # Skip final snapshot for dev environments
  skip_final_snapshot       = true
  final_snapshot_identifier = null

  # Enable logging
  enabled_cloudwatch_logs_exports = local.cloudwatch_logs

  deletion_protection = false

  tags = merge(
    var.common_tags,
    {
      Name = "${local.name_prefix}-db"
    }
  )
}

locals {
  db_port              = var.rds_engine == "postgres" ? 5432 : 3306
  cloudwatch_logs      = var.rds_engine == "postgres" ? ["postgresql"] : ["error", "general", "slowquery"]
}
