variable "name" {
  description = "Name prefix for every resource."
  type        = string
}

variable "source_dir" {
  description = "Directory containing handler.py for the checker Lambda."
  type        = string
}

variable "targets" {
  description = "Monitored targets, stored as JSON in SSM Parameter Store. id: lowercase slug used as DynamoDB partition key."
  type = list(object({
    id  = string
    url = string
  }))

  validation {
    condition     = alltrue([for t in var.targets : can(regex("^[a-z0-9][a-z0-9-]{0,62}$", t.id)) && can(regex("^https?://", t.url))])
    error_message = "Each target needs a lowercase slug id and an http(s) URL."
  }
}

variable "table_name" {
  description = "DynamoDB table the checker writes to."
  type        = string
}

variable "table_arn" {
  description = "ARN of that DynamoDB table (scopes the IAM policy)."
  type        = string
}

variable "kms_key_arn" {
  description = "KMS key for logs, SQS, the SSM parameter and Lambda environment variables."
  type        = string
}

variable "schedule_expression" {
  description = "EventBridge schedule."
  type        = string
  default     = "rate(5 minutes)"
}

variable "retention_days" {
  description = "Days a result is kept (DynamoDB TTL)."
  type        = number
  default     = 30
}

variable "memory_size" {
  description = "Lambda memory in MB."
  type        = number
  default     = 128
}

variable "timeout" {
  description = "Lambda timeout in seconds."
  type        = number
  default     = 60
}

variable "check_timeout_seconds" {
  description = "Per-URL HTTP timeout."
  type        = number
  default     = 10
}

variable "reserved_concurrency" {
  description = "Reserved concurrency (-1 = unreserved). One run every 5 minutes needs 1."
  type        = number
  default     = 2
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention for the function."
  type        = number
  default     = 14
}

variable "log_level" {
  description = "Python log level."
  type        = string
  default     = "INFO"
}

variable "subnet_ids" {
  description = "Private subnets to run in. Empty = outside the VPC (no NAT needed)."
  type        = list(string)
  default     = []
}

variable "security_group_ids" {
  description = "Security groups when running in the VPC."
  type        = list(string)
  default     = []
}

variable "tracing_mode" {
  description = "X-Ray tracing mode: Active or PassThrough."
  type        = string
  default     = "Active"
}

variable "tags" {
  description = "Tags added to every resource."
  type        = map(string)
  default     = {}
}
