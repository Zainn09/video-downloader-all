# REST API

Base URL (default): `http://10.0.2.2:8000`

All responses are JSON. Errors use:

```json
{
  "error": {
    "code": "invalid_url",
    "message": "That link is not valid.",
    "request_id": "req-…",
    "details": null
  }
}
```

---

## `GET /api/v1/health`

Returns service status and adapter configuration. No credentials required.

```json
{
  "status": "ok",
  "service": "Trioload API",
  "version": "1.0.0",
  "environment": "production",
  "timestamp": "2026-01-01T00:00:00Z",
  "uptime_seconds": 120.4,
  "adapters": [
    {
      "platform": "youtube",
      "display_name": "YouTube adapter",
      "configured": false,
      "integration": "data_api_or_oembed",
      "notes": ["Add YOUTUBE_API_KEY for verified metadata."]
    }
  ]
}
```

---

## `POST /api/v1/detect`

Quick classification. Does not depend on external API configuration for the basic response.

Request:

```json
{ "url": "https://www.instagram.com/reel/ABC123/" }
```

Response (abridged):

```json
{
  "request_id": "req-…",
  "mode": "detect",
  "input_url": "https://www.instagram.com/reel/ABC123/",
  "normalized_url": "https://www.instagram.com/reel/ABC123/",
  "valid": true,
  "supported_platform": true,
  "platform": "instagram",
  "platform_name": "Instagram",
  "adapter": { "…": "…" },
  "content": {
    "content_type": "unknown",
    "label": "Unknown",
    "confidence": "unknown",
    "reason": "Instagram oEmbed does not publish the content type.",
    "url_hint": {
      "slug": "reel",
      "label": "Reel link",
      "note": "A structural hint from the URL, not verified classification."
    }
  },
  "availability": {
    "state": "metadata_unavailable",
    "message": "Configure META_ACCESS_TOKEN to request oEmbed metadata."
  },
  "saving": {
    "file_download_supported": false,
    "method": "open_external",
    "formats": [],
    "message": "Open this link in Instagram to use its official save options.",
    "official_open_url": "https://www.instagram.com/reel/ABC123/"
  },
  "warnings": []
}
```

---

## `POST /api/v1/metadata`

Same request and response shape as `/detect`, with `mode: "metadata"` and a populated `metadata` object when an official endpoint provides one.

`metadata` fields:

```json
{
  "title": "…",
  "description": "…",
  "author": "…",
  "author_url": "…",
  "thumbnail_url": "…",
  "duration_seconds": 95,
  "published_at": "…",
  "provider_name": "YouTube",
  "provider_url": "…",
  "source_url": "…",
  "media": [
    {
      "id": "thumbnail",
      "kind": "thumbnail",
      "label": "Thumbnail",
      "url": "…",
      "mime_type": "image/jpeg",
      "width": 480,
      "height": 360,
      "downloadable": false,
      "note": "Preview only."
    }
  ]
}
```

---

## `POST /api/v1/save`

Resolves a permitted action. It never invents a media URL.

Request:

```json
{ "url": "https://youtu.be/dQw4w9WgXcQ", "media_id": null }
```

Responses:

```json
{
  "request_id": "req-…",
  "platform": "youtube",
  "status": "action_required",
  "action": {
    "type": "open_external",
    "url": "https://www.youtube.com/watch?v=dQw4w9WgXcQ",
    "filename": null,
    "mime_type": null,
    "size_bytes": null
  },
  "message": "Open in YouTube. Downloads require YouTube Premium.",
  "saving": { "…": "…" }
}
```

| `status` | Meaning |
| --- | --- |
| `ready` | A usable `action` is present (`direct_download` or `open_external`). |
| `action_required` | User must complete an action on the official platform. |
| `not_supported` | No permitted action exists; `action` is `null`. |

`action.type` is one of `open_external` or `direct_download`. The Flutter download manager only accepts `direct_download`.

---

## Enumerations

| Field | Values |
| --- | --- |
| `platform` | `instagram`, `youtube`, `tiktok`, `unsupported` |
| `content_type` | `video`, `short`, `reel`, `story`, `photo_post`, `carousel`, `video_post`, `slideshow`, `unknown` |
| `confidence` | `verified`, `inferred`, `unknown` |
| `availability.state` | `available`, `metadata_unavailable`, `adapter_not_configured`, `unsupported_content`, `upstream_error`, `invalid_url`, `unsupported_platform` |
| `saving.method` | `none`, `direct_file`, `open_external` |

---

## Notes for client developers

- Treat `url_hint` as informational only.
- Never render `content_type: unknown` as a confirmed type.
- When `saving.file_download_supported` is `false`, show the official open action and explain the limitation.
- `/metadata` failures are non-fatal; `/detect` remains authoritative for classification and capability.
