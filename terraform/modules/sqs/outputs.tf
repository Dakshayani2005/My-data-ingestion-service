output "queue_url" {
  description = "Main ingestion queue URL"
  value       = aws_sqs_queue.ingestion.url
}

output "queue_arn" {
  description = "Main ingestion queue ARN"
  value       = aws_sqs_queue.ingestion.arn
}

output "queue_name" {
  description = "Main ingestion queue name"
  value       = aws_sqs_queue.ingestion.name
}

output "dlq_url" {
  description = "Dead-letter queue URL"
  value       = aws_sqs_queue.dlq.url
}

output "dlq_arn" {
  description = "Dead-letter queue ARN"
  value       = aws_sqs_queue.dlq.arn
}

output "dlq_name" {
  description = "Dead-letter queue name"
  value       = aws_sqs_queue.dlq.name
}
