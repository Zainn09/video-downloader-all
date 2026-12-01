"""Adapter contract for platform-specific detection and metadata."""

from __future__ import annotations

from abc import ABC, abstractmethod
from dataclasses import dataclass, field

from app.config import Settings
from app.http_client import Fetcher
from app.models import (
    AdapterStatus,
    Availability,
    AvailabilityState,
    Confidence,
    ContentClassification,
    ContentType,
    MediaMetadata,
    Platform,
    SaveAction,
    SaveMethod,
    SavingCapability,
    UrlHint,
)
from app.urls import ParsedUrl, host_matches


@dataclass(slots=True)
class UrlMatch:
    original_url: str
    normalized_url: str
    open_url: str
    canonical_id: str | None
    url_hint: UrlHint | None = None
    needs_resolution: bool = False
    warnings: list[str] = field(default_factory=list)


@dataclass(slots=True)
class AdapterResult:
    content: ContentClassification
    availability: Availability
    saving: SavingCapability
    metadata: MediaMetadata | None = None
    warnings: list[str] = field(default_factory=list)


@dataclass(slots=True)
class SaveResolution:
    status: str
    message: str
    action: SaveAction | None = None


class PlatformAdapter(ABC):
    platform: Platform
    display_name: str
    integration: str
    domains: tuple[str, ...] = ()
    notes: tuple[str, ...] = ()

    def __init__(self, settings: Settings, fetcher: Fetcher) -> None:
        self.settings = settings
        self.fetcher = fetcher

    def handles(self, host: str) -> bool:
        return any(host_matches(host, domain) for domain in self.domains)

    @property
    def configured(self) -> bool:
        return True

    def status(self) -> AdapterStatus:
        return AdapterStatus(
            platform=self.platform,
            display_name=self.display_name,
            configured=self.configured,
            integration=self.integration,
            notes=list(self.notes),
        )

    @abstractmethod
    def parse(self, parsed: ParsedUrl) -> UrlMatch:
        """Return a match or raise ``MediaUrlError`` if the link is not media."""

    @abstractmethod
    async def inspect(self, match: UrlMatch) -> AdapterResult:
        """Fetch permitted metadata and classify the content."""

    @abstractmethod
    def saving_capability(self, match: UrlMatch) -> SavingCapability:
        """Describe what saving options the platform actually permits."""

    def resolve_save(self, match: UrlMatch) -> SaveResolution:
        capability = self.saving_capability(match)
        if capability.method is SaveMethod.OPEN_EXTERNAL and capability.official_open_url:
            return SaveResolution(
                status="action_required",
                message=capability.message,
                action=SaveAction(type="open_external", url=capability.official_open_url),
            )
        if capability.file_download_supported:
            # Adapters that can produce an authorised direct URL override this.
            return SaveResolution(status="not_supported", message=capability.message)
        return SaveResolution(status="not_supported", message=capability.message)


def unknown_content(reason: str, hint: UrlHint | None = None) -> ContentClassification:
    return ContentClassification(
        content_type=ContentType.UNKNOWN,
        label="Unknown",
        confidence=Confidence.UNKNOWN,
        reason=reason,
        url_hint=hint,
    )


def classified(
    content_type: ContentType,
    label: str,
    confidence: Confidence,
    reason: str,
    hint: UrlHint | None = None,
) -> ContentClassification:
    return ContentClassification(
        content_type=content_type,
        label=label,
        confidence=confidence,
        reason=reason,
        url_hint=hint,
    )


def unavailable(message: str, state: AvailabilityState = AvailabilityState.METADATA_UNAVAILABLE) -> Availability:
    return Availability(state=state, message=message)


def available(message: str = "Metadata retrieved from an official platform endpoint.") -> Availability:
    return Availability(state=AvailabilityState.AVAILABLE, message=message)
