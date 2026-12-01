"""Instagram integration.

Instagram does not offer a public content-type API for arbitrary links, and
the Graph oEmbed endpoint requires a Meta app token. This adapter therefore
recognises links and, when credentials are present, fetches permitted oEmbed
metadata. It never claims to know whether a /p/ link is a photo, video or
carousel without official confirmation, and it never scrapes private content.
"""

from __future__ import annotations

import re

from app.adapters.base import (
    AdapterResult,
    PlatformAdapter,
    UrlMatch,
    available,
    unavailable,
    unknown_content,
)
from app.models import (
    AvailabilityState,
    MediaItem,
    MediaMetadata,
    Platform,
    SaveMethod,
    SavingCapability,
    UrlHint,
)
from app.urls import MediaUrlError, ParsedUrl

SHORTCODE = re.compile(r"^[A-Za-z0-9_-]{5,64}$")

STORY_HINT = UrlHint(
    slug="story",
    label="Story link",
    note="The link uses Instagram's /stories/ path. Stories can disappear and their media type is not exposed publicly.",
)
REEL_HINT = UrlHint(
    slug="reel",
    label="Reel",
    note="The link uses Instagram's /reel/ path. Instagram does not confirm the media type through public metadata.",
)
POST_HINT = UrlHint(
    slug="post",
    label="Post",
    note="Instagram /p/ links can be a photo, video or carousel. The type cannot be verified without authorised Graph API access.",
)
TV_HINT = UrlHint(
    slug="video_post",
    label="Video post",
    note="The link uses Instagram's /tv/ path. The media type is not confirmed by public metadata.",
)
SHARED_HINT = UrlHint(
    slug="shared_link",
    label="Shared Instagram link",
    note="This is a share redirect. The destination content type is unknown until Instagram resolves it.",
)


