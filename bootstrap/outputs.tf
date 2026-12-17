output "state_bucket" {
  description = "Name of the state bucket - put it in envs/*/backend.hcl."
  value       = aws_s3_bucket.state.id
}

output "lock_table" {
  description = "Name of the lock table - put it in envs/*/backend.hcl."
  value       = aws_dynamodb_table.lock.name
}

output "region" {
  description = "Region of the backend."
  value       = var.region
}
