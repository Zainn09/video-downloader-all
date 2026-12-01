import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';

class SettingsRepository {
  SettingsRepository(this._preferences);

  final SharedPreferences _preferences;

  static const _themeKey = 'settings.theme';
  static const _notificationsKey = 'settings.notifications';
  static const _saveLocationKey = 'settings.save_location';
  static const _apiBaseUrlKey = 'settings.api_base_url';

  AppSettings load() {
    final themeName = _preferences.getString(_themeKey);
    final saveLocationName = _preferences.getString(_saveLocationKey);

    return AppSettings(
      theme: AppThemePreference.values.firstWhere(
        (value) => value.name == themeName,
        orElse: () => AppThemePreference.dark,
      ),
      notificationsEnabled: _preferences.getBool(_notificationsKey) ?? true,
      saveLocation: SaveLocation.values.firstWhere(
        (value) => value.name == saveLocationName,
        orElse: () => SaveLocation.deviceDownloads,
      ),
      apiBaseUrl: _preferences.getString(_apiBaseUrlKey),
    );
  }

  Future<void> save(AppSettings settings) async {
    await _preferences.setString(_themeKey, settings.theme.name);
    await _preferences.setBool(_notificationsKey, settings.notificationsEnabled);
    await _preferences.setString(_saveLocationKey, settings.saveLocation.name);
    final apiBaseUrl = settings.apiBaseUrl;
    if (apiBaseUrl == null || apiBaseUrl.trim().isEmpty) {
      await _preferences.remove(_apiBaseUrlKey);
    } else {
      await _preferences.setString(_apiBaseUrlKey, apiBaseUrl.trim());
    }
  }

  Future<void> clear() async {
    await _preferences.remove(_themeKey);
    await _preferences.remove(_notificationsKey);
    await _preferences.remove(_saveLocationKey);
    await _preferences.remove(_apiBaseUrlKey);
  }
}
