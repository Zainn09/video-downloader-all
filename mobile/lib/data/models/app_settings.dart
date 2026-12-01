import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config.dart';
import '../../core/utils/url_utils.dart';

enum AppThemePreference { system, dark, light }

extension AppThemePreferenceX on AppThemePreference {
  String get label => switch (this) {
        AppThemePreference.system => 'System',
        AppThemePreference.dark => 'Dark',
        AppThemePreference.light => 'Light',
      };

  ThemeMode get themeMode => switch (this) {
        AppThemePreference.system => ThemeMode.system,
        AppThemePreference.dark => ThemeMode.dark,
        AppThemePreference.light => ThemeMode.light,
      };
}

enum SaveLocation { deviceDownloads, appStorage }

extension SaveLocationX on SaveLocation {
  String get label => switch (this) {
        SaveLocation.deviceDownloads => 'Downloads',
        SaveLocation.appStorage => 'App storage',
      };
}

@immutable
class AppSettings {
  const AppSettings({
    this.theme = AppThemePreference.dark,
    this.notificationsEnabled = true,
    this.saveLocation = SaveLocation.deviceDownloads,
    this.apiBaseUrl,
  });

  final AppThemePreference theme;
  final bool notificationsEnabled;
  final SaveLocation saveLocation;

  /// Null means "use the built-in default".
  final String? apiBaseUrl;

  String get effectiveApiBaseUrl {
    final configured = apiBaseUrl;
    if (configured != null && configured.trim().isNotEmpty) {
      return normalizeBaseUrl(configured) ?? configured.trim();
    }
    return AppConfig.defaultApiBaseUrl;
  }

  bool get usesDefaultApi => apiBaseUrl == null || apiBaseUrl!.trim().isEmpty;

  AppSettings copyWith({
    AppThemePreference? theme,
    bool? notificationsEnabled,
    SaveLocation? saveLocation,
    String? apiBaseUrl,
    bool clearApiBaseUrl = false,
  }) {
    return AppSettings(
      theme: theme ?? this.theme,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      saveLocation: saveLocation ?? this.saveLocation,
      apiBaseUrl: clearApiBaseUrl ? null : (apiBaseUrl ?? this.apiBaseUrl),
    );
  }
}
