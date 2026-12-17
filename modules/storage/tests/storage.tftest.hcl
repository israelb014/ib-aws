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
  mock_resource "aws_kms_key" {
    defaults = {
      arn = "arn:aws:kms:eu-central-1:123456789012:key/test"
    }
  }
}

variables {
  name = "test"
  tags = { project = "ib-aws", env = "test", owner = "israel" }
}

run "dynamodb_keys_ttl_encryption" {
  command = apply

  assert {
    condition     = aws_dynamodb_table.checks.hash_key == "target_id" && aws_dynamodb_table.checks.range_key == "timestamp"
    error_message = "Table keys must be target_id / timestamp."
  }

  assert {
    condition     = one(aws_dynamodb_table.checks.ttl).enabled && one(aws_dynamodb_table.checks.ttl).attribute_name == "expires_at"
    error_message = "TTL must be enabled on expires_at."
  }

  assert {
    condition     = one(aws_dynamodb_table.checks.server_side_encryption).enabled
    error_message = "Table must be encrypted with the stack key."
  }

  assert {
    condition     = output.ttl_days == 30
    error_message = "Default retention must be 30 days."
  }
}

run "bucket_is_private_versioned_encrypted_with_lifecycle" {
  command = apply

  assert {
    condition = alltrue([
      aws_s3_bucket_public_access_block.archive.block_public_acls,
      aws_s3_bucket_public_access_block.archive.block_public_policy,
      aws_s3_bucket_public_access_block.archive.ignore_public_acls,
      aws_s3_bucket_public_access_block.archive.restrict_public_buckets,
    ])
    error_message = "All public access must be blocked."
  }

  assert {
    condition     = one(aws_s3_bucket_versioning.archive.versioning_configuration).status == "Enabled"
    error_message = "Versioning must be enabled."
  }

  assert {
    condition     = one(one(aws_s3_bucket_server_side_encryption_configuration.archive.rule).apply_server_side_encryption_by_default).sse_algorithm == "aws:kms"
    error_message = "Bucket must use SSE-KMS."
  }

  assert {
    condition     = one(aws_s3_bucket_lifecycle_configuration.archive.rule[0].noncurrent_version_expiration).noncurrent_days == 30
    error_message = "Non-current versions must expire."
  }

  assert {
    condition     = aws_kms_key.this.enable_key_rotation
    error_message = "KMS key rotation must be on."
  }
}

run "provisioned_mode_and_dev_destroyability" {
  command = plan

  variables {
    dynamodb_billing_mode   = "PROVISIONED"
    dynamodb_read_capacity  = 3
    dynamodb_write_capacity = 2
    force_destroy           = true
  }

  assert {
    condition     = aws_dynamodb_table.checks.read_capacity == 3 && aws_dynamodb_table.checks.write_capacity == 2
    error_message = "Provisioned capacity must be passed through."
  }

  assert {
    condition     = aws_dynamodb_table.checks.deletion_protection_enabled == false && aws_s3_bucket.archive.force_destroy
    error_message = "force_destroy must make dev stacks destroyable."
  }
}

run "rejects_unknown_billing_mode" {
  command = plan

  variables {
    dynamodb_billing_mode = "ON_DEMAND"
  }

  expect_failures = [var.dynamodb_billing_mode]
}
