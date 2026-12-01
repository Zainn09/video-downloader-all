"""Application configuration.

Configuration is intentionally environment driven so the API can run with no
secrets at all. Every platform integration degrades gracefully when its
credentials are absent.
"""

from __future__ import annotations

import os
from dataclasses import dataclass, field
from pathlib import Path

try:  # pragma: no cover - convenience only
    from dotenv import load_dotenv

    load_dotenv(Path(__file__).resolve().parent.parent / ".env")
except Exception:  # pragma: no cover - python-dotenv is optional at runtime
    pass


def _as_bool(value: str | None, default: bool) -> bool:
    if value is None:
        return default
    return value.strip().lower() in {"1", "true", "yes", "on"}


@dataclass(frozen=True, slots=True)
class Settings:
    app_name: str = "Trioload API"
    version: str = "1.0.0"
    environment: str = "development"
    log_level: str = "INFO"
    cors_origins: tuple[str, ...] = ("*",)
    http_timeout: float = 8.0
    youtube_api_key: str | None = None
    instagram_access_token: str | None = None
    instagram_graph_version: str = "v21.0"
    tiktok_oembed_enabled: bool = True
    max_url_length: int = 2048
    cache_ttl_seconds: int = 300
    cache_max_entries: int = 256
    extra: dict[str, str] = field(default_factory=dict)

    @property
    def is_production(self) -> bool:
        return self.environment.lower() in {"production", "prod"}

    @classmethod
    def from_env(cls) -> "Settings":
        origins_raw = os.getenv("TRIOLOAD_CORS_ORIGINS", "*")
        origins = tuple(part.strip() for part in origins_raw.split(",") if part.strip())
        return cls(
            app_name=os.getenv("TRIOLOAD_APP_NAME", "Trioload API"),
            version=os.getenv("TRIOLOAD_VERSION", "1.0.0"),
            environment=os.getenv("TRIOLOAD_ENV", "development"),
            log_level=os.getenv("TRIOLOAD_LOG_LEVEL", "INFO").upper(),
            cors_origins=origins or ("*",),
            http_timeout=float(os.getenv("TRIOLOAD_HTTP_TIMEOUT", "8.0")),
            youtube_api_key=os.getenv("YOUTUBE_API_KEY") or None,
            instagram_access_token=os.getenv("INSTAGRAM_ACCESS_TOKEN") or None,
            instagram_graph_version=os.getenv("INSTAGRAM_GRAPH_VERSION", "v21.0"),
            tiktok_oembed_enabled=_as_bool(os.getenv("TIKTOK_OEMBED_ENABLED"), True),
            max_url_length=int(os.getenv("TRIOLOAD_MAX_URL_LENGTH", "2048")),
            cache_ttl_seconds=int(os.getenv("TRIOLOAD_CACHE_TTL", "300")),
            cache_max_entries=int(os.getenv("TRIOLOAD_CACHE_MAX_ENTRIES", "256")),
        )
