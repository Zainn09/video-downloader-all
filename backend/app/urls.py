"""URL parsing helpers shared by the adapters.

Nothing here performs network I/O. Adapters receive a parsed, validated URL
and decide what it means for their platform.
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from urllib.parse import urlparse, urlunparse

URL_IN_TEXT = re.compile(r"https?://[^\s<>\"']+", re.IGNORECASE)
TRAILING_JUNK = ".,;:!?)]}>\u2019\u201d'\""

ALLOWED_SCHEMES = {"http", "https"}


class MediaUrlError(ValueError):
    """Raised when a link belongs to a platform but is not usable media."""


@dataclass(frozen=True, slots=True)
class ParsedUrl:
    raw: str
    scheme: str
    host: str
    path: str
    query: str


def extract_url(text: str) -> str | None:
    """Return the first http(s) URL in ``text``.

    Shared text from Android frequently contains surrounding copy
    ("Look at this! https://... via TikTok"), so extracting is safer than
    rejecting anything that is not a bare URL.
    """

    match = URL_IN_TEXT.search(text.strip())
    if not match:
        return None
    return match.group(0).rstrip(TRAILING_JUNK)


def parse_url(url: str) -> ParsedUrl | None:
    try:
        parsed = urlparse(url)
    except ValueError:
        return None
    if parsed.scheme.lower() not in ALLOWED_SCHEMES:
        return None
    if not parsed.hostname:
        return None
    if parsed.username or parsed.password:
        return None
    host = parsed.hostname.lower().rstrip(".")
    if not host or "." not in host:
        return None
    return ParsedUrl(
        raw=url,
        scheme=parsed.scheme.lower(),
        host=host,
        path=parsed.path or "/",
        query=parsed.query,
    )


def host_matches(host: str, domain: str) -> bool:
    host = host.lower().rstrip(".")
    domain = domain.lower().rstrip(".")
    return host == domain or host.endswith("." + domain)


def canonical_url(scheme: str, host: str, path: str, query: str = "") -> str:
    return urlunparse((scheme, host, path, "", query, ""))


def query_param(query: str, key: str) -> str | None:
    from urllib.parse import parse_qs

    values = parse_qs(query, keep_blank_values=True).get(key)
    return values[0] if values else None
