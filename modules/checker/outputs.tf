output "function_name" {
  description = "Checker Lambda name."
  value       = aws_lambda_function.this.function_name
}

output "function_arn" {
  description = "Checker Lambda ARN."
  value       = aws_lambda_function.this.arn
}

output "targets_parameter_name" {
  description = "SSM parameter holding the target list (JSON)."
  value       = aws_ssm_parameter.targets.name
}

output "targets_parameter_arn" {
  description = "SSM parameter ARN (the API Lambda reads it too)."
  value       = aws_ssm_parameter.targets.arn
}

output "dlq_url" {
  description = "Dead-letter queue URL."
  value       = aws_sqs_queue.dlq.id
}

output "dlq_arn" {
  description = "Dead-letter queue ARN."
  value       = aws_sqs_queue.dlq.arn
}

output "schedule_rule_name" {
  description = "EventBridge rule name."
  value       = aws_cloudwatch_event_rule.schedule.name
}

output "log_group_name" {
  description = "CloudWatch log group of the function."
  value       = aws_cloudwatch_log_group.this.name
}
