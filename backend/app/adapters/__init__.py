"""Platform adapters."""

from app.adapters.base import PlatformAdapter
from app.adapters.instagram import InstagramAdapter
from app.adapters.registry import AdapterRegistry
from app.adapters.tiktok import TikTokAdapter
from app.adapters.youtube import YouTubeAdapter

__all__ = [
    "AdapterRegistry",
    "InstagramAdapter",
    "PlatformAdapter",
    "TikTokAdapter",
    "YouTubeAdapter",
]
