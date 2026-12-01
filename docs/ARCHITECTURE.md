# Architecture

## Overview

```
Android share / manual URL
          │
          ▼
Flutter app (presentation + Riverpod state)
          │  REST / JSON
          ▼
FastAPI backend (adapters + detection service)
          │  official APIs only
          ▼
Instagram Graph oEmbed · YouTube Data API/oEmbed · TikTok oEmbed
```

The mobile app owns UI state, local persistence and Android integration. The backend owns platform classification, capability declarations and all outbound metadata requests. This split keeps credentials off the device and makes the honesty rules enforceable in one place.

---

## Backend layers

| Layer | Files | Responsibility |
| --- | --- | --- |
| Configuration | `app/config.py` | Environment-driven settings, no secrets in code |
| Contracts | `app/models.py` | Pydantic request/response models shared conceptually with Dart models |
| URL handling | `app/urls.py` | Host verification, normalisation, redirect allow-lists |
| HTTP | `app/http_client.py` | Bounded fetcher with TTL cache and timeouts |
| Adapters | `app/adapters/*` | Per-platform validation, metadata, classification, capability declaration |
| Orchestration | `app/services/detection.py` | Detect / metadata / save resolution and warnings |
| API | `app/api/routes.py`, `app/main.py` | Routes, error envelopes, request IDs, CORS, health |

### Adapter contract

Each adapter implements:

- `matches(url) -> UrlMatch | None` — strict host validation.
- `inspect(url)` — canonical URL, metadata, classification, availability.
- `saving_capability(...)` — permitted save methods and explanatory messages.
- `resolve_save(...)` — `open_external` or (only when authorised) `direct_download`.

Adapters never return arbitrary extracted media URLs. A `direct_download` action requires an explicit, authorised file URL from an official source.

### Confidence semantics

| Value | Meaning |
| --- | --- |
| `verified` | Explicit official field (for example, a Short flagged by the API). |
| `inferred` | URL structure plus a confirmed official response. Always carries a URL hint. |
| `unknown` | Not enough reliable evidence. The UI shows "Unknown" and a reason. |

---

## Mobile layers

| Layer | Files | Responsibility |
| --- | --- | --- |
| Core | `lib/core/` | Config, theme, formatters, URL helpers, design widgets |
| Data | `lib/data/` | Models, repositories, services, controllers/providers |
| Presentation | `lib/presentation/` | Screens, shell, shared UI kit |
| Routing | `lib/app/router.dart` | GoRouter route tree with ShellRoute navigation |
| Native | `android/app/src/main/` | Share intents, channels, MediaStore, notifications, icons |

### Native channels

| Channel | Direction | Purpose |
| --- | --- | --- |
| `trioload/share` | method | Cold-start link that launched the app |
| `trioload/share_events` | event | Links received via `ACTION_SEND` / `ACTION_VIEW` while running |
| `trioload/storage` | method | Publish to Downloads, open file, delete file |
| `trioload/notifications` | method | Permission request and completion notifications |

Events received before Dart attaches are queued in Kotlin and flushed when the event listener subscribes. The app writes the link into `homeUrlDraftProvider`; detection never starts automatically.

### Persistence

- `shared_preferences` — theme, notifications, save location, API base URL.
- `sqflite` (`trioload.db`) — history rows with source URL, platform, content type, kind, file location, timestamps.
- Media files — app-private staging directory, then MediaStore `Downloads/Trioload` when permitted and selected.

---

## Download lifecycle

1. Backend returns `status: ready` with a `direct_download` action.
2. `DownloadManager` creates a task and streams it with bounded progress updates.
3. File is staged in the app documents directory.
4. Kotlin publishes it to MediaStore (or keeps it private, per Settings).
5. History records the saved location; optional notification is emitted.

If the backend returns `open_external`, the app launches the original platform URL and records an "opened link" history entry. No file is created.

---

## Why no third-party scraping plugins

The brief explicitly excludes unauthorised extraction. The native layer therefore implements only intents, storage and notifications. There is no dependency on downloader/scraper libraries, no cookie injection, and no stream interception.
