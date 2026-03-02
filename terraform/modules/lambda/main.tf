locals {
  name_prefix     = "${var.project_name}-${var.environment}"
  # Path to the Lambda deployment zip, relative to the terraform/ working directory
  lambda_filename = "${path.root}/lambda_function.zip"
}

# ============================================================================
# Lambda Execution Role
# ============================================================================
resource "aws_iam_role" "lambda_role" {
  name               = "${local.name_prefix}-lambda-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = merge(
    var.common_tags,
    {
      Name = "${local.name_prefix}-lambda-role"
    }
  )
}

# ============================================================================
# IAM Policy: SQS Permissions (least privilege)
# ============================================================================
resource "aws_iam_role_policy" "lambda_sqs_policy" {
  name = "${local.name_prefix}-lambda-sqs-policy"
  role = aws_iam_role.lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ReceiveMessagesFromSQS"
        Effect = "Allow"
        Action = [
          "sqs:ReceiveMessage",
          "sqs:DeleteMessage",
          "sqs:GetQueueAttributes"
        ]
        Resource = var.sqs_queue_arn
      }
    ]
  })
}

# ============================================================================
# IAM Policy: RDS Connect Permissions (VPC Lambda requires ENI permissions)
# ============================================================================
resource "aws_iam_role_policy" "lambda_vpc_policy" {
  name = "${local.name_prefix}-lambda-vpc-policy"
  role = aws_iam_role.lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "VPCNetworkInterfacePermissions"
        Effect = "Allow"
        Action = [
          "ec2:CreateNetworkInterface",
          "ec2:DescribeNetworkInterfaces",
          "ec2:DeleteNetworkInterface",
          "ec2:AssignPrivateIpAddresses",
          "ec2:UnassignPrivateIpAddresses"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "ec2:Vpc" = "arn:aws:ec2:*:*:vpc/${var.vpc_id}"
          }
        }
      }
    ]
  })
}

# ============================================================================
# IAM Policy: CloudWatch Logs
# ============================================================================
resource "aws_iam_role_policy" "lambda_logs_policy" {
  name = "${local.name_prefix}-lambda-logs-policy"
  role = aws_iam_role.lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "CloudWatchLogsPermissions"
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:*:*:*"
      }
    ]
  })
}

# ============================================================================
# CloudWatch Log Group
# ============================================================================
resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${local.name_prefix}-function"
  retention_in_days = var.lambda_log_retention_days

  tags = merge(
    var.common_tags,
    {
      Name = "${local.name_prefix}-lambda-logs"
    }
  )
}

# ============================================================================
# Security Group for Lambda (to be used with VPC Lambda)
# ============================================================================
resource "aws_security_group" "lambda" {
  name        = "${local.name_prefix}-lambda-sg"
  description = "Security group for Lambda function"
  vpc_id      = var.vpc_id

  # Egress: allow all outbound traffic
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
# Lambda Function
# ============================================================================
resource "aws_lambda_function" "data_ingestion" {
  filename         = local.lambda_filename
  source_code_hash = fileexists(local.lambda_filename) ? filebase64sha256(local.lambda_filename) : null
  function_name    = "${local.name_prefix}-function"
  role            = aws_iam_role.lambda_role.arn
  handler         = "lambda_handler.lambda_handler"
  runtime         = "python3.11"
  timeout         = var.lambda_timeout
  memory_size     = var.lambda_memory_size

  # VPC Configuration: Lambda runs in private subnets
  vpc_config {
    subnet_ids         = var.subnet_ids
    security_group_ids = [aws_security_group.lambda.id]
  }

  # Environment variables for database connection
  environment {
    variables = {
      DB_HOST     = element(split(":", var.rds_endpoint), 0)
      DB_PORT     = tostring(var.rds_port)
      DB_NAME     = var.rds_database_name
      DB_USER     = var.rds_username
      DB_PASSWORD = var.rds_password
      LOG_LEVEL   = "INFO"
    }
  }

  layers = []

  depends_on = [
    aws_iam_role_policy.lambda_sqs_policy,
    aws_iam_role_policy.lambda_vpc_policy,
    aws_iam_role_policy.lambda_logs_policy,
    aws_cloudwatch_log_group.lambda
  ]

  tags = merge(
    var.common_tags,
    {
      Name = "${local.name_prefix}-function"
    }
  )
}

# ============================================================================
# Lambda Reserved Concurrent Executions
# ============================================================================
resource "aws_lambda_function_concurrency" "data_ingestion" {
  function_name             = aws_lambda_function.data_ingestion.function_name
  reserved_concurrent_executions = var.lambda_reserved_concurrent_executions
}

# ============================================================================
# SQS Event Source Mapping
# ============================================================================
resource "aws_lambda_event_source_mapping" "sqs_to_lambda" {
  event_source_arn = var.sqs_queue_arn
  function_name    = aws_lambda_function.data_ingestion.function_name
  batch_size       = 10

  # Enable partial batch failure reporting — failed items go back to SQS for retry/DLQ
  function_response_types = ["ReportBatchItemFailures"]

  # Parallelization factor (scales concurrent Lambda invocations per shard)
  scaling_config {
    maximum_concurrency = var.lambda_reserved_concurrent_executions
  }

  # Note: maximum_record_age_in_seconds and maximum_retry_attempts are NOT
  # supported for SQS event sources (only Kinesis/DynamoDB Streams).
  # Retry behaviour and DLQ routing is controlled by the SQS queue redrive policy.
}
