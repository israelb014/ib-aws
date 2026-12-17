output "vpc_id" {
  description = "VPC ID."
  value       = aws_vpc.this.id
}

output "azs" {
  description = "The two availability zones used."
  value       = local.azs
}

output "public_subnet_ids" {
  description = "Public subnet IDs (one per AZ)."
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "Private subnet IDs (one per AZ)."
  value       = aws_subnet.private[*].id
}

output "lambda_security_group_id" {
  description = "Security group for Lambdas placed in the private subnets."
  value       = aws_security_group.lambda.id
}

output "nat_gateway_enabled" {
  description = "Whether the private subnets have a NAT route to the internet."
  value       = var.enable_nat_gateway
}
