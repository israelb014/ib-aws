variable "name" {
  description = "Name prefix for every resource."
  type        = string
}

variable "source_dir" {
  description = "Directory containing handler.py for the API Lambda."
  type        = string
}

variable "table_name" {
  description = "DynamoDB table with check results."
  type        = string
}

variable "table_arn" {
  description = "ARN of that table (scopes the IAM policy to Query)."
  type        = string
}

variable "targets_parameter_name" {
  description = "SSM parameter with the target list."
  type        = string
}

variable "targets_parameter_arn" {
  description = "ARN of that SSM parameter."
  type        = string
}

variable "kms_key_arn" {
  description = "KMS key for logs, the SSM parameter and Lambda environment variables."
  type        = string
}

variable "memory_size" {
  description = "Lambda memory in MB."
  type        = number
  default     = 128
}

variable "timeout" {
  description = "Lambda timeout in seconds (API Gateway HTTP APIs cap at 30)."
  type        = number
  default     = 10
}

variable "reserved_concurrency" {
  description = "Reserved concurrency (-1 = unreserved). Caps cost under abuse."
  type        = number
  default     = 10
}

variable "throttling_burst_limit" {
  description = "API Gateway stage burst limit."
  type        = number
  default     = 20
}

variable "throttling_rate_limit" {
  description = "API Gateway stage steady-state requests per second."
  type        = number
  default     = 10
}

variable "log_retention_days" {
  description = "Retention for the function and access log groups."
  type        = number
  default     = 14
}

variable "cors_allow_origins" {
  description = "Origins allowed by CORS (the API is read-only and public)."
  type        = list(string)
  default     = ["*"]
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
