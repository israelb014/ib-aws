output "api_endpoint" {
  description = "Base URL of the HTTP API."
  value       = aws_apigatewayv2_api.this.api_endpoint
}

output "api_id" {
  description = "HTTP API ID."
  value       = aws_apigatewayv2_api.this.id
}

output "function_name" {
  description = "API Lambda name."
  value       = aws_lambda_function.this.function_name
}

output "routes" {
  description = "Route keys served by the API."
  value       = sort(keys(aws_apigatewayv2_route.this))
}
