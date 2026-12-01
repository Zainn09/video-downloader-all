from __future__ import annotations

from fastapi.testclient import TestClient

from app.main import create_app
from tests.conftest import FakeFetcher, make_settings


def test_health_reports_all_adapters() -> None:
    app = create_app(settings=make_settings(), fetcher=FakeFetcher())
    with TestClient(app) as client:
        response = client.get("/api/v1/health")

    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "ok"
    assert body["service"] == "Trioload API"
    assert body["version"] == "1.0.0"
    assert {adapter["platform"] for adapter in body["adapters"]} == {"instagram", "youtube", "tiktok"}
    instagram = next(a for a in body["adapters"] if a["platform"] == "instagram")
    assert instagram["configured"] is False
    assert response.headers["X-Request-ID"]


def test_root_metadata() -> None:
    app = create_app(settings=make_settings(), fetcher=FakeFetcher())
    with TestClient(app) as client:
        response = client.get("/")
    assert response.status_code == 200
    assert response.json()["tagline"] == "One Link. Smart Detection. Easy Saving."


def test_validation_error_envelope() -> None:
    app = create_app(settings=make_settings(), fetcher=FakeFetcher())
    with TestClient(app) as client:
        response = client.post("/api/v1/detect", json={"url": ""})
    assert response.status_code == 422
    body = response.json()
    assert body["error"]["code"] == "validation_error"
    assert body["error"]["request_id"]


def test_unknown_route_uses_error_envelope() -> None:
    app = create_app(settings=make_settings(), fetcher=FakeFetcher())
    with TestClient(app) as client:
        response = client.get("/api/v1/nope")
    assert response.status_code == 404
    assert response.json()["error"]["code"] == "http_error"
