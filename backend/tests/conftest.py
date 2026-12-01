"""Shared test utilities: a deterministic in-memory upstream."""

from __future__ import annotations

from typing import Any, Mapping

from app.config import Settings
from app.http_client import FetchedJson, RedirectResult


class FakeFetcher:
    """Maps URL prefixes to canned responses without touching the network."""

    def __init__(
        self,
        responses: Mapping[str, FetchedJson] | None = None,
        redirects: Mapping[str, RedirectResult] | None = None,
    ) -> None:
        self.responses = dict(responses or {})
        self.redirects = dict(redirects or {})
        self.calls: list[tuple[str, dict]] = []

    async def get_json(
        self,
        url: str,
        *,
        params: Mapping[str, str] | None = None,
        headers: Mapping[str, str] | None = None,
    ) -> FetchedJson:
        self.calls.append((url, dict(params or {})))
        for prefix, response in self.responses.items():
            if url.startswith(prefix):
                return response
        return FetchedJson(ok=False, status_code=404, error="No canned response for this URL.")

    async def resolve_redirects(
        self,
        url: str,
        *,
        allowed_domains: tuple[str, ...],
        max_hops: int = 5,
    ) -> RedirectResult:
        self.calls.append((url, {"resolve": True}))
        for prefix, result in self.redirects.items():
            if url.startswith(prefix):
                return result
        return RedirectResult(ok=False, final_url=url, error="No canned redirect.")


def make_settings(**overrides: Any) -> Settings:
    defaults = dict(
        environment="test",
        youtube_api_key=None,
        instagram_access_token=None,
        tiktok_oembed_enabled=True,
        cache_ttl_seconds=0,
    )
    defaults.update(overrides)
    return Settings(**defaults)


YOUTUBE_OEMBED = {
    "title": "A permitted YouTube preview",
    "author_name": "Trioload Channel",
    "author_url": "https://www.youtube.com/@trioload",
    "thumbnail_url": "https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg",
    "provider_name": "YouTube",
    "provider_url": "https://www.youtube.com/",
    "type": "video",
}

YOUTUBE_DATA_API = {
    "items": [
        {
            "snippet": {
                "title": "Official API video",
                "description": "Description",
                "channelTitle": "Trioload Channel",
                "channelId": "UC123",
                "publishedAt": "2024-01-02T03:04:05Z",
                "liveBroadcastContent": "none",
                "thumbnails": {
                    "high": {"url": "https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg"}
                },
            },
            "contentDetails": {"duration": "PT4M13S"},
        }
    ]
}

INSTAGRAM_OEMBED = {
    "title": "An Instagram reel",
    "author_name": "trioload",
    "author_url": "https://www.instagram.com/trioload/",
    "thumbnail_url": "https://scontent.cdninstagram.com/preview.jpg",
    "thumbnail_width": 640,
    "thumbnail_height": 1136,
    "provider_name": "Instagram",
    "provider_url": "https://www.instagram.com/",
}

TIKTOK_OEMBED = {
    "title": "A TikTok post",
    "author_name": "trioload",
    "author_url": "https://www.tiktok.com/@trioload",
    "thumbnail_url": "https://p16-sign.tiktokcdn.com/preview.jpg",
    "thumbnail_width": 720,
    "thumbnail_height": 1280,
    "provider_name": "TikTok",
    "provider_url": "https://www.tiktok.com/",
}
