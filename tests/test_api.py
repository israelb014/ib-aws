import json

import pytest
from conftest import load

api = load("api")


def event(route_key, target=None, limit=None, method="GET"):
    ev = {"routeKey": route_key, "requestContext": {"http": {"method": method}}}
    if target is not None:
        ev["pathParameters"] = {"target": target}
    if limit is not None:
        ev["queryStringParameters"] = {"limit": limit}
    return ev


def put(table, tid, ts, up=True):
    table.put_item(Item={"target_id": tid, "timestamp": ts, "up": up, "status_code": 200 if up else 503, "latency_ms": 42, "expires_at": 1})


def call(ev):
    resp = api.handler(ev, None)
    return resp["statusCode"], json.loads(resp["body"])


def test_status_latest_per_target(aws):
    _, table = aws
    put(table, "ib-fix", "2026-12-17T10:00:00Z", up=False)
    put(table, "ib-fix", "2026-12-17T10:05:00Z", up=True)
    code, body = call(event("GET /status"))
    assert code == 200
    by_id = {t["target_id"]: t for t in body["targets"]}
    assert by_id["ib-fix"]["timestamp"] == "2026-12-17T10:05:00Z" and by_id["ib-fix"]["up"] is True
    assert "expires_at" not in by_id["ib-fix"]
    assert by_id["ibgames"]["up"] is None  # never checked yet
    assert body["up"] == 1 and body["total"] == 2


def test_history_newest_first_with_limit(aws):
    _, table = aws
    for m in range(0, 30, 5):
        put(table, "ibgames", f"2026-12-17T10:{m:02d}:00Z")
    code, body = call(event("GET /history/{target}", "ibgames", "3"))
    assert code == 200
    assert [i["timestamp"] for i in body["items"]] == [
        "2026-12-17T10:25:00Z",
        "2026-12-17T10:20:00Z",
        "2026-12-17T10:15:00Z",
    ]
    assert body["items"][0]["latency_ms"] == 42


def test_history_default_limit(aws):
    _, table = aws
    put(table, "ib-fix", "2026-12-17T10:00:00Z")
    code, body = call(event("GET /history/{target}", "ib-fix"))
    assert code == 200 and len(body["items"]) == 1


@pytest.mark.parametrize(
    ("target", "limit", "code"),
    [("Bad/Id", None, 400), ("ib-fix", "x", 400), ("ib-fix", "0", 400), ("ib-fix", "501", 400), ("nope", None, 404)],
)
def test_history_validation(aws, target, limit, code):
    assert call(event("GET /history/{target}", target, limit))[0] == code


def test_unknown_route_and_method(aws):
    assert call(event("GET /nope"))[0] == 404
    assert call(event("GET /status", method="POST"))[0] == 405


def test_decimal_serialisation():
    assert json.loads(api.response(200, {"a": api.Decimal("1.5"), "b": api.Decimal("2")})["body"]) == {"a": 1.5, "b": 2}
    with pytest.raises(TypeError):
        api._json_default(object())
