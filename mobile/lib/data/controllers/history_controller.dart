import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/history_entry.dart';
import '../models/inspection.dart';
import '../providers.dart';

final historyControllerProvider =
    AsyncNotifierProvider<HistoryController, List<HistoryEntry>>(HistoryController.new);

final recentActivityProvider = Provider<AsyncValue<List<HistoryEntry>>>((ref) {
  return ref.watch(historyControllerProvider).whenData((entries) => entries.take(4).toList(growable: false));
});

class HistoryController extends AsyncNotifier<List<HistoryEntry>> {
  @override
  Future<List<HistoryEntry>> build() async {
    final repository = await ref.watch(historyRepositoryProvider.future);
    return repository.list();
  }

  Future<void> refresh() async {
    final repository = await ref.read(historyRepositoryProvider.future);
    final entries = await repository.list();
    state = AsyncData(entries);
  }

  Future<void> add(HistoryEntry entry) async {
    final repository = await ref.read(historyRepositoryProvider.future);
    final saved = await repository.insert(entry);
    final current = state.valueOrNull ?? const <HistoryEntry>[];
    state = AsyncData([saved, ...current]);
  }

  Future<void> recordExternal(Inspection inspection) async {
    final metadata = inspection.metadata;
    await add(
      HistoryEntry(
        sourceUrl: inspection.canonicalUrl,
        platform: inspection.platform,
        contentType: inspection.content.label,
        kind: HistoryKind.external,
        savedAt: DateTime.now(),
        title: metadata?.title ?? 'Opened ${inspection.platform.label} link',
        thumbnailUrl: metadata?.thumbnailUrl,
        status: 'opened',
      ),
    );
  }

  Future<void> deleteEntry(HistoryEntry entry) async {
    if (entry.hasFile) {
      try {
        await ref.read(storageBridgeProvider).deleteLocation(entry.location!);
      } catch (_) {
        // The row is still removed so the user can clear stale history.
      }
    }
    final id = entry.id;
    if (id != null) {
      final repository = await ref.read(historyRepositoryProvider.future);
      await repository.delete(id);
    }
    final current = state.valueOrNull ?? const <HistoryEntry>[];
    state = AsyncData(current.where((item) => item.id != entry.id).toList(growable: false));
  }

  Future<void> clearAll() async {
    final current = state.valueOrNull ?? const <HistoryEntry>[];
    final storage = ref.read(storageBridgeProvider);
    for (final entry in current) {
      if (!entry.hasFile) continue;
      try {
        await storage.deleteLocation(entry.location!);
      } catch (_) {
        // Best effort; clearing history should not get stuck on one file.
      }
    }
    final repository = await ref.read(historyRepositoryProvider.future);
    await repository.clear();
    state = const AsyncData([]);
  }
}
