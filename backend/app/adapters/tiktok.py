"""TikTok integration.

TikTok's public oEmbed endpoint is used for permitted preview metadata. It
does not expose a media-type field, an item count for slideshows, or a download
URL. Short links (vm.tiktok.com, vt.tiktok.com, /t/) are resolved with a
strict redirect allow-list.

No CDN URLs are extracted from embed HTML: that would be unauthorised stream
extraction.
"""

from __future__ import annotations

import re
from urllib.parse import urlparse

from app.adapters.base import (
    AdapterResult,
    PlatformAdapter,
    UrlMatch,
    available,
    classified,
    unavailable,
    unknown_content,
)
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
from app.urls import MediaUrlError, ParsedUrl

VIDEO_ID = re.compile(r"^\d{5,32}$")
HANDLE = re.compile(r"^[A-Za-z0-9._]{1,64}$")
SHORT_CODE = re.compile(r"^[A-Za-z0-9_-]{4,64}$")

VIDEO_HINT = UrlHint(
    slug="video",
    label="Video post",
    note="The link uses TikTok's /video/ path. TikTok's public oEmbed API does not return a media-type field.",
)
PHOTO_HINT = UrlHint(
    slug="photo",
    label="Photo slideshow",
    note="The link uses TikTok's /photo/ path. The number of slides is not exposed by public metadata.",
)
SHORT_HINT = UrlHint(
    slug="short_link",
    label="TikTok short link",
    note="The destination is resolved before detection. If resolution fails, the content type stays unknown.",
)


