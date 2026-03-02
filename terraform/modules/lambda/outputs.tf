output "function_name" {
  description = "Lambda function name"
  value       = aws_lambda_function.data_ingestion.function_name
}

output "function_arn" {
  description = "Lambda function ARN"
  value       = aws_lambda_function.data_ingestion.arn
}

output "function_qualified_arn" {
  description = "Lambda function qualified ARN"
  value       = aws_lambda_function.data_ingestion.qualified_arn
}

output "role_arn" {
  description = "Lambda IAM role ARN"
  value       = aws_iam_role.lambda_role.arn
}

output "log_group_name" {
  description = "CloudWatch log group name"
  value       = aws_cloudwatch_log_group.lambda.name
}

output "log_group_arn" {
  description = "CloudWatch log group ARN"
  value       = aws_cloudwatch_log_group.lambda.arn
}

output "security_group_id" {
  description = "Lambda security group ID"
  value       = aws_security_group.lambda.id
}

output "event_source_mapping_uuid" {
  description = "SQS event source mapping UUID"
  value       = aws_lambda_event_source_mapping.sqs_to_lambda.uuid
}
