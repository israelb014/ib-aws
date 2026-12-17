output "table_name" {
  description = "DynamoDB table holding check results."
  value       = aws_dynamodb_table.checks.name
}

output "table_arn" {
  description = "DynamoDB table ARN."
  value       = aws_dynamodb_table.checks.arn
}

output "bucket_name" {
  description = "Archive S3 bucket name."
  value       = aws_s3_bucket.archive.id
}

output "bucket_arn" {
  description = "Archive S3 bucket ARN."
  value       = aws_s3_bucket.archive.arn
}

output "kms_key_arn" {
  description = "Customer-managed KMS key for the stack."
  value       = aws_kms_key.this.arn
}

output "ttl_days" {
  description = "Retention used for the TTL attribute (the checker writes expires_at)."
  value       = var.ttl_days
}
