# api

HTTP API Gateway (payload 2.0) with `GET /status` and `GET /history/{target}` routed to a read-only Python 3.12 Lambda (`dynamodb:Query` + `ssm:GetParameter` only). Stage throttling, JSON access logs, CORS for GET, reserved concurrency.

Tested by `terraform test` (`tests/*.tftest.hcl`, mocked AWS provider) and by the end-to-end apply in `envs/dev`.

## Usage

See [`envs/dev/main.tf`](../../envs/dev/main.tf) for a complete example.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.9 |
| archive | >= 2.7, < 3.0 |
| aws | >= 6.0, < 7.0 |

## Providers

| Name | Version |
| ---- | ------- |
| archive | >= 2.7, < 3.0 |
| aws | >= 6.0, < 7.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_apigatewayv2_api.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/apigatewayv2_api) | resource |
| [aws_apigatewayv2_integration.lambda](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/apigatewayv2_integration) | resource |
| [aws_apigatewayv2_route.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/apigatewayv2_route) | resource |
| [aws_apigatewayv2_stage.default](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/apigatewayv2_stage) | resource |
| [aws_cloudwatch_log_group.access](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group) | resource |
| [aws_cloudwatch_log_group.function](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group) | resource |
| [aws_iam_role.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_lambda_function.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lambda_function) | resource |
| [aws_lambda_permission.apigw](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lambda_permission) | resource |
| [archive_file.code](https://registry.terraform.io/providers/hashicorp/archive/latest/docs/data-sources/file) | data source |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_partition.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| kms\_key\_arn | KMS key for logs, the SSM parameter and Lambda environment variables. | `string` | n/a | yes |
| name | Name prefix for every resource. | `string` | n/a | yes |
| source\_dir | Directory containing handler.py for the API Lambda. | `string` | n/a | yes |
| table\_arn | ARN of that table (scopes the IAM policy to Query). | `string` | n/a | yes |
| table\_name | DynamoDB table with check results. | `string` | n/a | yes |
| targets\_parameter\_arn | ARN of that SSM parameter. | `string` | n/a | yes |
| targets\_parameter\_name | SSM parameter with the target list. | `string` | n/a | yes |
| cors\_allow\_origins | Origins allowed by CORS (the API is read-only and public). | `list(string)` | <pre>[<br/>  "*"<br/>]</pre> | no |
| log\_retention\_days | Retention for the function and access log groups. | `number` | `14` | no |
| memory\_size | Lambda memory in MB. | `number` | `128` | no |
| reserved\_concurrency | Reserved concurrency (-1 = unreserved). Caps cost under abuse. | `number` | `10` | no |
| tags | Tags added to every resource. | `map(string)` | `{}` | no |
| throttling\_burst\_limit | API Gateway stage burst limit. | `number` | `20` | no |
| throttling\_rate\_limit | API Gateway stage steady-state requests per second. | `number` | `10` | no |
| timeout | Lambda timeout in seconds (API Gateway HTTP APIs cap at 30). | `number` | `10` | no |
| tracing\_mode | X-Ray tracing mode: Active or PassThrough. | `string` | `"Active"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| api\_endpoint | Base URL of the HTTP API. |
| api\_id | HTTP API ID. |
| function\_name | API Lambda name. |
| routes | Route keys served by the API. |
<!-- END_TF_DOCS -->
