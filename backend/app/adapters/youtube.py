"""YouTube integration.

Only official endpoints are used:

* YouTube Data API v3 when ``YOUTUBE_API_KEY`` is configured.
* YouTube oEmbed (public) as a metadata fallback.

YouTube does not provide a third-party download API. Trioload therefore never
extracts streams; it offers official playback / Premium offline as the saving
pathway.
"""

from __future__ import annotations

import re
from urllib.parse import urlencode

from app.adapters.base import (
    AdapterResult,
    PlatformAdapter,
    UrlMatch,
    available,
    classified,
    unavailable,
    unknown_content,
)
from app.config import Settings
from app.http_client import Fetcher
from app.models import (
    AvailabilityState,
    Confidence,
    ContentType,
    MediaItem,
    MediaMetadata,
    Platform,
    SaveMethod,
    SavingCapability,
    UrlHint,
)
from app.urls import MediaUrlError, ParsedUrl, canonical_url, query_param

VIDEO_ID = re.compile(r"^[A-Za-z0-9_-]{11}$")
ISO_DURATION = re.compile(r"^P(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$")

SHORTS_HINT = UrlHint(
    slug="short",
    label="YouTube Short",
    note="The link uses the /shorts/ path. YouTube does not expose a reliable Shorts flag in its public APIs.",
)
LIVE_HINT = UrlHint(
    slug="live",
    label="Live stream",
    note="The link uses the /live/ path. Trioload does not treat live broadcasts as standard videos.",
)


