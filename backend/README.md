# Trioload API (FastAPI)

## Run locally

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements-dev.txt
python -m uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Open `http://127.0.0.1:8000/docs` for interactive Swagger UI.

## Configuration

Copy `.env.example` to `.env`. All values are optional; the server degrades gracefully when credentials are absent.

| Variable | Purpose |
| --- | --- |
| `YOUTUBE_API_KEY` | Enables verified YouTube Data API metadata (title, duration, channel). Falls back to oEmbed when absent. |
| `INSTAGRAM_ACCESS_TOKEN` | Enables Instagram Graph oEmbed metadata (requires `instagram_oembed`). |
| `INSTAGRAM_GRAPH_VERSION` | Graph API version for Instagram oEmbed (default `v21.0`). |
| `TIKTOK_OEMBED_ENABLED` | Set to `false` to disable public TikTok oEmbed requests (default `true`). |
| `TRIOLOAD_ENV` | Reported by `/health`. |
| `TRIOLOAD_CACHE_TTL` | TTL in seconds of the in-memory metadata cache. |
| `TRIOLOAD_CORS_ORIGINS` | Comma-separated CORS origins. |

## Tests

```powershell
python -m pytest -q
```

The suite covers URL validation, all three adapters, redirect allow-lists, confidence semantics, detection/metadata/save orchestration, health, and error envelopes.

## Design notes

- Dependency injection: `create_app(settings, fetcher)` keeps adapters testable without network access.
- `CachedFetcher` enforces timeouts and caches successful official responses.
- Adapters declare saving capability; the API never returns a `direct_download` action unless an authorised file URL is explicitly available.
- Request IDs are attached to responses and error envelopes for supportability.

See [../docs/API.md](../docs/API.md) for the full HTTP contract and [../docs/COMPLIANCE.md](../docs/COMPLIANCE.md) for the rules enforced by adapters.
