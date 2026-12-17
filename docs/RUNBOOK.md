# ib-aws runbook

`ENV=prod` below; run Terraform from `envs/$ENV` after
`terraform init -backend-config=backend.hcl`. AWS CLI examples assume the
right profile and `AWS_REGION=eu-central-1`.

---

## Stuck state lock

Symptom: `Error acquiring the state lock` with a Lock ID, from a crashed or cancelled run.

1. Make sure nobody is really running Terraform (CI runs, teammates). The error
   shows `Who`, `Operation` and `Created` — a lock minutes old from an active CI job is not stuck.
2. Look at the lock item:
   ```bash
   aws dynamodb get-item --table-name ib-aws-tflock \
     --key '{"LockID":{"S":"<state-bucket>/ib-aws/prod/terraform.tfstate"}}'
   ```
3. Release it with the ID from the error message:
   ```bash
   terraform force-unlock <LOCK_ID>
   ```
4. Run `terraform plan` before anything else. If the interrupted run was an
   `apply`, the plan shows what it did not finish.
5. If the state itself was corrupted, restore the previous version — the bucket is versioned:
   ```bash
   aws s3api list-object-versions --bucket <state-bucket> --prefix ib-aws/prod/terraform.tfstate
   aws s3api get-object --bucket <state-bucket> --key ib-aws/prod/terraform.tfstate \
     --version-id <good-version> restored.tfstate
   terraform state push restored.tfstate
   ```
   Then clear the stale digest item `<state-bucket>/ib-aws/prod/terraform.tfstate-md5` in the lock table if Terraform complains about a checksum mismatch.

## Lambda rollback

The functions are deployed from `lambdas/*/handler.py` by Terraform, so the
source of truth is git.

**Preferred — roll back in git:**
```bash
git revert <bad-commit>        # or check out the last good handler.py
terraform plan                 # shows only aws_lambda_function source_code_hash changes
terraform apply
```

**Emergency — while a fix is prepared** (Terraform will put the code back on the next apply):
```bash
# Re-deploy the previous zip built from the last good commit:
git show <good-commit>:lambdas/checker/handler.py > /tmp/handler.py
(cd /tmp && zip -j checker.zip handler.py)
aws lambda update-function-code --function-name ib-aws-prod-checker --zip-file fileb:///tmp/checker.zip
```

**Stop the checker entirely** (e.g. it is hammering a site):
```bash
aws events disable-rule --name ib-aws-prod-checker-schedule
# later: aws events enable-rule --name ib-aws-prod-checker-schedule   (or terraform apply)
```

Verify: `aws lambda invoke --function-name ib-aws-prod-checker /dev/stdout` returns `{"checked": N, ...}`.

## Add a target

Targets live in the `targets` variable (stored as JSON in the SSM parameter `/ib-aws-<env>/targets`).

1. Add it in `envs/<env>/terraform.tfvars` — the id must be a lowercase slug:
   ```hcl
   targets = [
     { id = "ib-fix",       url = "https://ib-fix.com" },
     { id = "ibgames",      url = "https://israelb014.github.io/ibgames" },
     { id = "lobby-screen", url = "https://israelb014.github.io/lobby-screen" },
     { id = "new-site",     url = "https://example.org" },
   ]
   ```
2. Open a PR; CI validates the list (invalid ids or non-http(s) URLs fail `terraform validate`).
3. `terraform apply` — only the SSM parameter changes; the next scheduled run picks it up.
4. Verify within 5 minutes: `curl "$(terraform output -raw api_endpoint)/history/new-site?limit=1"`.

To remove a target, delete it from the list; its history expires by TTL within 30 days.

## Investigate DLQ messages

The queue `ib-aws-<env>-checker-dlq` receives:
- EventBridge events that could not be delivered to the function (throttling, permissions), and
- async invocations that still failed after 2 retries (the handler raised, e.g. bad SSM JSON, DynamoDB errors, timeouts).

1. How many?
   ```bash
   URL=$(terraform output -raw dlq_url)
   aws sqs get-queue-attributes --queue-url "$URL" --attribute-names ApproximateNumberOfMessages
   ```
2. Read without deleting (they become visible again after the timeout):
   ```bash
   aws sqs receive-message --queue-url "$URL" --max-number-of-messages 10 \
     --message-attribute-names All --attribute-names All --visibility-timeout 30
   ```
   Lambda async failures carry `ErrorCode` / `ErrorMessage` / `RequestID` message attributes.
3. Find the run in the logs with that request ID:
   ```bash
   aws logs filter-log-events --log-group-name /aws/lambda/ib-aws-prod-checker \
     --filter-pattern '"<RequestID>"'
   ```
4. Fix the cause (bad target JSON → fix `targets`; permissions → `terraform plan` for drift;
   timeouts → raise `timeout`/memory or `check_timeout_seconds`).
5. Messages are only signals (the next run in 5 minutes re-checks everything), so purge once fixed:
   ```bash
   aws sqs purge-queue --queue-url "$URL"
   ```