class YouTubeAdapter(PlatformAdapter):
    platform = Platform.YOUTUBE
    display_name = "YouTube"
    integration = "youtube_data_api_v3 + oembed"
    domains = ("youtube.com", "youtu.be", "youtube-nocookie.com")
    notes = (
        "Uses the official Data API when a key is configured, otherwise public oEmbed.",
        "No stream extraction and no third-party downloads.",
        "YouTube Premium is the official offline-saving pathway.",
    )

    def __init__(self, settings: Settings, fetcher: Fetcher) -> None:
        super().__init__(settings, fetcher)
        self._api_key = settings.youtube_api_key

    @property
    def configured(self) -> bool:
        return True

    def parse(self, parsed: ParsedUrl) -> UrlMatch:
        host = parsed.host.removeprefix("www.")
        video_id: str | None = None
        hint: UrlHint | None = None
        path = parsed.path

        if host == "youtu.be":
            video_id = path.strip("/").split("/")[0] if path.strip("/") else None
        elif path == "/watch" or path.rstrip("/") == "/watch":
            video_id = query_param(parsed.query, "v")
        elif path.startswith("/shorts/"):
            video_id = path.split("/")[2] if len(path.split("/")) > 2 else None
            hint = SHORTS_HINT
        elif path.startswith("/embed/"):
            video_id = path.split("/")[2] if len(path.split("/")) > 2 else None
        elif path.startswith("/live/"):
            video_id = path.split("/")[2] if len(path.split("/")) > 2 else None
            hint = LIVE_HINT
        elif path.startswith("/v/"):
            video_id = path.split("/")[2] if len(path.split("/")) > 2 else None

        if not video_id:
            raise MediaUrlError("This YouTube link does not contain a video identifier.")
        video_id = video_id.strip()
        if not VIDEO_ID.fullmatch(video_id):
            raise MediaUrlError("The YouTube video identifier in this link is not valid.")

        if hint is SHORTS_HINT:
            normalized = f"https://www.youtube.com/shorts/{video_id}"
            open_url = normalized
        else:
            normalized = f"https://www.youtube.com/watch?v={video_id}"
            open_url = normalized

        return UrlMatch(
            original_url=parsed.raw,
            normalized_url=normalized,
            open_url=open_url,
            canonical_id=video_id,
            url_hint=hint,
        )

    async def inspect(self, match: UrlMatch) -> AdapterResult:
        if not match.canonical_id:
            return AdapterResult(
                content=unknown_content("The YouTube video could not be identified.", match.url_hint),
                availability=unavailable("No video identifier was found."),
                saving=self.saving_capability(match),
            )

        if self._api_key:
            api_result = await self._fetch_data_api(match)
            if api_result is not None:
                return api_result
            warning = "The YouTube Data API request failed; public oEmbed metadata was used instead."
            fallback = await self._fetch_oembed(match)
            fallback.warnings.insert(0, warning)
            return fallback

        return await self._fetch_oembed(match)

    async def _fetch_data_api(self, match: UrlMatch) -> AdapterResult | None:
        assert match.canonical_id
        fetched = await self.fetcher.get_json(
            "https://www.googleapis.com/youtube/v3/videos",
            params={
                "part": "snippet,contentDetails",
                "id": match.canonical_id,
                "key": self._api_key or "",
            },
        )
        if not fetched.ok or not isinstance(fetched.data, dict):
            return None
        if fetched.data.get("error"):
            return None
        items = fetched.data.get("items")
        if not isinstance(items, list) or not items:
            return AdapterResult(
                content=unknown_content("YouTube reports that this video is unavailable, private or removed.", match.url_hint),
                availability=unavailable(
                    "This video is unavailable or not public.", AvailabilityState.UNSUPPORTED_CONTENT
                ),
                saving=self.saving_capability(match),
            )

        item = items[0] if isinstance(items[0], dict) else {}
        snippet = item.get("snippet") if isinstance(item.get("snippet"), dict) else {}
        details = item.get("contentDetails") if isinstance(item.get("contentDetails"), dict) else {}
        duration = _parse_iso_duration(details.get("duration"))
        live_state = snippet.get("liveBroadcastContent")

        thumbnails = snippet.get("thumbnails") if isinstance(snippet.get("thumbnails"), dict) else {}
        thumbnail_url = _best_thumbnail(thumbnails)
        published_at = snippet.get("publishedAt")

        metadata = MediaMetadata(
            title=_clean(snippet.get("title")),
            description=_clean(snippet.get("description")),
            author=_clean(snippet.get("channelTitle")),
            author_url=f"https://www.youtube.com/channel/{snippet.get('channelId')}"
            if snippet.get("channelId")
            else None,
            thumbnail_url=thumbnail_url,
            duration_seconds=duration,
            published_at=published_at if isinstance(published_at, str) else None,
            provider_name="YouTube",
            provider_url="https://www.youtube.com",
            source_url=match.open_url,
            media=_thumbnail_media(thumbnail_url),
        )

        content = _youtube_classification(
            match=match,
            api_verified=True,
            live_state=live_state if isinstance(live_state, str) else None,
            duration=duration,
        )
        warnings: list[str] = []
        if duration is not None and duration <= 60 and (match.url_hint is None or match.url_hint.slug != "short"):
            warnings.append(
                "This video is 60 seconds or shorter. It may be a Short, but YouTube's Data API does not expose a Shorts flag."
            )

        return AdapterResult(
            content=content,
            availability=available("Metadata retrieved from the official YouTube Data API."),
            saving=self.saving_capability(match),
            metadata=metadata,
            warnings=warnings,
        )

    async def _fetch_oembed(self, match: UrlMatch) -> AdapterResult:
        fetched = await self.fetcher.get_json(
            "https://www.youtube.com/oembed",
            params={"url": match.open_url, "format": "json"},
        )
        if not fetched.ok or not isinstance(fetched.data, dict):
            not_public = fetched.status_code in {400, 401, 403, 404, 410}
            return AdapterResult(
                content=unknown_content(
                    "YouTube metadata could not be retrieved, so the content type cannot be verified.",
                    match.url_hint,
                ),
                availability=unavailable(
                    "This YouTube video is unavailable, private or removed."
                    if not_public
                    else fetched.error or "YouTube metadata is temporarily unavailable.",
                    AvailabilityState.UNSUPPORTED_CONTENT
                    if not_public
                    else AvailabilityState.UPSTREAM_ERROR,
                ),
                saving=self.saving_capability(match),
                warnings=["YouTube's public oEmbed endpoint does not provide duration or a Shorts flag."],
            )

        data = fetched.data
        thumbnail = _clean(data.get("thumbnail_url"))
        title = _clean(data.get("title"))
        author = _clean(data.get("author_name"))
        author_url = _clean(data.get("author_url"))
        metadata = MediaMetadata(
            title=title,
            author=author,
            author_url=author_url,
            thumbnail_url=thumbnail,
            provider_name=_clean(data.get("provider_name")) or "YouTube",
            provider_url=_clean(data.get("provider_url")) or "https://www.youtube.com",
            source_url=match.open_url,
            media=_thumbnail_media(thumbnail),
        )
        content = _youtube_classification(
            match=match,
            api_verified=False,
            live_state=None,
            duration=None,
        )
        return AdapterResult(
            content=content,
            availability=available("Metadata retrieved from YouTube's public oEmbed endpoint."),
            saving=self.saving_capability(match),
            metadata=metadata,
            warnings=["YouTube's public oEmbed endpoint does not provide duration or a verified Shorts flag."],
        )

    def saving_capability(self, match: UrlMatch) -> SavingCapability:
        return SavingCapability(
            file_download_supported=False,
            method=SaveMethod.OPEN_EXTERNAL,
            formats=[],
            message=(
                "Trioload cannot download YouTube media. Open the video in YouTube for official playback; "
                "offline viewing is available through YouTube Premium where offered."
            ),
            official_open_url=match.open_url,
        )


