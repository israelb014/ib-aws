#!/usr/bin/env bash
# Write envs/<env>/backend.emulator.hcl pointing the S3 backend (state + DynamoDB
# lock) at an emulator, using the bucket/table created by bootstrap/.
#   scripts/emulator-backend.sh <env> <endpoint>
set -euo pipefail
env="${1:?env}"; endpoint="${2:?endpoint}"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
bucket="$(terraform -chdir="$root/bootstrap" output -raw state_bucket)"
table="$(terraform -chdir="$root/bootstrap" output -raw lock_table)"
cat > "$root/envs/$env/backend.emulator.hcl" <<HCL
bucket                      = "$bucket"
dynamodb_table              = "$table"
region                      = "eu-central-1"
access_key                  = "test"
secret_key                  = "test"
use_path_style              = true
skip_credentials_validation = true
skip_requesting_account_id  = true
skip_metadata_api_check     = true
skip_s3_checksum            = true
endpoints = {
  s3       = "$endpoint"
  dynamodb = "$endpoint"
}
HCL
echo "wrote envs/$env/backend.emulator.hcl (bucket $bucket, lock table $table)"
