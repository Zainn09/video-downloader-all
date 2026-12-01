"""Outbound HTTP access with a small bounded TTL cache.

The cache keeps repeated preview/detect calls cheap and polite to the
upstream metadata providers. It is intentionally in-process: the API remains
stateless and can be scaled horizontally without coordination.
"""

from __future__ import annotations

import asyncio
import json
import logging
import time
from collections import OrderedDict
from dataclasses import dataclass, field
from typing import Any, Mapping, Protocol
from urllib.parse import urljoin, urlparse

import httpx

from app.config import Settings
from app.urls import host_matches

logger = logging.getLogger(__name__)

USER_AGENT = "Trioload/1.0 (authorized metadata client; +https://trioload.app)"


@dataclass(slots=True)
class FetchedJson:
    ok: bool
    data: Any | None = None
    status_code: int | None = None
    error: str | None = None
    cached: bool = False


@dataclass(slots=True)
class RedirectResult:
    ok: bool
    final_url: str
    status_code: int | None = None
    error: str | None = None
    chain: list[str] = field(default_factory=list)


class Fetcher(Protocol):
    async def get_json(
        self,
        url: str,
        *,
        params: Mapping[str, str] | None = None,
        headers: Mapping[str, str] | None = None,
    ) -> FetchedJson: ...

    async def resolve_redirects(
        self,
        url: str,
        *,
        allowed_domains: tuple[str, ...],
        max_hops: int = 5,
    ) -> RedirectResult: ...


class TtlCache:
    def __init__(self, ttl_seconds: int, max_entries: int) -> None:
        self._ttl = ttl_seconds
        self._max = max_entries
        self._data: OrderedDict[str, tuple[float, Any]] = OrderedDict()
        self._lock = asyncio.Lock()

    async def get(self, key: str) -> Any | None:
        async with self._lock:
            item = self._data.get(key)
            if item is None:
                return None
            expires_at, value = item
            if expires_at < time.monotonic():
                self._data.pop(key, None)
                return None
            self._data.move_to_end(key)
            return value

    async def set(self, key: str, value: Any) -> None:
        async with self._lock:
            self._data[key] = (time.monotonic() + self._ttl, value)
            self._data.move_to_end(key)
            while len(self._data) > self._max:
                self._data.popitem(last=False)

    async def clear(self) -> None:
        async with self._lock:
            self._data.clear()


class HttpxFetcher:
    def __init__(self, settings: Settings, client: httpx.AsyncClient | None = None) -> None:
        self._settings = settings
        self._client = client or httpx.AsyncClient(
            timeout=httpx.Timeout(settings.http_timeout),
            follow_redirects=True,
            headers={"User-Agent": USER_AGENT, "Accept": "application/json"},
        )
        self._owns_client = client is None
        self._cache = TtlCache(settings.cache_ttl_seconds, settings.cache_max_entries)

    async def aclose(self) -> None:
        if self._owns_client:
            await self._client.aclose()

    async def get_json(
        self,
        url: str,
        *,
        params: Mapping[str, str] | None = None,
        headers: Mapping[str, str] | None = None,
    ) -> FetchedJson:
        key = _cache_key(url, params)
        cached = await self._cache.get(key)
        if cached is not None:
            return FetchedJson(ok=True, data=cached, status_code=200, cached=True)

        try:
            response = await self._client.get(url, params=dict(params or {}), headers=dict(headers or {}))
        except httpx.TimeoutException:
            return FetchedJson(ok=False, error="The metadata provider timed out.")
        except httpx.HTTPError as exc:
            logger.info("upstream request failed: %s (%s)", url, exc)
            return FetchedJson(ok=False, error="The metadata provider could not be reached.")

        if len(response.content) > 1_500_000:
            return FetchedJson(
                ok=False,
                status_code=response.status_code,
                error="The metadata response was unexpectedly large.",
            )

        if response.status_code >= 400:
            return FetchedJson(
                ok=False,
                status_code=response.status_code,
                error=_status_message(response.status_code),
            )

        try:
            data = response.json()
        except (json.JSONDecodeError, ValueError):
            return FetchedJson(
                ok=False,
                status_code=response.status_code,
                error="The metadata provider returned an invalid response.",
            )

        await self._cache.set(key, data)
        return FetchedJson(ok=True, data=data, status_code=response.status_code)

    async def resolve_redirects(
        self,
        url: str,
        *,
        allowed_domains: tuple[str, ...],
        max_hops: int = 5,
    ) -> RedirectResult:
        current = url
        chain = [url]

        for _ in range(max_hops):
            parsed = urlparse(current)
            host = (parsed.hostname or "").lower()
            if parsed.scheme not in {"http", "https"} or not any(
                host_matches(host, domain) for domain in allowed_domains
            ):
                return RedirectResult(
                    ok=False,
                    final_url=current,
                    error="The short link redirected outside its platform.",
                    chain=chain,
                )
            try:
                async with self._client.stream(
                    "GET",
                    current,
                    follow_redirects=False,
                    headers={"User-Agent": USER_AGENT},
                ) as response:
                    if response.is_redirect and response.headers.get("location"):
                        current = urljoin(current, response.headers["location"])
                        chain.append(current)
                        continue
                    return RedirectResult(ok=True, final_url=current, status_code=response.status_code, chain=chain)
            except httpx.TimeoutException:
                return RedirectResult(ok=False, final_url=current, error="Resolving the short link timed out.", chain=chain)
            except httpx.HTTPError:
                return RedirectResult(
                    ok=False,
                    final_url=current,
                    error="The short link could not be resolved.",
                    chain=chain,
                )

        return RedirectResult(ok=False, final_url=current, error="Too many redirects.", chain=chain)


def _cache_key(url: str, params: Mapping[str, str] | None) -> str:
    if not params:
        return url
    ordered = "&".join(f"{k}={params[k]}" for k in sorted(params))
    return f"{url}?{ordered}"


def _status_message(status: int) -> str:
    if status in {400, 404, 410}:
        return "The media could not be found or is not public."
    if status in {401, 403}:
        return "The metadata provider denied access."
    if status == 429:
        return "The metadata provider rate-limited this request."
    if status >= 500:
        return "The metadata provider is temporarily unavailable."
    return "The metadata request failed."
