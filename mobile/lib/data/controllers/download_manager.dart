import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../core/utils/url_utils.dart';
import '../models/download_task.dart';
import '../models/history_entry.dart';
import '../models/inspection.dart';
import '../models/save_result.dart';
import '../providers.dart';
import '../services/download_saver_stub.dart'
    if (dart.library.io) '../services/download_saver_io.dart' as saver;
import '../services/download_saver_types.dart';
import 'history_controller.dart';
import 'settings_controller.dart';

export '../services/download_saver_types.dart' show DownloadException;

final downloadManagerProvider =
    NotifierProvider<DownloadManager, List<DownloadTask>>(DownloadManager.new);

/// Downloads only files that the backend explicitly marks as authorised
/// direct downloads. The UI never passes arbitrary user URLs here.
class DownloadManager extends Notifier<List<DownloadTask>> {
  final Map<String, http.Client> _clients = {};
  final Set<String> _running = {};
  final Set<String> _cancelled = {};

  static const int _maxBytes = 4 * 1024 * 1024 * 1024;

  @override
  List<DownloadTask> build() {
    ref.onDispose(() {
      for (final client in _clients.values) {
        client.close();
      }
      _clients.clear();
    });
    return const [];
  }

  Future<String> startFromAction({
    required SaveAction action,
    required Inspection inspection,
  }) async {
    final mimeType = action.mimeType;
    final fileName = _safeFileName(
      action.filename ?? filenameFromUrl(action.url, mimeType: mimeType),
      mimeType,
    );
    final task = DownloadTask(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: inspection.metadata?.title ?? fileName,
      fileName: fileName,
      url: action.url,
      platform: inspection.platform,
      contentType: inspection.content.label,
      sourceUrl: inspection.canonicalUrl,
      createdAt: DateTime.now(),
      mimeType: mimeType,
      thumbnailUrl: inspection.metadata?.thumbnailUrl,
      totalBytes: action.sizeBytes,
    );
    state = [task, ...state];

    if (ref.read(settingsProvider).notificationsEnabled) {
      unawaited(ref.read(notificationBridgeProvider).requestPermission());
    }
    unawaited(_run(task.id));
    return task.id;
  }

  void cancel(String id) {
    final task = _find(id);
    if (task == null || !task.status.isActive) return;
    _cancelled.add(id);
    _clients[id]?.close();
    _update(id, (item) => item.copyWith(status: DownloadStatus.cancelled, error: null, note: null));
  }

  void retry(String id) {
    final task = _find(id);
    if (task == null) return;
    _cancelled.remove(id);
    _update(
      id,
      (item) => item.copyWith(
        status: DownloadStatus.queued,
        error: null,
        note: null,
        receivedBytes: 0,
      ),
    );
    unawaited(_run(id));
  }

  void remove(String id) {
    final task = _find(id);
    if (task != null && task.status.isActive) {
      cancel(id);
    }
    state = state.where((item) => item.id != id).toList(growable: false);
  }

  void clearFinished() {
    state = state.where((task) => task.status.isActive).toList(growable: false);
  }

  DownloadTask? _find(String id) {
    for (final task in state) {
      if (task.id == id) return task;
    }
    return null;
  }

  void _update(String id, DownloadTask Function(DownloadTask task) change) {
    state = [
      for (final task in state)
        if (task.id == id) change(task) else task,
    ];
  }

  Future<void> _run(String id) async {
    if (_running.contains(id)) return;
    final initial = _find(id);
    if (initial == null) return;
    _running.add(id);

    try {
      _update(id, (task) => task.copyWith(status: DownloadStatus.downloading, error: null, note: null));
      final settings = ref.read(settingsProvider);

      final outcome = await saver.executeDownload(
        url: initial.url,
        fileName: initial.fileName,
        initialTotalBytes: initial.totalBytes,
        mimeType: initial.mimeType,
        saveLocation: settings.saveLocation,
        storageBridge: ref.read(storageBridgeProvider),
        maxBytes: _maxBytes,
        isCancelled: () => _cancelled.contains(id),
        registerClient: (client) => _clients[id] = client,
        onProgress: ({String? fileName, int? totalBytes, required int receivedBytes}) {
          _update(
            id,
            (task) => task.copyWith(
              fileName: fileName ?? task.fileName,
              totalBytes: totalBytes ?? task.totalBytes,
              receivedBytes: receivedBytes,
            ),
          );
        },
      );

      if (outcome.cancelled) {
        _update(
          id,
          (task) => task.copyWith(
            status: DownloadStatus.cancelled,
            error: null,
            receivedBytes: outcome.receivedBytes,
          ),
        );
        return;
      }

      _update(
        id,
        (task) => task.copyWith(
          status: DownloadStatus.completed,
          receivedBytes: outcome.receivedBytes,
          totalBytes: outcome.receivedBytes,
          location: outcome.location,
          fileName: outcome.fileName ?? task.fileName,
          note: outcome.note,
        ),
      );

      final completed = _find(id);
      if (completed != null) {
        await _recordHistory(completed);
        if (settings.notificationsEnabled) {
          unawaited(
            ref.read(notificationBridgeProvider).showDownloadResult(
                  title: 'Download complete',
                  message: outcome.savedToDownloads
                      ? '${completed.fileName} was saved to your Downloads folder.'
                      : '${completed.fileName} was saved inside Trioload.',
                  success: true,
                ),
          );
        }
      }
    } catch (error) {
      if (_cancelled.contains(id)) {
        _update(
          id,
          (task) => task.copyWith(status: DownloadStatus.cancelled, error: null, note: null),
        );
      } else {
        final message = saver.mapDownloadError(error);
        _update(
          id,
          (task) => task.copyWith(
            status: DownloadStatus.failed,
            error: message,
            note: null,
          ),
        );
        if (ref.read(settingsProvider).notificationsEnabled) {
          unawaited(
            ref.read(notificationBridgeProvider).showDownloadResult(
                  title: 'Download failed',
                  message: message,
                  success: false,
                ),
          );
        }
      }
    } finally {
      _clients.remove(id)?.close();
      _running.remove(id);
      _cancelled.remove(id);
    }
  }

  Future<void> _recordHistory(DownloadTask task) async {
    try {
      await ref.read(historyControllerProvider.notifier).add(
            HistoryEntry(
              sourceUrl: task.sourceUrl,
              platform: task.platform,
              contentType: task.contentType,
              kind: HistoryKind.download,
              savedAt: DateTime.now(),
              title: task.title,
              thumbnailUrl: task.thumbnailUrl,
              fileName: task.fileName,
              location: task.location,
              mimeType: task.mimeType,
              sizeBytes: task.receivedBytes > 0 ? task.receivedBytes : task.totalBytes,
              status: 'saved',
            ),
          );
    } catch (_) {
      _update(
        task.id,
        (item) => item.copyWith(note: 'The file was saved, but history could not be updated.'),
      );
    }
  }

  String _safeFileName(String value, String? mimeType) {
    var name = value.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    if (name.isEmpty) name = 'trioload_${DateTime.now().millisecondsSinceEpoch}';
    if (!name.contains('.')) {
      name += filenameFromUrl('filename${mimeType ?? ''}', mimeType: mimeType).replaceFirst('filename', '');
    }
    return name;
  }
}
