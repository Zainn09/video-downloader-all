# Compliance & safety

Trioload is deliberately conservative. This document describes what the implementation does and does not do.

## Rules we enforce

1. **Official sources only.** Outbound metadata requests go to Meta Graph oEmbed, YouTube Data API/oEmbed and TikTok oEmbed. The TikTok short-link resolver follows redirects only to an explicit host allow-list.
2. **No private content.** No login cookies, session replay, scraped private posts, stories behind authentication, or "private" profile lookups.
3. **No circumvention.** No DRM removal, stream decryption, signature deciphering, bot-gate bypass, or platform API abuse.
4. **No fabricated media.** If an official response does not include an authorised file URL, the API returns no `direct_download` action.
5. **Separate hints from facts.** URL patterns produce `url_hint` only. `content_type` is `verified` or `inferred` only with supporting official evidence, otherwise `unknown`.
6. **Explicit user action.** Clipboard is read only when the user taps Paste. Shared links populate a field; detection requires a Detect tap.
7. **Local-first data.** Preferences and history stay on the device. No cloud sync is implemented.

## Platform-specific behaviour

### Instagram

- Uses Graph API oEmbed. Without a configured access token, metadata is unavailable.
- Stories cannot be fetched reliably through public official endpoints, so they are never classified as `verified`.
- Saving resolves to `open_external` in all cases.

### YouTube

- Uses Data API v3 when configured, otherwise oEmbed for title/author/thumbnail.
- Shorts are `inferred` from the `/shorts/` path **only when** the video is confirmed to exist through an official endpoint.
- File saving resolves to `open_external` with Premium offline guidance. Trioload does not download YouTube streams.

### TikTok

- Resolves short links (`vm.tiktok.com`, `vt.tiktok.com`) with a strict redirect allow-list.
- Uses public oEmbed metadata when available.
- Video vs slideshow is `inferred` from URL structure plus a successful oEmbed response.
- Saving resolves to `open_external`; no hidden media URLs are guessed.

## If you need to extend this

Any new capability must satisfy all of the following:

- An official API or a documented user-authorised export provides the data.
- The adapter declares the capability explicitly in `saving_capability`.
- Confidence is downgraded to `inferred`/`unknown` when evidence is indirect.
- The UI explains what happened and where the file came from.

Adding a scraper, cookie-based fetcher, or stream extractor would violate the product contract and should not be merged.
