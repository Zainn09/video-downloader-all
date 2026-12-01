from __future__ import annotations

from fastapi.testclient import TestClient

from app.http_client import FetchedJson, RedirectResult
from app.main import create_app
from tests.conftest import (
    INSTAGRAM_OEMBED,
    TIKTOK_OEMBED,
    YOUTUBE_DATA_API,
    YOUTUBE_OEMBED,
    FakeFetcher,
    make_settings,
)

VIDEO_URL = "https://www.youtube.com/watch?v=dQw4w9WgXcQ"
SHORT_URL = "https://www.youtube.com/shorts/dQw4w9WgXcQ"
REEL_URL = "https://www.instagram.com/reel/CxyzAbCdEfG/"


def _client(fetcher: FakeFetcher, **settings_overrides) -> TestClient:
    return TestClient(create_app(settings=make_settings(**settings_overrides), fetcher=fetcher))


def test_invalid_url_is_reported_without_error() -> None:
    with _client(FakeFetcher()) as client:
        response = client.post("/api/v1/detect", json={"url": "not a link at all"})
    assert response.status_code == 200
    body = response.json()
    assert body["valid"] is False
    assert body["availability"]["state"] == "invalid_url"
    assert body["content"]["confidence"] == "unknown"


def test_unsupported_platform() -> None:
    with _client(FakeFetcher()) as client:
        response = client.post("/api/v1/detect", json={"url": "https://vimeo.com/12345"})
    body = response.json()
    assert body["valid"] is True
    assert body["supported_platform"] is False
    assert body["platform"] == "unsupported"
    assert body["availability"]["state"] == "unsupported_platform"


def test_extracts_url_from_shared_text() -> None:
    fetcher = FakeFetcher({"https://www.youtube.com/oembed": FetchedJson(ok=True, data=YOUTUBE_OEMBED, status_code=200)})
    with _client(fetcher) as client:
        response = client.post(
            "/api/v1/detect",
            json={"url": "Watch this! https://youtu.be/dQw4w9WgXcQ?si=tracking via YouTube"},
        )
    body = response.json()
    assert body["valid"] is True
    assert body["normalized_url"] == VIDEO_URL


def test_youtube_oembed_classification_and_metadata() -> None:
    fetcher = FakeFetcher({"https://www.youtube.com/oembed": FetchedJson(ok=True, data=YOUTUBE_OEMBED, status_code=200)})
    with _client(fetcher) as client:
        response = client.post("/api/v1/detect", json={"url": VIDEO_URL})
    body = response.json()
    assert body["platform"] == "youtube"
    assert body["valid"] is True
    assert body["content"]["content_type"] == "video"
    assert body["content"]["confidence"] == "inferred"
    assert body["metadata"]["title"] == "A permitted YouTube preview"
    assert body["metadata"]["provider_name"] == "YouTube"
    assert body["saving"]["file_download_supported"] is False
    assert body["saving"]["method"] == "open_external"
    assert body["saving"]["official_open_url"] == VIDEO_URL
    assert body["availability"]["state"] == "available"
    assert body["warnings"]


def test_youtube_shorts_are_inferred_not_verified() -> None:
    fetcher = FakeFetcher({"https://www.youtube.com/oembed": FetchedJson(ok=True, data=YOUTUBE_OEMBED, status_code=200)})
    with _client(fetcher) as client:
        response = client.post("/api/v1/detect", json={"url": SHORT_URL})
    body = response.json()
    assert body["content"]["content_type"] == "short"
    assert body["content"]["confidence"] == "inferred"
    assert body["content"]["url_hint"]["slug"] == "short"


