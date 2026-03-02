locals {
  name_prefix = "${var.project_name}-${var.environment}"
}

# ============================================================================
# Dead-Letter Queue (DLQ)
# ============================================================================
resource "aws_sqs_queue" "dlq" {
  name                      = "${local.name_prefix}-dlq"
  message_retention_seconds = var.dlq_retention_period
  visibility_timeout_seconds = var.visibility_timeout

  tags = merge(
    var.common_tags,
    {
      Name = "${local.name_prefix}-dlq"
      Type = "DeadLetterQueue"
    }
  )
}

# ============================================================================
# Main Ingestion Queue
# ============================================================================
resource "aws_sqs_queue" "ingestion" {
  name                       = "${local.name_prefix}-queue"
  visibility_timeout_seconds = var.visibility_timeout
  message_retention_seconds  = var.message_retention_period
  
  # Configure DLQ redrive policy
  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dlq.arn
    maxReceiveCount     = var.max_receive_count
  })

  tags = merge(
    var.common_tags,
    {
      Name = "${local.name_prefix}-queue"
      Type = "IngestionQueue"
    }
  )
}

# ============================================================================
# DLQ Redrive Allow Policy
# ============================================================================
resource "aws_sqs_queue_redrive_allow_policy" "dlq" {
  queue_url = aws_sqs_queue.dlq.id

  redrive_allow_policy = jsonencode({
    sourceQueueArns = [aws_sqs_queue.ingestion.arn]
  })
}
