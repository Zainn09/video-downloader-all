"""Pydantic contracts shared by the REST API and the mobile client."""

from __future__ import annotations

from datetime import datetime, timezone
from enum import Enum
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator


class Platform(str, Enum):
    INSTAGRAM = "instagram"
    YOUTUBE = "youtube"
    TIKTOK = "tiktok"
    UNSUPPORTED = "unsupported"


class ContentType(str, Enum):
    VIDEO = "video"
    SHORT = "short"
    REEL = "reel"
    STORY = "story"
    PHOTO_POST = "photo_post"
    CAROUSEL = "carousel"
    VIDEO_POST = "video_post"
    SLIDESHOW = "slideshow"
    UNKNOWN = "unknown"


class Confidence(str, Enum):
    VERIFIED = "verified"
    INFERRED = "inferred"
    UNKNOWN = "unknown"


class AvailabilityState(str, Enum):
    AVAILABLE = "available"
    METADATA_UNAVAILABLE = "metadata_unavailable"
    ADAPTER_NOT_CONFIGURED = "adapter_not_configured"
    UNSUPPORTED_CONTENT = "unsupported_content"
    UPSTREAM_ERROR = "upstream_error"
    INVALID_URL = "invalid_url"
    UNSUPPORTED_PLATFORM = "unsupported_platform"


class SaveMethod(str, Enum):
    NONE = "none"
    DIRECT_FILE = "direct_file"
    OPEN_EXTERNAL = "open_external"


class UrlHint(BaseModel):
    """A structural hint derived only from the URL.

    Hints are deliberately separate from :class:`ContentClassification` so a
    client can never render an unverified guess as a confirmed content type.
    """

    model_config = ConfigDict(extra="forbid")

    slug: str
    label: str
    note: str


class MediaItem(BaseModel):
    model_config = ConfigDict(extra="forbid")

    id: str
    kind: Literal["video", "image", "thumbnail", "audio"]
    label: str
    url: str | None = None
    mime_type: str | None = None
    width: int | None = None
    height: int | None = None
    size_bytes: int | None = None
    downloadable: bool = False
    note: str | None = None


class MediaMetadata(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: str | None = None
    description: str | None = None
    author: str | None = None
    author_url: str | None = None
    thumbnail_url: str | None = None
    duration_seconds: int | None = None
    published_at: str | None = None
    provider_name: str
    provider_url: str | None = None
    source_url: str
    media: list[MediaItem] = Field(default_factory=list)


class ContentClassification(BaseModel):
    model_config = ConfigDict(extra="forbid")

    content_type: ContentType
    label: str
    confidence: Confidence
    reason: str
    url_hint: UrlHint | None = None


class Availability(BaseModel):
    model_config = ConfigDict(extra="forbid")

    state: AvailabilityState
    message: str


class SavingCapability(BaseModel):
    model_config = ConfigDict(extra="forbid")

    file_download_supported: bool
    method: SaveMethod
    formats: list[str] = Field(default_factory=list)
    message: str
    official_open_url: str | None = None


class AdapterStatus(BaseModel):
    model_config = ConfigDict(extra="forbid")

    platform: Platform
    display_name: str
    configured: bool
    integration: str
    notes: list[str] = Field(default_factory=list)


class InspectionResponse(BaseModel):
    model_config = ConfigDict(extra="forbid")

    request_id: str
    mode: Literal["detect", "metadata"]
    input_url: str
    normalized_url: str | None = None
    valid: bool
    supported_platform: bool
    platform: Platform
    platform_name: str
    adapter: AdapterStatus
    content: ContentClassification
    metadata: MediaMetadata | None = None
    availability: Availability
    saving: SavingCapability
    warnings: list[str] = Field(default_factory=list)


class InspectRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    url: str = Field(min_length=1, max_length=8192, description="A media link or text containing one.")

    @field_validator("url")
    @classmethod
    def _trim(cls, value: str) -> str:
        cleaned = value.strip()
        if not cleaned:
            raise ValueError("url must not be blank")
        return cleaned


class SaveRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    url: str = Field(min_length=1, max_length=8192)
    media_id: str | None = Field(default=None, max_length=128)

    @field_validator("url")
    @classmethod
    def _trim(cls, value: str) -> str:
        cleaned = value.strip()
        if not cleaned:
            raise ValueError("url must not be blank")
        return cleaned


class SaveAction(BaseModel):
    model_config = ConfigDict(extra="forbid")

    type: Literal["open_external", "direct_download"]
    url: str
    filename: str | None = None
    mime_type: str | None = None
    size_bytes: int | None = None


class SaveResponse(BaseModel):
    model_config = ConfigDict(extra="forbid")

    request_id: str
    platform: Platform
    status: Literal["ready", "action_required", "not_supported"]
    action: SaveAction | None = None
    message: str
    content: ContentClassification | None = None
    saving: SavingCapability | None = None


class AdapterHealth(BaseModel):
    model_config = ConfigDict(extra="forbid")

    platform: Platform
    display_name: str
    configured: bool
    integration: str
    notes: list[str] = Field(default_factory=list)


class HealthResponse(BaseModel):
    model_config = ConfigDict(extra="forbid")

    status: Literal["ok", "degraded"]
    service: str
    version: str
    environment: str
    timestamp: datetime
    uptime_seconds: float
    adapters: list[AdapterHealth]


class ErrorBody(BaseModel):
    model_config = ConfigDict(extra="forbid")

    code: str
    message: str
    request_id: str | None = None
    details: dict | None = None


class ErrorResponse(BaseModel):
    model_config = ConfigDict(extra="forbid")

    error: ErrorBody


def utcnow() -> datetime:
    return datetime.now(timezone.utc)
