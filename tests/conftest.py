import importlib.util
import json
import os
import sys
from pathlib import Path

import boto3
import pytest
from moto import mock_aws

ROOT = Path(__file__).resolve().parents[1]
PARAM = "/ib-aws/test/targets"
TABLE = "ib-aws-test-checks"
TARGETS = [
    {"id": "ib-fix", "url": "https://ib-fix.com"},
    {"id": "ibgames", "url": "https://israelb014.github.io/ibgames"},
]


def load(name: str):
    """Import lambdas/<name>/handler.py under a unique module name."""
    spec = importlib.util.spec_from_file_location(f"{name}_handler", ROOT / "lambdas" / name / "handler.py")
    mod = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = mod
    spec.loader.exec_module(mod)
    return mod


@pytest.fixture(autouse=True)
def aws_env(monkeypatch):
    for k, v in {
        "AWS_ACCESS_KEY_ID": "testing",
        "AWS_SECRET_ACCESS_KEY": "testing",
        "AWS_DEFAULT_REGION": "eu-central-1",
        "TABLE_NAME": TABLE,
        "TARGETS_PARAMETER": PARAM,
    }.items():
        monkeypatch.setenv(k, v)
    monkeypatch.delenv("AWS_ENDPOINT_URL", raising=False)
    monkeypatch.delenv("AWS_PROFILE", raising=False)


@pytest.fixture
def aws():
    with mock_aws():
        ssm = boto3.client("ssm", region_name=os.environ["AWS_DEFAULT_REGION"])
        ssm.put_parameter(Name=PARAM, Type="SecureString", Value=json.dumps(TARGETS))
        ddb = boto3.resource("dynamodb", region_name=os.environ["AWS_DEFAULT_REGION"])
        table = ddb.create_table(
            TableName=TABLE,
            KeySchema=[{"AttributeName": "target_id", "KeyType": "HASH"}, {"AttributeName": "timestamp", "KeyType": "RANGE"}],
            AttributeDefinitions=[
                {"AttributeName": "target_id", "AttributeType": "S"},
                {"AttributeName": "timestamp", "AttributeType": "S"},
            ],
            BillingMode="PAY_PER_REQUEST",
        )
        yield ssm, table