class TikTokAdapter(PlatformAdapter):
    platform = Platform.TIKTOK
    display_name = "TikTok"
    integration = "tiktok_oembed"
    domains = ("tiktok.com",)
    notes = (
        "Uses TikTok's public oEmbed endpoint for preview metadata.",
        "Short links are resolved only within tiktok.com.",
        "No download URL is exposed or extracted.",
    )

    def __init__(self, settings, fetcher) -> None:
        super().__init__(settings, fetcher)
        self._enabled = settings.tiktok_oembed_enabled

    @property
    def configured(self) -> bool:
        return self._enabled

    def parse(self, parsed: ParsedUrl) -> UrlMatch:
        host = parsed.host.removeprefix("www.")
        segments = [segment for segment in parsed.path.split("/") if segment]
        if not segments:
            raise MediaUrlError("This TikTok link does not point to a video or photo post.")

        is_short_host = host.startswith("vm.") or host.startswith("vt.")
        if is_short_host or segments[0] == "t":
            code = segments[1] if segments[0] == "t" and len(segments) > 1 else segments[0]
            if not SHORT_CODE.fullmatch(code):
                raise MediaUrlError("This TikTok short link is malformed.")
            base = f"https://{parsed.host}/{segments[0]}/{code}/" if segments[0] == "t" else f"https://{parsed.host}/{code}/"
            return UrlMatch(
                original_url=parsed.raw,
                normalized_url=base,
                open_url=base,
                canonical_id=None,
                url_hint=SHORT_HINT,
                needs_resolution=True,
            )

        if segments[0].startswith("@"):
            if len(segments) < 3 or segments[1] not in {"video", "photo"}:
                raise MediaUrlError("This TikTok profile link does not point to a specific post.")
            handle = segments[0][1:]
            post_id = segments[2]
            if not HANDLE.fullmatch(handle) or not VIDEO_ID.fullmatch(post_id):
                raise MediaUrlError("The TikTok link is malformed.")
            kind = segments[1]
            hint = VIDEO_HINT if kind == "video" else PHOTO_HINT
            canonical = f"https://www.tiktok.com/@{handle}/{kind}/{post_id}"
            return UrlMatch(
                original_url=parsed.raw,
                normalized_url=canonical,
                open_url=canonical,
                canonical_id=post_id,
                url_hint=hint,
            )

        # Legacy mobile links: /v/123456.html
        if segments[0] == "v" and len(segments) >= 2:
            legacy = segments[1].removesuffix(".html")
            if VIDEO_ID.fullmatch(legacy):
                canonical = f"https://www.tiktok.com/@/video/{legacy}"
                return UrlMatch(
                    original_url=parsed.raw,
                    normalized_url=canonical,
                    open_url=f"https://www.tiktok.com/v/{legacy}.html",
                    canonical_id=legacy,
                    url_hint=VIDEO_HINT,
                )

        raise MediaUrlError("This TikTok link points to a profile or feature, not a specific post.")

    async def inspect(self, match: UrlMatch) -> AdapterResult:
        warnings = list(match.warnings)
        if match.needs_resolution:
            resolved = await self.fetcher.resolve_redirects(
                match.open_url,
                allowed_domains=("tiktok.com",),
            )
            if not resolved.ok:
                return AdapterResult(
                    content=unknown_content(
                        "The TikTok short link could not be resolved, so the content type cannot be determined.",
                        match.url_hint,
                    ),
                    availability=unavailable(
                        resolved.error or "TikTok's short link could not be resolved.",
                        AvailabilityState.UPSTREAM_ERROR,
                    ),
                    saving=self.saving_capability(match),
                    warnings=warnings + ["Open the short link in TikTok to confirm the content."],
                )
            parsed = urlparse(resolved.final_url)
            if not parsed.hostname or not self.handles(parsed.hostname.lower()):
                return AdapterResult(
                    content=unknown_content(
                        "The TikTok short link redirected outside TikTok and was not followed.",
                        match.url_hint,
                    ),
                    availability=unavailable(
                        "The short link redirected to an unsupported destination.",
                        AvailabilityState.UNSUPPORTED_CONTENT,
                    ),
                    saving=self.saving_capability(match),
                    warnings=warnings,
                )
            try:
                resolved_match = self.parse(
                    ParsedUrl(
                        raw=resolved.final_url,
                        scheme="https",
                        host=parsed.hostname.lower(),
                        path=parsed.path or "/",
                        query=parsed.query,
                    )
                )
            except MediaUrlError as exc:
                return AdapterResult(
                    content=unknown_content(
                        "The TikTok short link resolved to a page Trioload cannot classify.", SHORT_HINT
                    ),
                    availability=unavailable(str(exc), AvailabilityState.UNSUPPORTED_CONTENT),
                    saving=self.saving_capability(match),
                    warnings=warnings,
                )
            if resolved_match.needs_resolution:
                return AdapterResult(
                    content=unknown_content("The TikTok short link did not resolve to a post.", SHORT_HINT),
                    availability=unavailable("The short link did not resolve to a post."),
                    saving=self.saving_capability(match),
                    warnings=warnings,
                )
            resolved_match.original_url = match.original_url
            resolved_match.warnings = warnings + [f"Short link resolved to {resolved_match.open_url}."]
            # Reflect the resolved destination back to the caller so the API
            # response (and the app's open action) uses the canonical post URL.
            match.normalized_url = resolved_match.normalized_url
            match.open_url = resolved_match.open_url
            match.canonical_id = resolved_match.canonical_id
            match.url_hint = resolved_match.url_hint
            match.needs_resolution = False
            match.warnings = resolved_match.warnings
            return await self._inspect_canonical(match)

        return await self._inspect_canonical(match)

    async def _inspect_canonical(self, match: UrlMatch) -> AdapterResult:
        if not self._enabled:
            return AdapterResult(
                content=unknown_content(
                    "TikTok metadata is disabled on this server, so the content type cannot be verified.",
                    match.url_hint,
                ),
                availability=unavailable(
                    "TikTok metadata is disabled on this server.",
                    AvailabilityState.ADAPTER_NOT_CONFIGURED,
                ),
                saving=self.saving_capability(match),
            )

        fetched = await self.fetcher.get_json(
            "https://www.tiktok.com/oembed",
            params={"url": match.open_url},
        )
        if not fetched.ok or not isinstance(fetched.data, dict):
            return AdapterResult(
                content=unknown_content(
                    "TikTok metadata could not be retrieved, so the content type remains unknown.",
                    match.url_hint,
                ),
                availability=unavailable(
                    fetched.error or "TikTok's oEmbed endpoint did not return metadata.",
                    AvailabilityState.UPSTREAM_ERROR
                    if fetched.status_code in {429} or (fetched.status_code or 0) >= 500
                    else AvailabilityState.METADATA_UNAVAILABLE,
                ),
                saving=self.saving_capability(match),
                warnings=match.warnings + ["TikTok's oEmbed endpoint does not always serve photo posts."],
            )

        data = fetched.data
        thumbnail = _clean(data.get("thumbnail_url"))
        metadata = MediaMetadata(
            title=_clean(data.get("title")),
            author=_clean(data.get("author_name")),
            author_url=_clean(data.get("author_url")),
            thumbnail_url=thumbnail,
            provider_name=_clean(data.get("provider_name")) or "TikTok",
            provider_url=_clean(data.get("provider_url")) or "https://www.tiktok.com",
            source_url=match.open_url,
            media=_preview_media(thumbnail, data.get("thumbnail_width"), data.get("thumbnail_height")),
        )

        if match.url_hint and match.url_hint.slug == "photo":
            content = classified(
                ContentType.SLIDESHOW,
                "Photo slideshow",
                Confidence.INFERRED,
                "TikTok metadata confirms the post exists and the link uses the /photo/ path. The item count is not exposed.",
                match.url_hint,
            )
            warnings = match.warnings + ["The number of slides in this TikTok photo post is unavailable."]
        elif match.url_hint and match.url_hint.slug == "video":
            content = classified(
                ContentType.VIDEO,
                "Video",
                Confidence.INFERRED,
                "TikTok metadata confirms the post exists and the link uses the /video/ path. oEmbed does not return a media-type field.",
                match.url_hint,
            )
            warnings = match.warnings
        else:
            content = unknown_content(
                "TikTok metadata exists, but the content type could not be established.",
                match.url_hint,
            )
            warnings = match.warnings

        return AdapterResult(
            content=content,
            availability=available("Metadata retrieved from TikTok's public oEmbed endpoint."),
            saving=self.saving_capability(match),
            metadata=metadata,
            warnings=warnings,
        )

    def saving_capability(self, match: UrlMatch) -> SavingCapability:
        return SavingCapability(
            file_download_supported=False,
            method=SaveMethod.OPEN_EXTERNAL,
            formats=[],
            message=(
                "TikTok does not provide an authorised download API for third-party apps. Open the post in "
                "TikTok and use the creator-enabled save option where available."
            ),
            official_open_url=match.open_url,
        )


def _preview_media(url: str | None, width: object, height: object) -> list[MediaItem]:
    if not url:
        return []
    return [
        MediaItem(
            id="preview",
            kind="thumbnail",
            label="TikTok preview image",
            url=url,
            mime_type="image/jpeg",
            width=width if isinstance(width, int) else None,
            height=height if isinstance(height, int) else None,
            downloadable=False,
            note="Preview supplied by TikTok's oEmbed API; not the original media file.",
        )
    ]


def _clean(value: object) -> str | None:
    if not isinstance(value, str):
        return None
    value = value.strip()
    return value or None
