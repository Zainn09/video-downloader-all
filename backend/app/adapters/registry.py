"""Adapter registry."""

from __future__ import annotations

from app.adapters.base import PlatformAdapter
from app.adapters.instagram import InstagramAdapter
from app.adapters.tiktok import TikTokAdapter
from app.adapters.youtube import YouTubeAdapter
from app.config import Settings
from app.http_client import Fetcher


class AdapterRegistry:
    def __init__(self, settings: Settings, fetcher: Fetcher) -> None:
        self._adapters: tuple[PlatformAdapter, ...] = (
            InstagramAdapter(settings, fetcher),
            YouTubeAdapter(settings, fetcher),
            TikTokAdapter(settings, fetcher),
        )

    @property
    def adapters(self) -> tuple[PlatformAdapter, ...]:
        return self._adapters

    def find(self, host: str) -> PlatformAdapter | None:
        for adapter in self._adapters:
            if adapter.handles(host):
                return adapter
        return None

    def statuses(self):
        return [adapter.status() for adapter in self._adapters]
