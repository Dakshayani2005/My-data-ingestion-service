output "db_instance_id" {
  description = "RDS database instance ID"
  value       = aws_db_instance.this.id
}

output "db_instance_endpoint" {
  description = "RDS database endpoint (hostname)"
  value       = aws_db_instance.this.endpoint
  sensitive   = true
}

output "db_instance_address" {
  description = "RDS database address (hostname only)"
  value       = aws_db_instance.this.address
  sensitive   = true
}

output "db_instance_port" {
  description = "RDS database port"
  value       = aws_db_instance.this.port
}

output "db_instance_name" {
  description = "RDS database name"
  value       = aws_db_instance.this.db_name
}

output "db_instance_resource_id" {
  description = "RDS database resource ID"
  value       = aws_db_instance.this.resource_id
}

output "rds_security_group_id" {
  description = "RDS security group ID"
  value       = aws_security_group.rds.id
}

output "lambda_security_group_id" {
  description = "Lambda security group ID"
  value       = aws_security_group.lambda.id
}

output "db_subnet_group_name" {
  description = "RDS subnet group name"
  value       = aws_db_subnet_group.this.name
}