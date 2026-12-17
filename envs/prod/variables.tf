variable "region" {
  description = "AWS region."
  type        = string
  default     = "eu-central-1"
}

variable "aws_endpoint" {
  description = "Custom endpoint for every service (emulator testing). null = real AWS."
  type        = string
  default     = null
}

variable "targets" {
  description = "URLs to monitor."
  type = list(object({
    id  = string
    url = string
  }))
  default = [
    { id = "ib-fix", url = "https://ib-fix.com" },
    { id = "ibgames", url = "https://israelb014.github.io/ibgames" },
    { id = "lobby-screen", url = "https://israelb014.github.io/lobby-screen" },
  ]
}

variable "schedule_expression" {
  description = "How often the checker runs."
  type        = string
  default     = "rate(5 minutes)"
}

variable "retention_days" {
  description = "Days of history kept in DynamoDB (TTL)."
  type        = number
  default     = 30
}

variable "vpc_cidr" {
  description = "VPC CIDR."
  type        = string
}

variable "enable_nat_gateway" {
  description = "NAT gateway for the private subnets (and run the checker inside the VPC)."
  type        = bool
  default     = false
}

variable "dynamodb_billing_mode" {
  description = "PAY_PER_REQUEST or PROVISIONED."
  type        = string
  default     = "PAY_PER_REQUEST"
}

variable "dynamodb_read_capacity" {
  description = "RCUs when PROVISIONED."
  type        = number
  default     = 5
}

variable "dynamodb_write_capacity" {
  description = "WCUs when PROVISIONED."
  type        = number
  default     = 5
}

variable "point_in_time_recovery" {
  description = "DynamoDB PITR."
  type        = bool
  default     = true
}

variable "archive_expiration_days" {
  description = "Days before archive objects expire."
  type        = number
  default     = 365
}

variable "force_destroy" {
  description = "Allow destroying non-empty buckets and the table (dev/test only)."
  type        = bool
  default     = false
}

variable "checker_memory_size" {
  description = "Checker Lambda memory (MB)."
  type        = number
  default     = 128
}

variable "checker_reserved_concurrency" {
  description = "Checker reserved concurrency."
  type        = number
  default     = 2
}

variable "api_memory_size" {
  description = "API Lambda memory (MB)."
  type        = number
  default     = 128
}

variable "api_reserved_concurrency" {
  description = "API reserved concurrency."
  type        = number
  default     = 10
}

variable "api_throttling_burst_limit" {
  description = "API Gateway burst limit."
  type        = number
  default     = 20
}

variable "api_throttling_rate_limit" {
  description = "API Gateway steady-state RPS."
  type        = number
  default     = 10
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention."
  type        = number
  default     = 14
}

variable "log_level" {
  description = "Lambda log level."
  type        = string
  default     = "INFO"
}

variable "tracing_mode" {
  description = "X-Ray tracing mode for the Lambdas."
  type        = string
  default     = "Active"
}