def _youtube_classification(
    *,
    match: UrlMatch,
    api_verified: bool,
    live_state: str | None,
    duration: int | None,
):
    if live_state in {"live", "upcoming"}:
        return unknown_content(
            "YouTube reports this item as a live or upcoming broadcast. Trioload does not classify live streams as standard videos.",
            match.url_hint,
        )

    if match.url_hint and match.url_hint.slug == "short":
        if not api_verified and match.url_hint is not None:
            # Even without the Data API, oEmbed success plus the /shorts/ path is
            # a structural hint, not proof.
            return classified(
                ContentType.SHORT,
                "YouTube Short",
                Confidence.INFERRED,
                "The link uses the /shorts/ path and public metadata confirms the video exists. YouTube does not expose a Shorts flag, so this is inferred.",
                match.url_hint,
            )
        return classified(
            ContentType.SHORT,
            "YouTube Short",
            Confidence.INFERRED,
            "The link uses the /shorts/ path. YouTube's Data API does not expose a Shorts flag, so this is inferred.",
            match.url_hint,
        )

    if match.url_hint and match.url_hint.slug == "live":
        return unknown_content(
            "This link points at a live-stream URL. Without official confirmation that it is a regular video, Trioload shows the type as unknown.",
            match.url_hint,
        )

    if api_verified:
        return classified(
            ContentType.VIDEO,
            "Video",
            Confidence.VERIFIED,
            "The YouTube Data API confirms this item is a video. YouTube does not expose a Shorts flag.",
            match.url_hint,
        )

    return classified(
        ContentType.VIDEO,
        "Video",
        Confidence.INFERRED,
        "YouTube's public oEmbed endpoint confirms the video exists, but it does not distinguish Shorts from standard videos.",
        match.url_hint,
    )


def _parse_iso_duration(value: object) -> int | None:
    if not isinstance(value, str):
        return None
    match = ISO_DURATION.fullmatch(value)
    if not match:
        return None
    days, hours, minutes, seconds = (int(part or 0) for part in match.groups())
    total = days * 86400 + hours * 3600 + minutes * 60 + seconds
    return total or None


def _best_thumbnail(thumbnails: dict) -> str | None:
    for key in ("maxres", "standard", "high", "medium", "default"):
        item = thumbnails.get(key)
        if isinstance(item, dict) and isinstance(item.get("url"), str):
            return item["url"]
    return None


def _thumbnail_media(url: str | None) -> list[MediaItem]:
    if not url:
        return []
    return [
        MediaItem(
            id="thumbnail",
            kind="thumbnail",
            label="YouTube thumbnail",
            url=url,
            mime_type="image/jpeg",
            downloadable=False,
            note="Official preview image. It is not the video file.",
        )
    ]


def _clean(value: object) -> str | None:
    if not isinstance(value, str):
        return None
    value = value.strip()
    return value or None


# Silence linters about the unused helper import on older Pythons.
_ = urlencode
