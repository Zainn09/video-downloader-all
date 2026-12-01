"""Detection orchestration: URL validation, adapter dispatch, response shaping."""

from __future__ import annotations

import logging

from app.adapters.base import PlatformAdapter, SaveResolution, UrlMatch
from app.adapters.registry import AdapterRegistry
from app.config import Settings
from app.models import (
    AdapterStatus,
    Availability,
    AvailabilityState,
    Confidence,
    ContentClassification,
    ContentType,
    InspectionResponse,
    Platform,
    SaveMethod,
    SaveResponse,
    SavingCapability,
)
from app.urls import MediaUrlError, ParsedUrl, extract_url, parse_url

logger = logging.getLogger(__name__)

UNSUPPORTED_ADAPTER = AdapterStatus(
    platform=Platform.UNSUPPORTED,
    display_name="Unsupported",
    configured=True,
    integration="none",
    notes=["Trioload currently supports Instagram, YouTube and TikTok links."],
)

NO_SAVING = SavingCapability(
    file_download_supported=False,
    method=SaveMethod.NONE,
    formats=[],
    message="No permitted saving action is available for this link.",
)


class DetectionService:
    def __init__(self, settings: Settings, registry: AdapterRegistry) -> None:
        self.settings = settings
        self.registry = registry

    async def inspect(self, raw_url: str, *, mode: str, request_id: str) -> InspectionResponse:
        candidate = extract_url(raw_url)
        if candidate is None or len(candidate) > self.settings.max_url_length:
            return self._invalid(
                raw_url=raw_url,
                request_id=request_id,
                mode=mode,
                reason="Enter a complete http or https media link from Instagram, YouTube or TikTok.",
            )

        parsed = parse_url(candidate)
        if parsed is None:
            return self._invalid(
                raw_url=raw_url,
                request_id=request_id,
                mode=mode,
                reason="This is not a valid web link. Check the URL and try again.",
            )

        adapter = self.registry.find(parsed.host)
        if adapter is None:
            return InspectionResponse(
                request_id=request_id,
                mode=mode,
                input_url=raw_url,
                normalized_url=candidate,
                valid=True,
                supported_platform=False,
                platform=Platform.UNSUPPORTED,
                platform_name="Unsupported",
                adapter=UNSUPPORTED_ADAPTER,
                content=ContentClassification(
                    content_type=ContentType.UNKNOWN,
                    label="Unknown",
                    confidence=Confidence.UNKNOWN,
                    reason="Trioload could not match this link to a supported platform.",
                ),
                availability=Availability(
                    state=AvailabilityState.UNSUPPORTED_PLATFORM,
                    message="Trioload supports Instagram, YouTube and TikTok links.",
                ),
                saving=NO_SAVING,
                warnings=[],
            )

        try:
            match = adapter.parse(parsed)
        except MediaUrlError as exc:
            return InspectionResponse(
                request_id=request_id,
                mode=mode,
                input_url=raw_url,
                normalized_url=candidate,
                valid=True,
                supported_platform=True,
                platform=adapter.platform,
                platform_name=adapter.display_name,
                adapter=adapter.status(),
                content=ContentClassification(
                    content_type=ContentType.UNKNOWN,
                    label="Unknown",
                    confidence=Confidence.UNKNOWN,
                    reason=str(exc),
                ),
                availability=Availability(
                    state=AvailabilityState.UNSUPPORTED_CONTENT,
                    message=str(exc),
                ),
                saving=NO_SAVING,
                warnings=["This link belongs to a supported platform but does not point to a classifiable post."],
            )

        try:
            result = await adapter.inspect(match)
        except Exception:  # noqa: BLE001 - adapters must never crash the request
            logger.exception("adapter inspection failed for %s", adapter.platform.value)
            result = None

        saving = result.saving if result else adapter.saving_capability(match)
        if result is None:
            return InspectionResponse(
                request_id=request_id,
                mode=mode,
                input_url=raw_url,
                normalized_url=match.normalized_url,
                valid=True,
                supported_platform=True,
                platform=adapter.platform,
                platform_name=adapter.display_name,
                adapter=adapter.status(),
                content=ContentClassification(
                    content_type=ContentType.UNKNOWN,
                    label="Unknown",
                    confidence=Confidence.UNKNOWN,
                    reason="An unexpected error occurred while inspecting this link.",
                    url_hint=match.url_hint,
                ),
                availability=Availability(
                    state=AvailabilityState.UPSTREAM_ERROR,
                    message="The platform integration failed unexpectedly. Try again shortly.",
                ),
                saving=saving,
                warnings=[],
            )

        return InspectionResponse(
            request_id=request_id,
            mode=mode,
            input_url=raw_url,
            normalized_url=match.normalized_url,
            valid=True,
            supported_platform=True,
            platform=adapter.platform,
            platform_name=adapter.display_name,
            adapter=adapter.status(),
            content=result.content,
            metadata=result.metadata,
            availability=result.availability,
            saving=result.saving,
            warnings=_dedupe(result.warnings),
        )

    def resolve_save(self, raw_url: str, *, request_id: str) -> SaveResponse:
        candidate = extract_url(raw_url)
        if candidate is None:
            return SaveResponse(
                request_id=request_id,
                platform=Platform.UNSUPPORTED,
                status="not_supported",
                message="Enter a complete http or https media link.",
            )
        parsed = parse_url(candidate)
        if parsed is None:
            return SaveResponse(
                request_id=request_id,
                platform=Platform.UNSUPPORTED,
                status="not_supported",
                message="This is not a valid web link.",
            )
        adapter = self.registry.find(parsed.host)
        if adapter is None:
            return SaveResponse(
                request_id=request_id,
                platform=Platform.UNSUPPORTED,
                status="not_supported",
                message="Saving is only available for supported platforms.",
            )
        try:
            match = adapter.parse(parsed)
        except MediaUrlError as exc:
            return SaveResponse(
                request_id=request_id,
                platform=adapter.platform,
                status="not_supported",
                message=str(exc),
                saving=NO_SAVING,
            )

        resolution: SaveResolution = adapter.resolve_save(match)
        return SaveResponse(
            request_id=request_id,
            platform=adapter.platform,
            status=resolution.status,  # type: ignore[arg-type]
            action=resolution.action,
            message=resolution.message,
            saving=adapter.saving_capability(match),
        )

    def _invalid(self, *, raw_url: str, request_id: str, mode: str, reason: str) -> InspectionResponse:
        return InspectionResponse(
            request_id=request_id,
            mode=mode,  # type: ignore[arg-type]
            input_url=raw_url,
            normalized_url=None,
            valid=False,
            supported_platform=False,
            platform=Platform.UNSUPPORTED,
            platform_name="Unsupported",
            adapter=UNSUPPORTED_ADAPTER,
            content=ContentClassification(
                content_type=ContentType.UNKNOWN,
                label="Unknown",
                confidence=Confidence.UNKNOWN,
                reason=reason,
            ),
            availability=Availability(state=AvailabilityState.INVALID_URL, message=reason),
            saving=NO_SAVING,
            warnings=[],
        )


def _dedupe(items: list[str]) -> list[str]:
    seen: set[str] = set()
    result: list[str] = []
    for item in items:
        if item not in seen:
            seen.add(item)
            result.append(item)
    return result[:8]


# Re-exported for adapters that need a consistent match shape.
__all__ = ["DetectionService", "PlatformAdapter", "UrlMatch"]
