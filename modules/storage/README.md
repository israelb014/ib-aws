# storage

Customer-managed KMS key (rotation on), the DynamoDB results table (`target_id` + `timestamp`, TTL on `expires_at`, SSE-KMS, optional PITR) and a private archive S3 bucket (versioning, SSE-KMS, public access blocked, TLS-only policy, lifecycle to STANDARD_IA and expiry).

Tested by `terraform test` (`tests/*.tftest.hcl`, mocked AWS provider) and by the end-to-end apply in `envs/dev`.

## Usage

See [`envs/dev/main.tf`](../../envs/dev/main.tf) for a complete example.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.9 |
| aws | >= 6.0, < 7.0 |

## Providers

| Name | Version |
| ---- | ------- |
| aws | >= 6.0, < 7.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_dynamodb_table.checks](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/dynamodb_table) | resource |
| [aws_kms_alias.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_alias) | resource |
| [aws_kms_key.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_key) | resource |
| [aws_s3_bucket.archive](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket) | resource |
| [aws_s3_bucket_lifecycle_configuration.archive](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_lifecycle_configuration) | resource |
| [aws_s3_bucket_ownership_controls.archive](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_ownership_controls) | resource |
| [aws_s3_bucket_policy.archive](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_policy) | resource |
| [aws_s3_bucket_public_access_block.archive](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block) | resource |
| [aws_s3_bucket_server_side_encryption_configuration.archive](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration) | resource |
| [aws_s3_bucket_versioning.archive](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_versioning) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_iam_policy_document.archive_tls](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.kms](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_partition.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| name | Name prefix for every resource. | `string` | n/a | yes |
| archive\_expiration\_days | Days before current S3 objects expire. | `number` | `365` | no |
| archive\_transition\_days | Days before current S3 objects move to STANDARD\_IA. | `number` | `30` | no |
| deny\_insecure\_transport | Attach a bucket policy denying non-TLS requests. Only disable against an HTTP-only emulator. | `bool` | `true` | no |
| dynamodb\_billing\_mode | PAY\_PER\_REQUEST (default) or PROVISIONED. | `string` | `"PAY_PER_REQUEST"` | no |
| dynamodb\_read\_capacity | Read capacity units when billing mode is PROVISIONED. | `number` | `5` | no |
| dynamodb\_write\_capacity | Write capacity units when billing mode is PROVISIONED. | `number` | `5` | no |
| force\_destroy | Allow terraform destroy to delete a non-empty bucket (dev/test only). | `bool` | `false` | no |
| noncurrent\_version\_expiration\_days | Days to keep non-current S3 object versions. | `number` | `30` | no |
| point\_in\_time\_recovery | Enable DynamoDB point-in-time recovery. | `bool` | `true` | no |
| tags | Tags added to every resource. | `map(string)` | `{}` | no |
| ttl\_days | Days a check result stays in DynamoDB before TTL deletes it. | `number` | `30` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| bucket\_arn | Archive S3 bucket ARN. |
| bucket\_name | Archive S3 bucket name. |
| kms\_key\_arn | Customer-managed KMS key for the stack. |
| table\_arn | DynamoDB table ARN. |
| table\_name | DynamoDB table holding check results. |
| ttl\_days | Retention used for the TTL attribute (the checker writes expires\_at). |
<!-- END_TF_DOCS -->
