variable "name" {
  description = "Name prefix for every resource."
  type        = string
}

variable "ttl_days" {
  description = "Days a check result stays in DynamoDB before TTL deletes it."
  type        = number
  default     = 30
}

variable "dynamodb_billing_mode" {
  description = "PAY_PER_REQUEST (default) or PROVISIONED."
  type        = string
  default     = "PAY_PER_REQUEST"

  validation {
    condition     = contains(["PAY_PER_REQUEST", "PROVISIONED"], var.dynamodb_billing_mode)
    error_message = "dynamodb_billing_mode must be PAY_PER_REQUEST or PROVISIONED."
  }
}

variable "dynamodb_read_capacity" {
  description = "Read capacity units when billing mode is PROVISIONED."
  type        = number
  default     = 5
}

variable "dynamodb_write_capacity" {
  description = "Write capacity units when billing mode is PROVISIONED."
  type        = number
  default     = 5
}

variable "point_in_time_recovery" {
  description = "Enable DynamoDB point-in-time recovery."
  type        = bool
  default     = true
}

variable "noncurrent_version_expiration_days" {
  description = "Days to keep non-current S3 object versions."
  type        = number
  default     = 30
}

variable "archive_transition_days" {
  description = "Days before current S3 objects move to STANDARD_IA."
  type        = number
  default     = 30
}

variable "archive_expiration_days" {
  description = "Days before current S3 objects expire."
  type        = number
  default     = 365
}

variable "force_destroy" {
  description = "Allow terraform destroy to delete a non-empty bucket (dev/test only)."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags added to every resource."
  type        = map(string)
  default     = {}
}

variable "deny_insecure_transport" {
  description = "Attach a bucket policy denying non-TLS requests. Only disable against an HTTP-only emulator."
  type        = bool
  default     = true
}
