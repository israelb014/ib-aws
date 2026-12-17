terraform {
  required_version = ">= 1.9"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }

  # Partial configuration: terraform init -backend-config=backend.hcl
  # (bucket/table come from the bootstrap stack outputs).
  backend "s3" {
    key     = "ib-aws/prod/terraform.tfstate"
    encrypt = true
  }
}

locals {
  env  = "prod"
  name = "ib-aws-${local.env}"
  tags = {
    project = "ib-aws"
    env     = local.env
    owner   = "israel"
  }
}

provider "aws" {
  region = var.region

  # Emulator support (moto_server / LocalStack). Leave aws_endpoint unset for real AWS.
  access_key                  = var.aws_endpoint == null ? null : "test"
  secret_key                  = var.aws_endpoint == null ? null : "test"
  skip_credentials_validation = var.aws_endpoint != null
  skip_requesting_account_id  = var.aws_endpoint != null
  skip_metadata_api_check     = var.aws_endpoint != null
  s3_use_path_style           = var.aws_endpoint != null

  dynamic "endpoints" {
    for_each = var.aws_endpoint == null ? [] : [var.aws_endpoint]
    content {
      apigatewayv2 = endpoints.value
      cloudwatch   = endpoints.value
      dynamodb     = endpoints.value
      ec2          = endpoints.value
      events       = endpoints.value
      iam          = endpoints.value
      kms          = endpoints.value
      lambda       = endpoints.value
      logs         = endpoints.value
      s3           = endpoints.value
      sqs          = endpoints.value
      ssm          = endpoints.value
      sts          = endpoints.value
    }
  }

  default_tags {
    tags = local.tags
  }
}

module "storage" {
  source = "../../modules/storage"

  name                    = local.name
  ttl_days                = var.retention_days
  dynamodb_billing_mode   = var.dynamodb_billing_mode
  dynamodb_read_capacity  = var.dynamodb_read_capacity
  dynamodb_write_capacity = var.dynamodb_write_capacity
  point_in_time_recovery  = var.point_in_time_recovery
  archive_expiration_days = var.archive_expiration_days
  force_destroy           = var.force_destroy
  # The emulator speaks plain HTTP, so the TLS-only bucket policy would deny Terraform itself.
  deny_insecure_transport = var.aws_endpoint == null
  tags                    = local.tags
}

module "network" {
  source = "../../modules/network"

  name                    = local.name
  cidr_block              = var.vpc_cidr
  enable_nat_gateway      = var.enable_nat_gateway
  flow_log_retention_days = var.log_retention_days
  kms_key_arn             = module.storage.kms_key_arn
  tags                    = local.tags
}

module "checker" {
  source = "../../modules/checker"

  name                 = local.name
  source_dir           = "${path.module}/../../lambdas/checker"
  targets              = var.targets
  table_name           = module.storage.table_name
  table_arn            = module.storage.table_arn
  kms_key_arn          = module.storage.kms_key_arn
  schedule_expression  = var.schedule_expression
  retention_days       = var.retention_days
  memory_size          = var.checker_memory_size
  reserved_concurrency = var.checker_reserved_concurrency
  log_retention_days   = var.log_retention_days
  log_level            = var.log_level
  tracing_mode         = var.tracing_mode
  # In the VPC only when the private subnets can reach the internet.
  subnet_ids         = var.enable_nat_gateway ? module.network.private_subnet_ids : []
  security_group_ids = var.enable_nat_gateway ? [module.network.lambda_security_group_id] : []
  tags               = local.tags
}

module "api" {
  source = "../../modules/api"

  name                   = local.name
  source_dir             = "${path.module}/../../lambdas/api"
  table_name             = module.storage.table_name
  table_arn              = module.storage.table_arn
  targets_parameter_name = module.checker.targets_parameter_name
  targets_parameter_arn  = module.checker.targets_parameter_arn
  kms_key_arn            = module.storage.kms_key_arn
  memory_size            = var.api_memory_size
  reserved_concurrency   = var.api_reserved_concurrency
  throttling_burst_limit = var.api_throttling_burst_limit
  throttling_rate_limit  = var.api_throttling_rate_limit
  log_retention_days     = var.log_retention_days
  tracing_mode           = var.tracing_mode
  tags                   = local.tags
}
