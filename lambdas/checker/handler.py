"""Uptime checker Lambda.

Triggered by EventBridge every 5 minutes. Reads the target list from SSM
Parameter Store (JSON: [{"id": "...", "url": "https://..."}]), probes each URL
and writes one item per target to DynamoDB (pk target_id, sk timestamp) with a
TTL so history expires after RETENTION_DAYS.
"""

from __future__ import annotations

import json
import logging
import os
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from datetime import UTC, datetime
from decimal import Decimal
from typing import Any

import boto3

LOG = logging.getLogger()
LOG.setLevel(os.environ.get("LOG_LEVEL", "INFO"))

USER_AGENT = "ib-aws-checker/1.0 (+https://github.com/israelb014/ib-aws)"


def load_targets(ssm: Any, name: str) -> list[dict[str, str]]:
    raw = ssm.get_parameter(Name=name, WithDecryption=True)["Parameter"]["Value"]
    targets = json.loads(raw)
    if not isinstance(targets, list):
        raise ValueError(f"{name} must be a JSON list")
    out = []
    for t in targets:
        if not isinstance(t, dict) or not t.get("id") or not str(t.get("url", "")).startswith(("http://", "https://")):
            raise ValueError(f"invalid target entry: {t!r}")
        out.append({"id": str(t["id"]), "url": str(t["url"])})
    return out


def probe(url: str, timeout: float) -> dict[str, Any]:
    """GET the URL; any 2xx/3xx is up. Never raises."""
    start = time.monotonic()
    status = 0
    error = ""
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT}, method="GET")  # noqa: S310 - scheme validated in load_targets
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:  # noqa: S310
            status = resp.status
    except urllib.error.HTTPError as exc:
        status = exc.code
        error = f"HTTP {exc.code}"
    except Exception as exc:  # noqa: BLE001 - a probe must never crash the run
        error = f"{type(exc).__name__}: {exc}"[:500]
    latency_ms = int((time.monotonic() - start) * 1000)
    return {"up": 200 <= status < 400, "status_code": status, "latency_ms": latency_ms, "error": error}


def build_item(target: dict[str, str], result: dict[str, Any], now: datetime, retention_days: int) -> dict[str, Any]:
    epoch = int(now.timestamp())
    item = {
        "target_id": target["id"],
        "timestamp": now.strftime("%Y-%m-%dT%H:%M:%S.%fZ"),
        "url": target["url"],
        "up": result["up"],
        "status_code": result["status_code"],
        "latency_ms": result["latency_ms"],
        "expires_at": epoch + retention_days * 86400,
    }
    if result["error"]:
        item["error"] = result["error"]
    return item


def run(ssm: Any, table: Any, param_name: str, timeout: float, retention_days: int, now: datetime | None = None) -> dict[str, Any]:
    targets = load_targets(ssm, param_name)
    now = now or datetime.now(UTC)
    with ThreadPoolExecutor(max_workers=min(8, max(1, len(targets)))) as pool:
        results = list(pool.map(lambda t: probe(t["url"], timeout), targets))
    items = [build_item(t, r, now, retention_days) for t, r in zip(targets, results, strict=True)]
    with table.batch_writer() as batch:
        for item in items:
            batch.put_item(Item={k: (Decimal(v) if isinstance(v, float) else v) for k, v in item.items()})
    summary = {"checked": len(items), "up": sum(1 for i in items if i["up"]), "timestamp": items[0]["timestamp"] if items else None}
    results = [{k: i[k] for k in ("target_id", "up", "status_code", "latency_ms")} for i in items]
    LOG.info(json.dumps({"event": "check_complete", **summary, "results": results}))
    return summary


def handler(event: dict[str, Any], context: Any) -> dict[str, Any]:  # noqa: ARG001
    ssm = boto3.client("ssm", endpoint_url=os.environ.get("AWS_ENDPOINT_URL") or None)
    table = boto3.resource("dynamodb", endpoint_url=os.environ.get("AWS_ENDPOINT_URL") or None).Table(os.environ["TABLE_NAME"])
    return run(
        ssm,
        table,
        param_name=os.environ["TARGETS_PARAMETER"],
        timeout=float(os.environ.get("CHECK_TIMEOUT_SECONDS", "10")),
        retention_days=int(os.environ.get("RETENTION_DAYS", "30")),
    )
