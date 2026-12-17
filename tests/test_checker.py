import io
import json
import urllib.error
from datetime import UTC, datetime

import pytest
from conftest import PARAM, TARGETS, load

checker = load("checker")


class FakeResp:
    def __init__(self, status):
        self.status = status

    def __enter__(self):
        return self

    def __exit__(self, *a):
        return False


def fake_urlopen(mapping):
    def _open(req, timeout):
        outcome = mapping[req.full_url]
        if isinstance(outcome, Exception):
            raise outcome
        return FakeResp(outcome)

    return _open


def test_probe_up(monkeypatch):
    monkeypatch.setattr(checker.urllib.request, "urlopen", fake_urlopen({"https://a": 200}))
    r = checker.probe("https://a", 1)
    assert r["up"] is True and r["status_code"] == 200 and r["error"] == "" and r["latency_ms"] >= 0


def test_probe_redirect_counts_as_up(monkeypatch):
    monkeypatch.setattr(checker.urllib.request, "urlopen", fake_urlopen({"https://a": 301}))
    assert checker.probe("https://a", 1)["up"] is True


def test_probe_http_error(monkeypatch):
    err = urllib.error.HTTPError("https://a", 503, "down", {}, io.BytesIO())
    monkeypatch.setattr(checker.urllib.request, "urlopen", fake_urlopen({"https://a": err}))
    r = checker.probe("https://a", 1)
    assert r == {"up": False, "status_code": 503, "latency_ms": r["latency_ms"], "error": "HTTP 503"}


def test_probe_network_error(monkeypatch):
    monkeypatch.setattr(checker.urllib.request, "urlopen", fake_urlopen({"https://a": TimeoutError("timed out")}))
    r = checker.probe("https://a", 1)
    assert r["up"] is False and r["status_code"] == 0 and r["error"] == "TimeoutError: timed out"


@pytest.mark.parametrize(
    "value",
    ['{"id": "x"}', '[{"id": "x", "url": "ftp://x"}]', '[{"url": "https://x"}]', '["https://x"]'],
)
def test_load_targets_rejects_bad_config(aws, value):
    ssm, _ = aws
    ssm.put_parameter(Name=PARAM, Type="SecureString", Value=value, Overwrite=True)
    with pytest.raises(ValueError):
        checker.load_targets(ssm, PARAM)


def test_build_item_ttl_30_days():
    now = datetime(2026, 12, 17, 10, 0, tzinfo=UTC)
    item = checker.build_item(TARGETS[0], {"up": True, "status_code": 200, "latency_ms": 12, "error": ""}, now, 30)
    assert item["timestamp"] == "2026-12-17T10:00:00.000000Z"
    assert item["expires_at"] - int(now.timestamp()) == 30 * 86400
    assert "error" not in item


def test_handler_writes_one_item_per_target(aws, monkeypatch):
    _, table = aws
    monkeypatch.setattr(
        checker.urllib.request,
        "urlopen",
        fake_urlopen({TARGETS[0]["url"]: 200, TARGETS[1]["url"]: ConnectionRefusedError("refused")}),
    )
    summary = checker.handler({"source": "aws.events"}, None)
    assert summary["checked"] == 2 and summary["up"] == 1
    items = {i["target_id"]: i for i in table.scan()["Items"]}
    assert set(items) == {"ib-fix", "ibgames"}
    assert items["ib-fix"]["up"] is True and int(items["ib-fix"]["status_code"]) == 200
    assert items["ibgames"]["up"] is False and "refused" in items["ibgames"]["error"]


def test_run_empty_target_list(aws):
    ssm, table = aws
    ssm.put_parameter(Name=PARAM, Type="SecureString", Value=json.dumps([]), Overwrite=True)
    assert checker.run(ssm, table, PARAM, 1, 30) == {"checked": 0, "up": 0, "timestamp": None}
