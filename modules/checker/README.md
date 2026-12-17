# checker

Python 3.12 Lambda that reads the target list from SSM Parameter Store, probes every URL in parallel and writes one item per target to DynamoDB. Runs on an EventBridge schedule (every 5 minutes by default) with retries and an encrypted SQS dead-letter queue for both EventBridge delivery failures and failed async invocations. Least-privilege IAM, log group with retention, X-Ray, reserved concurrency.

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
| [aws_cloudwatch_event_rule.schedule](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_event_rule) | resource |
| [aws_cloudwatch_event_target.lambda](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_event_target) | resource |
| [aws_cloudwatch_log_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group) | resource |
| [aws_iam_role.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_lambda_function.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lambda_function) | resource |
| [aws_lambda_function_event_invoke_config.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lambda_function_event_invoke_config) | resource |
| [aws_lambda_permission.events](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lambda_permission) | resource |
| [aws_sqs_queue.dlq](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/sqs_queue) | resource |
| [aws_sqs_queue_policy.dlq](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/sqs_queue_policy) | resource |
| [aws_ssm_parameter.targets](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssm_parameter) | resource |
| [archive_file.code](https://registry.terraform.io/providers/hashicorp/archive/latest/docs/data-sources/file) | data source |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_iam_policy_document.dlq](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_partition.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| kms\_key\_arn | KMS key for logs, SQS, the SSM parameter and Lambda environment variables. | `string` | n/a | yes |
| name | Name prefix for every resource. | `string` | n/a | yes |
| source\_dir | Directory containing handler.py for the checker Lambda. | `string` | n/a | yes |
| table\_arn | ARN of that DynamoDB table (scopes the IAM policy). | `string` | n/a | yes |
| table\_name | DynamoDB table the checker writes to. | `string` | n/a | yes |
| targets | Monitored targets, stored as JSON in SSM Parameter Store. id: lowercase slug used as DynamoDB partition key. | <pre>list(object({<br/>    id  = string<br/>    url = string<br/>  }))</pre> | n/a | yes |
| check\_timeout\_seconds | Per-URL HTTP timeout. | `number` | `10` | no |
| log\_level | Python log level. | `string` | `"INFO"` | no |
| log\_retention\_days | CloudWatch Logs retention for the function. | `number` | `14` | no |
| memory\_size | Lambda memory in MB. | `number` | `128` | no |
| reserved\_concurrency | Reserved concurrency (-1 = unreserved). One run every 5 minutes needs 1. | `number` | `2` | no |
| retention\_days | Days a result is kept (DynamoDB TTL). | `number` | `30` | no |
| schedule\_expression | EventBridge schedule. | `string` | `"rate(5 minutes)"` | no |
| security\_group\_ids | Security groups when running in the VPC. | `list(string)` | `[]` | no |
| subnet\_ids | Private subnets to run in. Empty = outside the VPC (no NAT needed). | `list(string)` | `[]` | no |
| tags | Tags added to every resource. | `map(string)` | `{}` | no |
| timeout | Lambda timeout in seconds. | `number` | `60` | no |
| tracing\_mode | X-Ray tracing mode: Active or PassThrough. | `string` | `"Active"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| dlq\_arn | Dead-letter queue ARN. |
| dlq\_url | Dead-letter queue URL. |
| function\_arn | Checker Lambda ARN. |
| function\_name | Checker Lambda name. |
| log\_group\_name | CloudWatch log group of the function. |
| schedule\_rule\_name | EventBridge rule name. |
| targets\_parameter\_arn | SSM parameter ARN (the API Lambda reads it too). |
| targets\_parameter\_name | SSM parameter holding the target list (JSON). |
<!-- END_TF_DOCS -->
