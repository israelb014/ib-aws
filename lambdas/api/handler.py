"""Read API Lambda behind an API Gateway HTTP API (payload format 2.0).

GET /status            -> latest result for every configured target
GET /history/{target}  -> newest-first results for one target (?limit=1..500, default 50)
"""

from __future__ import annotations

import json
import os
import re
from decimal import Decimal
from typing import Any

import boto3
from boto3.dynamodb.conditions import Key

TARGET_ID_RE = re.compile(r"^[a-z0-9][a-z0-9-]{0,62}$")


def _json_default(value: Any) -> Any:
    if isinstance(value, Decimal):
        return int(value) if value == value.to_integral_value() else float(value)
    raise TypeError(f"not serialisable: {type(value).__name__}")


def response(status: int, body: Any) -> dict[str, Any]:
    return {
        "statusCode": status,
        "headers": {"content-type": "application/json", "cache-control": "no-store"},
        "body": json.dumps(body, default=_json_default),
    }


def target_ids(ssm: Any, name: str) -> list[str]:
    return [t["id"] for t in json.loads(ssm.get_parameter(Name=name, WithDecryption=True)["Parameter"]["Value"])]


def latest(table: Any, target_id: str, limit: int = 1) -> list[dict[str, Any]]:
    resp = table.query(KeyConditionExpression=Key("target_id").eq(target_id), ScanIndexForward=False, Limit=limit)
    return [{k: v for k, v in item.items() if k != "expires_at"} for item in resp.get("Items", [])]


def get_status(ssm: Any, table: Any, param_name: str) -> dict[str, Any]:
    targets = []
    for tid in target_ids(ssm, param_name):
        rows = latest(table, tid)
        targets.append(rows[0] if rows else {"target_id": tid, "up": None})
    known = [t["up"] for t in targets if t["up"] is not None]
    return {"targets": targets, "up": sum(1 for u in known if u), "total": len(targets)}


def route(event: dict[str, Any], ssm: Any, table: Any, param_name: str) -> dict[str, Any]:
    method = event.get("requestContext", {}).get("http", {}).get("method", "GET")
    route_key = event.get("routeKey", "")
    if method != "GET":
        return response(405, {"error": "method not allowed"})
    if route_key == "GET /status":
        return response(200, get_status(ssm, table, param_name))
    if route_key == "GET /history/{target}":
        target = (event.get("pathParameters") or {}).get("target", "")
        if not TARGET_ID_RE.match(target):
            return response(400, {"error": "invalid target id"})
        raw_limit = (event.get("queryStringParameters") or {}).get("limit", "50")
        try:
            limit = int(raw_limit)
        except ValueError:
            return response(400, {"error": "limit must be an integer"})
        if not 1 <= limit <= 500:
            return response(400, {"error": "limit must be between 1 and 500"})
        if target not in target_ids(ssm, param_name):
            return response(404, {"error": f"unknown target {target}"})
        return response(200, {"target_id": target, "items": latest(table, target, limit)})
    return response(404, {"error": "not found"})


def handler(event: dict[str, Any], context: Any) -> dict[str, Any]:  # noqa: ARG001
    endpoint = os.environ.get("AWS_ENDPOINT_URL") or None
    ssm = boto3.client("ssm", endpoint_url=endpoint)
    table = boto3.resource("dynamodb", endpoint_url=endpoint).Table(os.environ["TABLE_NAME"])
    return route(event, ssm, table, os.environ["TARGETS_PARAMETER"])
