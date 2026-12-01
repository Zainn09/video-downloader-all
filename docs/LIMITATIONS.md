# Known limitations

These are intentional, not bugs.

## Functionality

| Limitation | Reason |
| --- | --- |
| No YouTube stream downloads | Not permitted without an authorised API/file. The app opens YouTube and explains Premium offline saving. |
| No Instagram story downloads | Public official APIs do not expose reliable story media for arbitrary links. |
| No TikTok watermark-free extraction | Requires bypassing platform delivery, which is out of scope. |
| Content type often `unknown` | oEmbed does not publish a content-type field. URL hints are shown separately and never treated as proof. |
| No private/protected media | Authentication cookies and private scraping are excluded by design. |
| No cloud sync | Local SQLite and SharedPreferences only. |
| No background queue across process death | The download manager lives in app memory. Active tasks are cancelled if the process is killed; completed files remain in storage/history. |

## Environment

| Limitation | Detail |
| --- | --- |
| Android SDK / APK build | Built with Android SDK Platform 36 and build-tools 36.0.0. `flutter build apk --debug` produced `mobile\\build\\app\\outputs\\flutter-apk\\app-debug.apk`, copied to `dist\\trioload-debug.apk` (162 MB, all ABIs). Release builds still use debug signing until a keystore is configured. |
| Release AOT build blocked by host policy | The release build needs `gen_snapshot.exe` and `font-subset.exe`, which this Windows host's Smart App Control blocks as unsigned binaries. Debug builds work because they are JIT. Build release on a machine without Smart App Control/WDAC, or add an exclusion for the Flutter SDK directory. |
| Flutter unit tests blocked by host policy | The Dart tests passed (23/23) during development, but the same policy later began blocking `flutter_tester.exe`, so the suite could not be re-run in the final sandbox. Run `flutter test` on a machine without that policy. |
| API server address | Emulator uses `10.0.2.2:8000`; physical devices need a LAN address configured in Settings. |
| HTTP cleartext | Default local address is plain HTTP. Production deployments should use HTTPS and a real domain. |
| Release signing | The Gradle release build currently uses debug signing. Configure an upload keystore before distribution. |
| Optional integrations require credentials | Without `YOUTUBE_API_KEY` or `INSTAGRAM_ACCESS_TOKEN`, those adapters report `adapter_not_configured` and still return open-external actions. TikTok uses public oEmbed and needs no key. |

## UI notes

- Clipboard is accessed only from the Paste button; no automatic clipboard polling.
- Share intents only prefill the URL field. Nothing is detected or downloaded until the user taps Detect and then a save action.
- The media preview shows only metadata an official source published; an empty media list is expected for most links.

---

## Building an APK locally

```powershell
# Install Android SDK cmdline-tools, then set:
$env:ANDROID_HOME = "C:\path\to\Android\Sdk"
$env:Path = "C:\Users\A.Rehman\AppData\Local\Temp\opencode\sdk\flutter\bin;" + $env:Path

flutter doctor --android-licenses
cd mobile
flutter build apk --debug
# Optional, needs a host without Smart App Control/WDAC blocking Flutter's AOT tools:
flutter build apk --release
```

Outputs:

- `mobile\build\app\outputs\flutter-apk\app-debug.apk` (verified build, also at `dist\trioload-debug.apk`)
- `mobile\build\app\outputs\flutter-apk\app-release.apk` (when the release build can run)

Output: `mobile\build\app\outputs\flutter-apk\app-debug.apk`