class InstagramAdapter(PlatformAdapter):
    platform = Platform.INSTAGRAM
    display_name = "Instagram"
    integration = "meta_graph_oembed"
    domains = ("instagram.com", "instagr.am")
    notes = (
        "Link recognition works without credentials.",
        "Metadata requires INSTAGRAM_ACCESS_TOKEN with instagram_oembed permission.",
        "No private-content scraping and no public download API.",
    )

    @property
    def configured(self) -> bool:
        return bool(self.settings.instagram_access_token)

    def parse(self, parsed: ParsedUrl) -> UrlMatch:
        segments = [segment for segment in parsed.path.split("/") if segment]
        if not segments:
            raise MediaUrlError("This Instagram link does not point to a post, reel or story.")

        hint: UrlHint | None = None
        normalized: str

        if segments[0] == "stories":
            if len(segments) < 3:
                raise MediaUrlError("This Instagram stories link is missing the story identifier.")
            username, story_id = segments[1], segments[2]
            if not _valid_handle(username) or not SHORTCODE.fullmatch(story_id):
                raise MediaUrlError("The Instagram story link is malformed.")
            hint = STORY_HINT
            normalized = f"https://www.instagram.com/stories/{username}/{story_id}/"
            canonical_id = f"{username}/{story_id}"
        elif segments[0] in {"reel", "reels"}:
            if len(segments) < 2 or not SHORTCODE.fullmatch(segments[1]):
                raise MediaUrlError("This Instagram reel link is malformed.")
            hint = REEL_HINT
            normalized = f"https://www.instagram.com/reel/{segments[1]}/"
            canonical_id = segments[1]
        elif segments[0] in {"p", "tv"}:
            if len(segments) < 2 or not SHORTCODE.fullmatch(segments[1]):
                raise MediaUrlError("This Instagram post link is malformed.")
            hint = POST_HINT if segments[0] == "p" else TV_HINT
            normalized = f"https://www.instagram.com/{segments[0]}/{segments[1]}/"
            canonical_id = segments[1]
        elif segments[0] == "share":
            if len(segments) < 2:
                raise MediaUrlError("This Instagram share link is incomplete.")
            hint = REEL_HINT if len(segments) > 2 and segments[1] in {"reel", "reels"} else SHARED_HINT
            normalized = f"https://www.instagram.com/{'/'.join(segments[:3])}/"
            canonical_id = "/".join(segments[1:3])
        else:
            raise MediaUrlError(
                "This Instagram link points to a profile or feature, not a specific post, reel or story."
            )

        return UrlMatch(
            original_url=parsed.raw,
            normalized_url=normalized,
            open_url=normalized,
            canonical_id=canonical_id,
            url_hint=hint,
        )

    async def inspect(self, match: UrlMatch) -> AdapterResult:
        if not self.configured:
            return AdapterResult(
                content=unknown_content(
                    "Instagram does not expose a public content-type API. Connect a Meta app token to retrieve permitted metadata; until then the type is unknown.",
                    match.url_hint,
                ),
                availability=unavailable(
                    "Instagram metadata is not configured on this server. The link is recognised, but no metadata can be retrieved.",
                    AvailabilityState.ADAPTER_NOT_CONFIGURED,
                ),
                saving=self.saving_capability(match),
                warnings=[
                    "Set INSTAGRAM_ACCESS_TOKEN to enable official Graph oEmbed metadata.",
                    "URL hints are not verified content classifications.",
                ],
            )

        token = self.settings.instagram_access_token or ""
        fetched = await self.fetcher.get_json(
            f"https://graph.facebook.com/{self.settings.instagram_graph_version}/instagram_oembed",
            params={"url": match.open_url, "access_token": token},
        )
        if not fetched.ok or not isinstance(fetched.data, dict):
            return AdapterResult(
                content=unknown_content(
                    "Instagram metadata could not be retrieved, so the content type remains unknown.",
                    match.url_hint,
                ),
                availability=unavailable(
                    fetched.error or "Meta's oEmbed endpoint did not return metadata.",
                    AvailabilityState.UPSTREAM_ERROR if fetched.status_code in {401, 403, 429} else AvailabilityState.METADATA_UNAVAILABLE,
                ),
                saving=self.saving_capability(match),
                warnings=["Instagram does not confirm content type through oEmbed."],
            )

        data = fetched.data
        thumbnail = _clean(data.get("thumbnail_url"))
        metadata = MediaMetadata(
            title=_clean(data.get("title")),
            author=_clean(data.get("author_name")),
            author_url=_clean(data.get("author_url")),
            thumbnail_url=thumbnail,
            provider_name=_clean(data.get("provider_name")) or "Instagram",
            provider_url=_clean(data.get("provider_url")) or "https://www.instagram.com",
            source_url=match.open_url,
            media=_preview_media(thumbnail, data.get("thumbnail_width"), data.get("thumbnail_height")),
        )
        return AdapterResult(
            content=unknown_content(
                "Meta's Instagram oEmbed API returns presentation metadata but does not expose a verified content type for this link. Trioload will not guess.",
                match.url_hint,
            ),
            availability=available("Metadata retrieved through Meta's official Instagram oEmbed API."),
            saving=self.saving_capability(match),
            metadata=metadata,
            warnings=["Instagram saving is only available through Instagram itself or for media you own via the Graph API."],
        )

    def saving_capability(self, match: UrlMatch) -> SavingCapability:
        return SavingCapability(
            file_download_supported=False,
            method=SaveMethod.OPEN_EXTERNAL,
            formats=[],
            message=(
                "Instagram does not provide a public download API. Open the post in Instagram; saving is only "
                "available through Instagram's own controls or for media you own via the Graph API."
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
            label="Instagram preview image",
            url=url,
            mime_type="image/jpeg",
            width=width if isinstance(width, int) else None,
            height=height if isinstance(height, int) else None,
            downloadable=False,
            note="Authorised preview provided by the platform for embedding; not the original media file.",
        )
    ]


def _valid_handle(value: str) -> bool:
    return bool(re.fullmatch(r"[A-Za-z0-9._]{1,64}", value))


def _clean(value: object) -> str | None:
    if not isinstance(value, str):
        return None
    value = value.strip()
    return value or None
