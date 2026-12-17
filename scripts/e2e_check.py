"""End-to-end assertions against a deployed env (emulator or real AWS).

Reads `terraform output -json` from envs/<env>, then:
  1. invokes the checker Lambda synchronously and checks its summary,
  2. asserts DynamoDB has a fresh item for every configured target,
  3. checks the HTTP API: the two routes exist and both answer correctly.
     - real HTTP when the API endpoint is reachable (AWS, LocalStack),
     - otherwise (moto_server does not proxy HTTP APIs) the API Lambda is
       invoked with an API Gateway v2 event for each route.

Usage: python scripts/e2e_check.py <outputs.json> [--endpoint http://localhost:5000]
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import time
import urllib.request

import boto3
from boto3.dynamodb.conditions import Key


def fail(msg: str) -> None:
    print(f"FAIL: {msg}")
    sys.exit(1)


def http_event(route_key: str, path: str, target: str | None = None, limit: str | None = None) -> dict:
    ev = {
        "version": "2.0",
        "routeKey": route_key,
        "rawPath": path,
        "requestContext": {"http": {"method": "GET", "path": path}},
    }
    if target:
        ev["pathParameters"] = {"target": target}
    if limit:
        ev["queryStringParameters"] = {"limit": limit}
    return ev


def invoke(lam, name: str, payload: dict) -> dict:
    resp = lam.invoke(FunctionName=name, InvocationType="RequestResponse", Payload=json.dumps(payload).encode())
    body = resp["Payload"].read().decode()
    if resp.get("FunctionError"):
        fail(f"{name} raised: {body}")
    return json.loads(body)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("outputs")
    ap.add_argument("--endpoint", default=os.environ.get("AWS_ENDPOINT_URL"))
    ap.add_argument("--region", default=os.environ.get("AWS_DEFAULT_REGION", "eu-central-1"))
    args = ap.parse_args()

    with open(args.outputs) as fh:
        out = {k: v["value"] for k, v in json.load(fh).items()}
    kw = {"region_name": args.region, "endpoint_url": args.endpoint}
    lam = boto3.client("lambda", **kw)
    ssm = boto3.client("ssm", **kw)
    table = boto3.resource("dynamodb", **kw).Table(out["table_name"])
    apigw = boto3.client("apigatewayv2", **kw)

    targets = json.loads(ssm.get_parameter(Name=out["targets_parameter_name"], WithDecryption=True)["Parameter"]["Value"])
    ids = [t["id"] for t in targets]
    print(f"targets: {ids}")
    if not {"ib-fix", "ibgames", "lobby-screen"} <= set(ids):
        fail("expected the three default targets")

    # 1. run the checker
    started = time.strftime("%Y-%m-%dT%H:%M:%S", time.gmtime(time.time() - 5))
    summary = invoke(lam, out["checker_function_name"], {"source": "e2e"})
    print(f"checker summary: {summary}")
    if summary.get("checked") != len(ids):
        fail(f"checker checked {summary.get('checked')} targets, expected {len(ids)}")

    # 2. DynamoDB has a fresh item per target with a 30-day TTL
    for tid in ids:
        items = table.query(KeyConditionExpression=Key("target_id").eq(tid), ScanIndexForward=False, Limit=1)["Items"]
        if not items:
            fail(f"no DynamoDB item for {tid}")
        item = items[0]
        if item["timestamp"] < started:
            fail(f"stale item for {tid}: {item['timestamp']}")
        ttl_days = (int(item["expires_at"]) - time.time()) / 86400
        if not 29 < ttl_days <= 30:
            fail(f"TTL for {tid} is {ttl_days:.1f} days, expected 30")
        print(f"  {tid}: up={item['up']} status={item['status_code']} latency={item['latency_ms']}ms ttl={ttl_days:.1f}d")

    # 3. API
    routes = sorted(r["RouteKey"] for r in apigw.get_routes(ApiId=out["api_id"])["Items"])
    print(f"routes: {routes}")
    if routes != ["GET /history/{target}", "GET /status"]:
        fail(f"unexpected routes {routes}")

    def via_http(path: str) -> tuple[int, dict]:
        with urllib.request.urlopen(out["api_endpoint"].rstrip("/") + path, timeout=15) as r:  # noqa: S310
            return r.status, json.loads(r.read())

    def via_lambda(route_key: str, path: str, **kw) -> tuple[int, dict]:
        resp = invoke(lam, out["api_function_name"], http_event(route_key, path, **kw))
        return resp["statusCode"], json.loads(resp["body"])

    try:
        code, status = via_http("/status")
        mode = "http"
    except Exception as exc:  # noqa: BLE001
        print(f"HTTP endpoint not reachable ({type(exc).__name__}); invoking the API Lambda with API Gateway v2 events")
        code, status = via_lambda("GET /status", "/status")
        mode = "lambda"
    if code != 200 or status["total"] != len(ids):
        fail(f"/status returned {code}: {status}")
    print(f"GET /status [{mode}] -> {status['up']}/{status['total']} up")

    tid = ids[0]
    if mode == "http":
        code, hist = via_http(f"/history/{tid}?limit=5")
    else:
        code, hist = via_lambda("GET /history/{target}", f"/history/{tid}", target=tid, limit="5")
    if code != 200 or not hist["items"] or hist["target_id"] != tid:
        fail(f"/history/{tid} returned {code}: {hist}")
    print(f"GET /history/{tid} [{mode}] -> {len(hist['items'])} items")

    if mode == "lambda":
        code, _ = via_lambda("GET /history/{target}", "/history/nope", target="nope")
        if code != 404:
            fail(f"/history/nope returned {code}, expected 404")

    print("E2E OK")


if __name__ == "__main__":
    main()