def test_youtube_data_api_verifies_video() -> None:
    fetcher = FakeFetcher({"https://www.googleapis.com/youtube/v3/videos": FetchedJson(ok=True, data=YOUTUBE_DATA_API, status_code=200)})
    with _client(fetcher, youtube_api_key="test-key") as client:
        response = client.post("/api/v1/detect", json={"url": VIDEO_URL})
    body = response.json()
    assert body["content"]["content_type"] == "video"
    assert body["content"]["confidence"] == "verified"
    assert body["metadata"]["duration_seconds"] == 253
    assert body["metadata"]["author"] == "Trioload Channel"
    assert body["availability"]["state"] == "available"


def test_youtube_private_video_is_explained() -> None:
    fetcher = FakeFetcher(
        {"https://www.youtube.com/oembed": FetchedJson(ok=False, status_code=404, error="Not found")}
    )
    with _client(fetcher) as client:
        response = client.post("/api/v1/detect", json={"url": VIDEO_URL})
    body = response.json()
    assert body["metadata"] is None
    assert body["content"]["content_type"] == "unknown"
    assert body["availability"]["state"] == "unsupported_content"
    assert body["valid"] is True


def test_instagram_requires_configuration_and_does_not_guess() -> None:
    with _client(FakeFetcher()) as client:
        response = client.post("/api/v1/detect", json={"url": REEL_URL})
    body = response.json()
    assert body["platform"] == "instagram"
    assert body["content"]["content_type"] == "unknown"
    assert body["content"]["confidence"] == "unknown"
    assert body["content"]["url_hint"]["slug"] == "reel"
    assert body["availability"]["state"] == "adapter_not_configured"
    assert body["adapter"]["configured"] is False
    assert body["saving"]["file_download_supported"] is False
    assert body["saving"]["method"] == "open_external"


def test_instagram_graph_oembed_metadata_stays_unclassified() -> None:
    fetcher = FakeFetcher(
        {"https://graph.facebook.com/v21.0/instagram_oembed": FetchedJson(ok=True, data=INSTAGRAM_OEMBED, status_code=200)}
    )
    with _client(fetcher, instagram_access_token="token") as client:
        response = client.post("/api/v1/detect", json={"url": REEL_URL})
    body = response.json()
    assert body["availability"]["state"] == "available"
    assert body["metadata"]["title"] == "An Instagram reel"
    assert body["content"]["content_type"] == "unknown"
    assert body["content"]["url_hint"]["slug"] == "reel"


def test_instagram_profile_link_is_not_media() -> None:
    with _client(FakeFetcher()) as client:
        response = client.post("/api/v1/detect", json={"url": "https://www.instagram.com/trioload/"})
    body = response.json()
    assert body["platform"] == "instagram"
    assert body["valid"] is True
    assert body["content"]["content_type"] == "unknown"
    assert body["availability"]["state"] == "unsupported_content"


def test_instagram_story_link_hint() -> None:
    with _client(FakeFetcher()) as client:
        response = client.post("/api/v1/detect", json={"url": "https://www.instagram.com/stories/trioload/1234567890/"})
    body = response.json()
    assert body["content"]["url_hint"]["slug"] == "story"
    assert body["content"]["confidence"] == "unknown"


def test_tiktok_video_metadata() -> None:
    fetcher = FakeFetcher({"https://www.tiktok.com/oembed": FetchedJson(ok=True, data=TIKTOK_OEMBED, status_code=200)})
    with _client(fetcher) as client:
        response = client.post("/api/v1/detect", json={"url": "https://www.tiktok.com/@trioload/video/1234567890123456789"})
    body = response.json()
    assert body["platform"] == "tiktok"
    assert body["content"]["content_type"] == "video"
    assert body["content"]["confidence"] == "inferred"
    assert body["metadata"]["author"] == "trioload"
    assert body["saving"]["method"] == "open_external"


def test_tiktok_photo_slideshow() -> None:
    fetcher = FakeFetcher({"https://www.tiktok.com/oembed": FetchedJson(ok=True, data=TIKTOK_OEMBED, status_code=200)})
    with _client(fetcher) as client:
        response = client.post("/api/v1/detect", json={"url": "https://www.tiktok.com/@trioload/photo/1234567890123456789"})
    body = response.json()
    assert body["content"]["content_type"] == "slideshow"
    assert body["content"]["confidence"] == "inferred"
    assert body["content"]["url_hint"]["slug"] == "photo"


