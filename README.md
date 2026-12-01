# Trioload — Smart Media Downloader

**One Link. Smart Detection. Easy Saving.**

Trioload is an Android-first media link companion built with **Flutter** and **FastAPI**. Paste or share an Instagram, YouTube or TikTok link and Trioload tells you what it can *actually verify*, what the platform allows, and which saving action is honest and available.

> **Important:** Trioload does not extract private content, bypass platform controls, or circumvent DRM. When a platform does not expose a permitted file, the app says so and offers an official "open in platform" action instead.

---

## What is included

| Part | Location | Stack |
| --- | --- | --- |
| API server | `backend/` | Python 3.13, FastAPI, Pydantic v2, SQLite-ready contracts |
| Android app | `mobile/` | Flutter 3.50, Dart 3.14, Riverpod, GoRouter, Material 3 |
| Icon generator | `tools/make_icons.py` | Pillow — reproducible launcher/splash art |
| Documentation | `docs/` | Architecture, API, compliance, limitations |

### Screens

- **Splash** — animated brand introduction.
- **Home** — link field, clipboard paste (only on tap), Detect action, platform indicators, recent activity.
- **Content Detection** — verification result, confidence, availability, warnings, URL hints, saving options.
- **Media Preview** — official thumbnail/metadata, media item list, honest empty states.
- **Download Manager** — progress, cancel/retry/remove, MediaStore publishing for authorised direct files.
- **History** — local SQLite log of saves and opened links, grouped by day.
- **Settings** — theme, notifications, save location, API address with connection test.

### Honest classification model

- `verified` — only from explicit fields returned by an official API.
- `inferred` — URL structure plus confirmed existence through an official endpoint.
- `unknown` — returned whenever reliable classification is not possible.
- URL path hints are returned separately as `url_hint` and are **never** shown as proof.

---

## Quick start

### 1. Start the API

```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements-dev.txt
python -m uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Verify:

```powershell
curl http://127.0.0.1:8000/api/v1/health
```

### 2. Run the app

The default server address is `http://10.0.2.2:8000` (Android emulator → host machine).

```powershell
cd mobile
flutter pub get
flutter run
```

For a physical device, set the address in **Settings → Server** to your computer's LAN IP, e.g. `http://192.168.1.20:8000`.

You can also provide a build-time default:

```powershell
flutter run --dart-define=TRIOLOAD_API_BASE_URL=http://192.168.1.20:8000
```

### 3. Test share integration

Use Android's share sheet on a link, or:

```powershell
adb shell am start -a android.intent.action.SEND -t text/plain --es android.intent.extra.TEXT "https://www.youtube.com/watch?v=dQw4w9WgXcQ" app.trioload.trioload/.MainActivity
```

The link lands in the Home URL field. **Detection starts only when you tap Detect.**

---

## Built artifact

A verified debug APK is included at **`dist\\trioload-debug.apk`** (package `app.trioload.trioload`, targetSdk 36, arm64-v8a / armeabi-v7a / x86_64). Install with:

```powershell
adb install -r dist\trioload-debug.apk
```

It is a debug build. A release APK requires a keystore and a build host where Windows Smart App Control/WDAC does not block Flutter's unsigned `gen_snapshot`/`font-subset` tools — see [Known limitations](docs/LIMITATIONS.md).

---

## Tests

```powershell
# Backend (25 tests)
cd backend
python -m pytest -q

# Frontend (23 tests)
cd ..\mobile
flutter analyze
flutter test
```

---

## Configuration

Copy `backend/.env.example` to `backend/.env` to enable optional official integrations:

- `YOUTUBE_API_KEY` — YouTube Data API v3 (verified durations/titles). Falls back to public oEmbed.
- `INSTAGRAM_ACCESS_TOKEN` — Meta Graph oEmbed token with the `instagram_oembed` permission.
- `TIKTOK_OEMBED_ENABLED` — public TikTok oEmbed is enabled by default; set `false` to disable it.
- `TRIOLOAD_ENV`, `TRIOLOAD_CACHE_TTL`, `TRIOLOAD_CORS_ORIGINS` — deployment tuning.

Without credentials the API still works, but Instagram reports `adapter_not_configured` and every platform returns official open links. It never fabricates metadata or direct media URLs.

---

## Documentation

- [Architecture](docs/ARCHITECTURE.md)
- [REST API](docs/API.md)
- [Compliance & safety](docs/COMPLIANCE.md)
- [Known limitations](docs/LIMITATIONS.md)
- [Backend details](backend/README.md)
- [Mobile details](mobile/README.md)

---

## Brand

Deep charcoal `#0A0E0C`, emerald `#4ADE80`, Manrope type, rounded cards, restrained gradients. The launcher mark combines a chain link opening into a download arrow. Regenerate all icon assets with:

```powershell
python tools/make_icons.py
```
