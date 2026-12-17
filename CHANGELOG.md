# Changelog

## v1.0.0 — 2026-12-17

First release.

### Infrastructure (Terraform)
- `modules/network`: VPC, 2 public + 2 private subnets across 2 AZs, IGW, locked default SG, Lambda SG (HTTP/HTTPS egress), optional NAT gateway (off by default), REJECT flow logs.
- `modules/storage`: KMS CMK with rotation; DynamoDB results table (`target_id` / `timestamp`, TTL 30 days, SSE-KMS, PITR); private, versioned, KMS-encrypted S3 archive bucket with lifecycle and TLS-only policy.
- `modules/checker`: Python 3.12 Lambda, targets in SSM (SecureString), EventBridge every 5 minutes, retries + SQS DLQ, least-privilege IAM, log group with retention, X-Ray.
- `modules/api`: HTTP API Gateway with `GET /status` and `GET /history/{target}`, read-only Lambda, throttling, access logs.
- `bootstrap/`: S3 state bucket + DynamoDB lock table. `envs/dev` and `envs/prod` with different sizing; tags project/env/owner on everything.

### Tests and CI
- pytest + moto for both Lambdas (100% coverage, gate 80%).
- `terraform test` for every module with a mocked AWS provider.
- e2e on moto_server: bootstrap → apply dev with remote state → invoke checker → assert DynamoDB → API routes → destroy. LocalStack Community probed on every run (requires an auth token since 2026).
- fmt, validate, tflint (AWS ruleset), checkov, trivy config (HIGH/CRITICAL), ruff, terraform-docs drift check.
