mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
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
  mock_resource "aws_sqs_queue" {
    defaults = {
      arn = "arn:aws:sqs:eu-central-1:123456789012:test-checker-dlq"
    }
  }
  mock_resource "aws_ssm_parameter" {
    defaults = {
      arn = "arn:aws:ssm:eu-central-1:123456789012:parameter/test/targets"
    }
  }
  mock_resource "aws_cloudwatch_event_rule" {
    defaults = {
      arn = "arn:aws:events:eu-central-1:123456789012:rule/test-checker-schedule"
    }
  }
  mock_resource "aws_lambda_function" {
    defaults = {
      arn = "arn:aws:lambda:eu-central-1:123456789012:function:test-checker"
    }
  }
  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/test-checker"
    }
  }
}

variables {
  name        = "test"
  source_dir  = "../../lambdas/checker"
  table_name  = "test-checks"
  table_arn   = "arn:aws:dynamodb:eu-central-1:123456789012:table/test-checks"
  kms_key_arn = "arn:aws:kms:eu-central-1:123456789012:key/test"
  targets = [
    { id = "ib-fix", url = "https://ib-fix.com" },
    { id = "lobby-screen", url = "https://israelb014.github.io/lobby-screen" },
  ]
}

run "schedule_runtime_dlq_logs" {
  command = apply

  assert {
    condition     = aws_cloudwatch_event_rule.schedule.schedule_expression == "rate(5 minutes)"
    error_message = "Checker must run every 5 minutes."
  }

  assert {
    condition     = aws_lambda_function.this.runtime == "python3.12" && aws_lambda_function.this.handler == "handler.handler"
    error_message = "Wrong runtime/handler."
  }

  assert {
    condition     = one(aws_lambda_function.this.dead_letter_config).target_arn == aws_sqs_queue.dlq.arn
    error_message = "Lambda async failures must go to the DLQ."
  }

  assert {
    condition     = one(aws_cloudwatch_event_target.lambda.dead_letter_config).arn == aws_sqs_queue.dlq.arn
    error_message = "EventBridge delivery failures must go to the DLQ."
  }

  assert {
    condition     = aws_cloudwatch_log_group.this.retention_in_days == 14 && aws_cloudwatch_log_group.this.name == "/aws/lambda/test-checker"
    error_message = "Log group with retention expected."
  }

  assert {
    condition     = jsondecode(aws_ssm_parameter.targets.value)[1].id == "lobby-screen"
    error_message = "Targets must be stored as JSON in SSM."
  }

  assert {
    condition     = aws_lambda_function.this.environment[0].variables["RETENTION_DAYS"] == "30"
    error_message = "TTL retention must be passed to the function."
  }
}

run "iam_is_least_privilege" {
  command = apply

  assert {
    condition = toset(flatten([
      for s in jsondecode(aws_iam_role_policy.this.policy).Statement : s.Action if s.Sid == "WriteResults"
    ])) == toset(["dynamodb:PutItem", "dynamodb:BatchWriteItem"])
    error_message = "Checker may only write items."
  }

  assert {
    condition = alltrue([
      for s in jsondecode(aws_iam_role_policy.this.policy).Statement :
      s.Resource != "*" if s.Sid != "XRay"
    ])
    error_message = "Only X-Ray may use a wildcard resource."
  }

  assert {
    condition     = !strcontains(aws_iam_role_policy.this.policy, "ec2:CreateNetworkInterface")
    error_message = "No VPC permissions when not in a VPC."
  }
}

run "vpc_mode" {
  command = plan

  variables {
    subnet_ids         = ["subnet-1", "subnet-2"]
    security_group_ids = ["sg-1"]
  }

  assert {
    condition     = length(aws_lambda_function.this.vpc_config) == 1
    error_message = "vpc_config expected when subnets are given."
  }
}

run "rejects_bad_targets" {
  command = plan

  variables {
    targets = [{ id = "Bad ID", url = "ftp://x" }]
  }

  expect_failures = [var.targets]
}
