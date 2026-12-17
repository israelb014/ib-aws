# ib-aws — serverless uptime monitor on AWS, tested without an AWS account

[![ci](https://github.com/israelb014/ib-aws/actions/workflows/ci.yml/badge.svg)](https://github.com/israelb014/ib-aws/actions/workflows/ci.yml)
[![e2e](https://github.com/israelb014/ib-aws/actions/workflows/e2e.yml/badge.svg)](https://github.com/israelb014/ib-aws/actions/workflows/e2e.yml)
[![docs](https://github.com/israelb014/ib-aws/actions/workflows/docs.yml/badge.svg)](https://github.com/israelb014/ib-aws/actions/workflows/docs.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

**Terraform modules that deploy a serverless uptime monitor to AWS — EventBridge → Lambda → DynamoDB → HTTP API — with every change linted, security-scanned, unit-tested and applied end to end against an AWS emulator in CI.**

Every 5 minutes a Python 3.12 Lambda probes the configured sites and writes the results to DynamoDB with a 30-day TTL; a second Lambda behind API Gateway serves `GET /status` and `GET /history/{target}`. Remote state lives in S3 with DynamoDB locking, created by a bootstrap stack. Monitored by default:

- https://ib-fix.com
- https://israelb014.github.io/ibgames
- https://israelb014.github.io/lobby-screen

## Architecture

```mermaid
flowchart LR
  eb["EventBridge<br/>rate(5 minutes)"] -->|async, 2 retries| chk["checker Lambda<br/>Python 3.12"]
  eb -.->|delivery failure| dlq[("SQS DLQ<br/>KMS")]
  chk -.->|failed async invoke| dlq
  ssm[("SSM Parameter Store<br/>targets JSON, SecureString")] --> chk
  chk -->|HTTPS GET| sites["ib-fix.com<br/>ibgames<br/>lobby-screen"]
  chk -->|PutItem / BatchWrite| ddb[("DynamoDB<br/>pk target_id · sk timestamp<br/>TTL 30 days · SSE-KMS")]
  user(("client")) -->|GET /status<br/>GET /history/{target}| apigw["API Gateway<br/>HTTP API, throttled"]
  apigw --> api["api Lambda<br/>read-only"]
  api -->|Query| ddb
  api --> ssm
  subgraph vpc["VPC · 2 AZs"]
    pub["2 public subnets + IGW"]
    priv["2 private subnets<br/>(NAT optional, off by default)"]
  end
  chk -.->|only when NAT enabled| priv
  kms{{"KMS CMK<br/>(rotation on)"}} -.-> ddb & dlq & ssm & logs[("CloudWatch Logs<br/>retention set")]
  s3[("S3 archive<br/>versioned · KMS · private · lifecycle")]
  subgraph state["bootstrap/"]
    tfstate[("S3 state bucket")]
    lock[("DynamoDB lock table")]
  end
```

```
bootstrap/            S3 state bucket + DynamoDB lock table (apply once)
modules/network       VPC, 2 public + 2 private subnets in 2 AZs, IGW, SGs, NAT behind a variable, flow logs
modules/storage       KMS key, DynamoDB results table (TTL), S3 archive bucket
modules/checker       checker Lambda, SSM targets, EventBridge schedule, SQS DLQ, least-privilege IAM, logs
modules/api           HTTP API Gateway + read-only Lambda: GET /status, GET /history/{target}
envs/dev, envs/prod   the same modules with different sizes (see terraform.tfvars)
lambdas/              Python handlers;   tests/  pytest + moto (100% coverage)
scripts/e2e_check.py  end-to-end assertions used by CI
```

## What this demonstrates

- **Modular Terraform**: four reusable modules with validated inputs, documented outputs (terraform-docs, checked in CI), two environments with different sizing, and an S3 + DynamoDB remote-state backend created by its own bootstrap stack.
- **Testing infrastructure code at three levels**: `terraform test` per module with a mocked AWS provider; pytest + moto for both Lambdas (100% coverage, gate at 80%); and a full end-to-end run in CI — bootstrap → `apply` dev with remote state in the emulator → invoke the checker → assert DynamoDB items and TTL → call both API routes → `destroy`.
- **Security by default**: customer-managed KMS on DynamoDB, S3, SQS, SSM and CloudWatch Logs; S3 public access blocked and TLS-only; per-function IAM with one table / one parameter / one queue / one log group (asserted in `terraform test`); DLQ for every failure path; checkov and trivy in CI.
- **Cost awareness**: NAT gateway off by default (the checker runs outside the VPC unless you enable it), on-demand DynamoDB, TTL expiry, reserved concurrency and API throttling as cost caps; priced estimate below.
- **CI hygiene**: pinned action SHAs, concurrency groups, provider and plugin caching, Dependabot for actions, pip and Terraform; only `GITHUB_TOKEN` is used — no cloud credentials anywhere.

## CI

| Workflow | What it runs |
|---|---|
| [ci.yml](.github/workflows/ci.yml) | `terraform fmt`, `validate` (every root and module), tflint with the AWS ruleset, `terraform test` (every module), checkov, trivy config (fails on HIGH/CRITICAL), ruff, pytest with coverage |
| [e2e.yml](.github/workflows/e2e.yml) | push + weekly: moto_server, bootstrap → dev apply → invoke → assert → API → destroy; plus a LocalStack Community probe |
| [docs.yml](.github/workflows/docs.yml) | regenerates module docs with terraform-docs and fails if anything changed |
| [release.yml](.github/workflows/release.yml) | on tag \`v*\`: GitHub Release with notes from [CHANGELOG.md](CHANGELOG.md) and a source tarball |

## Emulator choice: moto_server (LocalStack Community needs a token now)

The brief was "LocalStack Community if it works without an auth token, otherwise moto_server".
`e2e.yml` starts `localstack/localstack:latest` **without** `LOCALSTACK_AUTH_TOKEN` on every run and records the result in the job summary (job *probe LocalStack Community*).

Result on 2026-12-17 (LocalStack 2026.12.0, `localstack/localstack:latest`): the container exits immediately with code 55:

```
License activation failed! 🔑❌
Reason: No credentials were found in the environment. Please set the LOCALSTACK_AUTH_TOKEN variable to a valid auth token.
```

Getting a token means creating a LocalStack account, and this repo must run on `GITHUB_TOKEN` alone.

So the end-to-end test runs on **[moto](https://github.com/getmoto/moto) in server mode** (`moto_server`), which needs no account or token. Lambdas really execute: moto runs each invocation in a Docker container (`ghcr.io/shogo82148/lambda-python:3.12`) and injects `AWS_ENDPOINT_URL`, so the handlers talk to the emulated DynamoDB and SSM and make real HTTPS requests to the monitored sites.

What the emulator does **not** cover, and how it is handled:

| Gap in moto_server | Handling |
|---|---|
| HTTP API Gateway does not proxy requests to Lambda | e2e checks both routes exist via the API Gateway v2 API, then invokes the API Lambda with API Gateway v2 events for each route (real HTTP is used automatically when the endpoint answers, e.g. on AWS) |
| EventBridge schedules never fire | e2e invokes the checker directly; the rule, target, retry policy and DLQ are asserted in `terraform test` |
| IAM policies are stored, not enforced | least privilege is asserted in `terraform test` on the rendered policy JSON |
| KMS encryption is simulated; TTL deletion does not run | e2e asserts `expires_at` = now + 30 days on every item |
| Plain HTTP endpoint | the TLS-only S3 bucket policies are switched off when `aws_endpoint` is set (otherwise they would deny Terraform itself) |
| Re-plan after apply shows small drifts (tags_all on S3, Lambda) | emulator artefact; not asserted |

## Deploy to real AWS

You need an AWS account, credentials for an admin-capable role, and Terraform ≥ 1.9.

```bash
# 1. remote state (once per account)
cd bootstrap && terraform init && terraform apply
#    flip prevent_destroy to true in bootstrap/main.tf afterwards, and keep bootstrap/terraform.tfstate safe

# 2. point the env at it
cd ../envs/prod
cp backend.hcl.example backend.hcl        # fill in state_bucket / lock_table from step 1
terraform init -backend-config=backend.hcl

# 3. deploy
terraform plan -out=tfplan && terraform apply tfplan
curl "$(terraform output -raw api_endpoint)/status"
```

Change the monitored sites with the `targets` variable (see [docs/RUNBOOK.md](docs/RUNBOOK.md#add-a-target)).

### Estimated monthly cost (eu-central-1, prod sizing, no NAT)

Unit prices from the AWS pricing pages / AWS Price List API for EU (Frankfurt), December 2026. Assumes 3 targets every 5 minutes (8,640 checker runs, 25,920 DynamoDB writes a month) and 100,000 API requests a month. Free tier **not** applied.

| Item | Usage / month | Unit price | Cost |
|---|---|---|---|
| KMS customer-managed key (stack) | 1 key | $1.00 per key (+$1 per rotated version, capped after the 2nd rotation) | $1.00 |
| KMS requests | ~20,000 (SSM SecureString + cold starts) | $0.03 per 10,000 | $0.06 |
| Lambda requests | 108,640 | $0.20 per million | $0.02 |
| Lambda compute | checker 8,640 × ~1.5 s × 0.25 GB + api 100,000 × ~50 ms × 0.25 GB ≈ 4,500 GB-s | $0.0000166667 per GB-s | $0.08 |
| API Gateway HTTP API | 100,000 requests | $1.20 per million | $0.12 |
| DynamoDB writes | 25,920 WRU | $0.7625 per million WRU | $0.02 |
| DynamoDB reads | ~150,000 RRU | $0.1525 per million RRU | $0.02 |
| DynamoDB storage + PITR | ~10 MB (30-day TTL) | $0.306 / $0.2448 per GB-month | < $0.01 |
| CloudWatch Logs ingestion | ~0.1 GB (function, access and REJECT flow logs) | $0.63 per GB | $0.06 |
| SQS, SSM (standard parameter), S3 archive | negligible | | < $0.05 |
| **Total, prod** | | | **≈ $1.45** |
| dev (128 MB, 7-day logs, no PITR) | | | ≈ $1.30 |
| bootstrap (state KMS key, S3, lock table) | once per account | | ≈ $1.05 |
| **Optional NAT gateway** (`enable_nat_gateway = true`) | 730 hours + data | ≈ $0.052 per hour + $0.052 per GB (Amazon VPC pricing) | **+ ≈ $38** |

With the AWS Free Tier, Lambda, API Gateway (first 12 months), DynamoDB storage and KMS requests are free at this volume, leaving essentially the KMS keys: about **$2/month for the whole setup**. The NAT gateway would dominate the bill, which is why it is off by default.

## Develop locally

```bash
python3 -m venv .venv && . .venv/bin/activate && pip install -r requirements-dev.txt
ruff check . && pytest                                   # Lambdas, moto, coverage gate 80%
for m in modules/*; do terraform -chdir=$m init -backend=false && terraform -chdir=$m test; done
tflint --init && tflint --recursive --config "$PWD/.tflint.hcl"
checkov -d . --config-file .checkov.yaml && trivy config --severity HIGH,CRITICAL .
```

Full emulator run (needs Docker for the Lambda containers): follow the steps in [e2e.yml](.github/workflows/e2e.yml).

## Security scanning decisions

trivy fails the build on HIGH/CRITICAL; the two remaining LOW findings are S3 access logging. Open-source checkov has no severity data without a Prisma Cloud key, so **every** checkov check is enforced except the documented skips in [.checkov.yaml](.checkov.yaml) (cost/scope decisions such as 1-year log retention and S3 cross-region replication) and a few inline `#checkov:skip` comments that explain themselves (e.g. the public read-only status API).

## Related projects

- [ib-status](https://github.com/israelb014/ib-status) — the same uptime monitor as containers (FastAPI, Postgres, Helm, Terraform on Kubernetes)
- [ib-gitops](https://github.com/israelb014/ib-gitops) — Argo CD GitOps platform for ib-status
- [ib-ansible](https://github.com/israelb014/ib-ansible) — Ansible collection for a hardened, monitored, backed-up Linux baseline

## License

[MIT](LICENSE)
