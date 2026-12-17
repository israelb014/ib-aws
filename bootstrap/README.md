# bootstrap

One-time stack that creates the remote state backend for `envs/*`: a versioned,
KMS-encrypted, private S3 bucket (TLS-only policy) and a DynamoDB lock table.
Its own state is local. See the main README for the deploy order.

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
| [aws_dynamodb_table.lock](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/dynamodb_table) | resource |
| [aws_kms_key.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_key) | resource |
| [aws_s3_bucket.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket) | resource |
| [aws_s3_bucket_lifecycle_configuration.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_lifecycle_configuration) | resource |
| [aws_s3_bucket_ownership_controls.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_ownership_controls) | resource |
| [aws_s3_bucket_policy.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_policy) | resource |
| [aws_s3_bucket_public_access_block.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block) | resource |
| [aws_s3_bucket_server_side_encryption_configuration.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration) | resource |
| [aws_s3_bucket_versioning.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_versioning) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_iam_policy_document.state_key](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.state_tls](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_partition.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| aws\_endpoint | Custom endpoint for every service (emulator testing). null = real AWS. | `string` | `null` | no |
| deny\_insecure\_transport | Attach a bucket policy denying non-TLS requests. Forced off when aws\_endpoint is set (HTTP emulator). | `bool` | `true` | no |
| force\_destroy | Allow destroying the state bucket while it still holds state versions (CI/emulator only). | `bool` | `false` | no |
| lock\_table\_name | DynamoDB table used for state locking. | `string` | `"ib-aws-tflock"` | no |
| region | AWS region for the state bucket and lock table. | `string` | `"eu-central-1"` | no |
| state\_bucket\_prefix | Prefix of the state bucket name (a random suffix is added). | `string` | `"ib-aws-tfstate-"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| lock\_table | Name of the lock table - put it in envs/*/backend.hcl. |
| region | Region of the backend. |
| state\_bucket | Name of the state bucket - put it in envs/*/backend.hcl. |
<!-- END_TF_DOCS -->
