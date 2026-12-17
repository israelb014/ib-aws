mock_provider "aws" {
  mock_data "aws_region" {
    defaults = {
      region = "eu-central-1"
    }
  }
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }
  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }
  mock_resource "aws_cloudwatch_log_group" {
    defaults = {
      arn = "arn:aws:logs:eu-central-1:123456789012:log-group:test"
    }
  }
  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/test-api"
    }
  }
  mock_resource "aws_lambda_function" {
    defaults = {
      invoke_arn = "arn:aws:apigateway:eu-central-1:lambda:path/2015-03-31/functions/arn:aws:lambda:eu-central-1:123456789012:function:test-api/invocations"
    }
  }
  mock_resource "aws_apigatewayv2_api" {
    defaults = {
      execution_arn = "arn:aws:execute-api:eu-central-1:123456789012:abc123"
      api_endpoint  = "https://abc123.execute-api.eu-central-1.amazonaws.com"
    }
  }
}

variables {
  name                   = "test"
  source_dir             = "../../lambdas/api"
  table_name             = "test-checks"
  table_arn              = "arn:aws:dynamodb:eu-central-1:123456789012:table/test-checks"
  targets_parameter_name = "/test/targets"
  targets_parameter_arn  = "arn:aws:ssm:eu-central-1:123456789012:parameter/test/targets"
  kms_key_arn            = "arn:aws:kms:eu-central-1:123456789012:key/test"
}

run "routes_and_integration" {
  command = apply

  assert {
    condition     = tolist(output.routes) == tolist(["GET /history/{target}", "GET /status"])
    error_message = "Exactly GET /status and GET /history/{target} expected."
  }

  assert {
    condition     = aws_apigatewayv2_api.this.protocol_type == "HTTP"
    error_message = "Must be an HTTP API."
  }

  assert {
    condition     = aws_apigatewayv2_integration.lambda.payload_format_version == "2.0" && aws_apigatewayv2_integration.lambda.integration_type == "AWS_PROXY"
    error_message = "Lambda proxy integration with payload 2.0 expected."
  }

  assert {
    condition     = one(aws_apigatewayv2_stage.default.default_route_settings).throttling_rate_limit == 10
    error_message = "Stage throttling expected."
  }

  assert {
    condition     = length(aws_apigatewayv2_stage.default.access_log_settings) == 1
    error_message = "Access logging expected."
  }

  assert {
    condition     = aws_lambda_permission.apigw.source_arn == "arn:aws:execute-api:eu-central-1:123456789012:abc123/*/*"
    error_message = "Invoke permission must be scoped to this API."
  }
}

run "api_role_is_read_only" {
  command = apply

  assert {
    condition = toset(flatten([
      for s in jsondecode(aws_iam_role_policy.this.policy).Statement : s.Action
    ])) == toset(["dynamodb:Query", "ssm:GetParameter", "logs:CreateLogStream", "logs:PutLogEvents", "kms:Decrypt", "xray:PutTraceSegments", "xray:PutTelemetryRecords"])
    error_message = "API role must be read-only."
  }
}
