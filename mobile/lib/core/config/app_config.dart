/// Configuration that is safe to compile into the app.
abstract final class AppConfig {
  static const String appName = 'Trioload';
  static const String tagline = 'One Link. Smart Detection. Easy Saving.';
  static const String version = '1.0.0';
  static const String privacyEmail = 'privacy@trioload.app';

  /// Optional build-time override:
  /// `flutter run --dart-define=TRIOLOAD_API_BASE_URL=https://api.example.com`
  static const String buildTimeApiBaseUrl = String.fromEnvironment(
    'TRIOLOAD_API_BASE_URL',
    defaultValue: '',
  );

  /// Android emulators reach the host machine through 10.0.2.2.
  static const String emulatorApiBaseUrl = 'http://10.0.2.2:8000';

  static String get defaultApiBaseUrl =>
      buildTimeApiBaseUrl.trim().isNotEmpty ? buildTimeApiBaseUrl.trim() : emulatorApiBaseUrl;
}
