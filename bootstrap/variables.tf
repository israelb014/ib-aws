variable "region" {
  description = "AWS region for the state bucket and lock table."
  type        = string
  default     = "eu-central-1"
}

variable "state_bucket_prefix" {
  description = "Prefix of the state bucket name (a random suffix is added)."
  type        = string
  default     = "ib-aws-tfstate-"
}

variable "lock_table_name" {
  description = "DynamoDB table used for state locking."
  type        = string
  default     = "ib-aws-tflock"
}

variable "aws_endpoint" {
  description = "Custom endpoint for every service (emulator testing). null = real AWS."
  type        = string
  default     = null
}

variable "deny_insecure_transport" {
  description = "Attach a bucket policy denying non-TLS requests. Forced off when aws_endpoint is set (HTTP emulator)."
  type        = bool
  default     = true
}

variable "force_destroy" {
  description = "Allow destroying the state bucket while it still holds state versions (CI/emulator only)."
  type        = bool
  default     = false
}
