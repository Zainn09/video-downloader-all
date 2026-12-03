import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/shared_link.dart';
import 'services/database.dart';
import 'services/history_repository.dart';
import 'services/notification_bridge.dart';
import 'services/settings_repository.dart';
import 'services/share_bridge.dart';
import 'services/storage_bridge.dart';

/// Overridden in `main` with the real instance.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden at startup.');
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository(ref.watch(sharedPreferencesProvider));
});

final shareBridgeProvider = Provider<ShareBridge>((ref) => ShareBridge());

final storageBridgeProvider = Provider<StorageBridge>((ref) => StorageBridge());

final notificationBridgeProvider = Provider<NotificationBridge>((ref) => NotificationBridge());

/// Resolves the link that launched the app (ACTION_VIEW or cold-start SEND).
final initialSharedLinkProvider = FutureProvider<SharedLink?>((ref) async {
  return ref.watch(shareBridgeProvider).initialLink();
});

final packageInfoProvider = FutureProvider<PackageInfo>((ref) => PackageInfo.fromPlatform());

final historyRepositoryProvider = FutureProvider<HistoryRepository>((ref) async {
  if (kIsWeb) {
    return WebHistoryRepository(ref.watch(sharedPreferencesProvider));
  }
  final database = await openTrioloadDatabase();
  return SqfliteHistoryRepository(database);
});