def test_tiktok_short_link_is_resolved() -> None:
    resolved = "https://www.tiktok.com/@trioload/video/1234567890123456789"
    fetcher = FakeFetcher(
        {"https://www.tiktok.com/oembed": FetchedJson(ok=True, data=TIKTOK_OEMBED, status_code=200)},
        {"https://vm.tiktok.com/ZMabc123/": RedirectResult(ok=True, final_url=resolved, status_code=200)},
    )
    with _client(fetcher) as client:
        response = client.post("/api/v1/detect", json={"url": "https://vm.tiktok.com/ZMabc123/"})
    body = response.json()
    assert body["content"]["content_type"] == "video"
    assert body["normalized_url"] == resolved
    assert any("Short link resolved" in warning for warning in body["warnings"])


def test_tiktok_unresolved_short_link_is_unknown() -> None:
    fetcher = FakeFetcher(
        {},
        {"https://vm.tiktok.com/ZMabc123/": RedirectResult(ok=False, final_url="", error="Timed out")},
    )
    with _client(fetcher) as client:
        response = client.post("/api/v1/detect", json={"url": "https://vm.tiktok.com/ZMabc123/"})
    body = response.json()
    assert body["content"]["content_type"] == "unknown"
    assert body["availability"]["state"] == "upstream_error"


def test_tiktok_metadata_can_be_disabled() -> None:
    with _client(FakeFetcher(), tiktok_oembed_enabled=False) as client:
        response = client.post("/api/v1/detect", json={"url": "https://www.tiktok.com/@trioload/video/1234567890123456789"})
    body = response.json()
    assert body["availability"]["state"] == "adapter_not_configured"
    assert body["adapter"]["configured"] is False


def test_metadata_endpoint_mode() -> None:
    fetcher = FakeFetcher({"https://www.youtube.com/oembed": FetchedJson(ok=True, data=YOUTUBE_OEMBED, status_code=200)})
    with _client(fetcher) as client:
        response = client.post("/api/v1/metadata", json={"url": VIDEO_URL})
    assert response.status_code == 200
    assert response.json()["mode"] == "metadata"


def test_adapter_failure_is_contained(monkeypatch) -> None:
    # A fetcher that raises must not produce a 500 for a valid link.
    class ExplodingFetcher(FakeFetcher):
        async def get_json(self, *args, **kwargs):
            raise RuntimeError("boom")

    fetcher = ExplodingFetcher()
    with _client(fetcher) as client:
        response = client.post("/api/v1/detect", json={"url": VIDEO_URL})
    assert response.status_code == 200
    body = response.json()
    assert body["availability"]["state"] == "upstream_error"
    assert body["content"]["confidence"] == "unknown"


def test_save_youtube_returns_official_action() -> None:
    with _client(FakeFetcher()) as client:
        response = client.post("/api/v1/save", json={"url": VIDEO_URL})
    body = response.json()
    assert response.status_code == 200
    assert body["status"] == "action_required"
    assert body["action"]["type"] == "open_external"
    assert body["action"]["url"] == VIDEO_URL
    assert body["saving"]["file_download_supported"] is False


def test_save_unsupported_link() -> None:
    with _client(FakeFetcher()) as client:
        response = client.post("/api/v1/save", json={"url": "https://example.com/file.mp4"})
    body = response.json()
    assert body["status"] == "not_supported"
    assert body["platform"] == "unsupported"


def test_save_invalid_link() -> None:
    with _client(FakeFetcher()) as client:
        response = client.post("/api/v1/save", json={"url": "hello"})
    assert response.status_code == 200
    assert response.json()["status"] == "not_supported"
