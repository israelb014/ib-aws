output "api_endpoint" {
  description = "Base URL: GET /status, GET /history/{target}."
  value       = module.api.api_endpoint
}

output "api_id" {
  description = "HTTP API ID."
  value       = module.api.api_id
}

output "api_function_name" {
  description = "API Lambda name."
  value       = module.api.function_name
}

output "checker_function_name" {
  description = "Checker Lambda name."
  value       = module.checker.function_name
}

output "dlq_url" {
  description = "Checker dead-letter queue."
  value       = module.checker.dlq_url
}

output "table_name" {
  description = "DynamoDB results table."
  value       = module.storage.table_name
}

output "bucket_name" {
  description = "Archive bucket."
  value       = module.storage.bucket_name
}

output "targets_parameter_name" {
  description = "SSM parameter with the target list."
  value       = module.checker.targets_parameter_name
}

output "vpc_id" {
  description = "VPC ID."
  value       = module.network.vpc_id
}
