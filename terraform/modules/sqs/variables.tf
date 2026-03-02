variable "project_name" {
  description = "Project name"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "visibility_timeout" {
  description = "SQS visibility timeout in seconds"
  type        = number
  default     = 300
}

variable "message_retention_period" {
  description = "Message retention period in seconds"
  type        = number
  default     = 1209600
}

variable "max_receive_count" {
  description = "Maximum receive count before sending to DLQ"
  type        = number
  default     = 3
}

variable "dlq_retention_period" {
  description = "DLQ message retention period in seconds"
  type        = number
  default     = 1209600
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
}
