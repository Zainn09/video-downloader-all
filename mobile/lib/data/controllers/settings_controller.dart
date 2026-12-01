import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/url_utils.dart';
import '../models/app_settings.dart';
import '../providers.dart';
import '../services/api_client.dart';

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

final apiClientProvider = Provider<ApiClient>((ref) {
  final settings = ref.watch(settingsProvider);
  final client = ApiClient(baseUrl: settings.effectiveApiBaseUrl);
  ref.onDispose(client.close);
  return client;
});

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    return ref.watch(settingsRepositoryProvider).load();
  }

  void updateTheme(AppThemePreference theme) {
    _commit(state.copyWith(theme: theme));
  }

  void updateNotifications(bool enabled) {
    _commit(state.copyWith(notificationsEnabled: enabled));
  }

  void updateSaveLocation(SaveLocation location) {
    _commit(state.copyWith(saveLocation: location));
  }

  /// Returns an error message, or null when the value was saved.
  String? updateApiBaseUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      _commit(state.copyWith(clearApiBaseUrl: true));
      return null;
    }
    final normalized = normalizeBaseUrl(trimmed);
    if (normalized == null) {
      return 'Enter a valid http or https server address.';
    }
    _commit(state.copyWith(apiBaseUrl: normalized));
    return null;
  }

  void resetApiBaseUrl() {
    _commit(state.copyWith(clearApiBaseUrl: true));
  }

  void _commit(AppSettings next) {
    state = next;
    unawaited(ref.read(settingsRepositoryProvider).save(next));
  }
}
