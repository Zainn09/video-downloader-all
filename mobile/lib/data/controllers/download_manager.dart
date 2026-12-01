import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/utils/url_utils.dart';
import '../models/app_settings.dart';
import '../models/download_task.dart';
import '../models/history_entry.dart';
import '../models/inspection.dart';
import '../models/save_result.dart';
import '../providers.dart';
import 'history_controller.dart';
import 'settings_controller.dart';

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

    http.Client? client;
    File? target;
    IOSink? sink;
    var cancelled = false;

    try {
      _update(id, (task) => task.copyWith(status: DownloadStatus.downloading, error: null, note: null));
      client = http.Client();
      _clients[id] = client;

      final request = http.Request('GET', Uri.parse(initial.url));
      request.headers['User-Agent'] = 'Trioload-Android/1.0';
      request.headers['Accept'] = '*/*';

      final response = await client.send(request).timeout(const Duration(seconds: 30));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw DownloadException('The file server returned HTTP ${response.statusCode}.');
      }
      if (response.contentLength != null && response.contentLength! > _maxBytes) {
        throw const DownloadException('This file is larger than the 4 GB download limit.');
      }

      final documents = await getApplicationDocumentsDirectory();
      final directory = Directory(p.join(documents.path, 'Trioload', 'downloads'));
      await directory.create(recursive: true);
      target = await _uniqueFile(directory, initial.fileName);

      final total = response.contentLength ?? initial.totalBytes;
      _update(
        id,
        (task) => task.copyWith(
          fileName: p.basename(target!.path),
          totalBytes: total,
          receivedBytes: 0,
        ),
      );

      sink = target.openWrite();
      var received = 0;
      var lastEmit = DateTime.now();

      await for (final chunk in response.stream) {
        if (_cancelled.contains(id)) {
          cancelled = true;
          break;
        }
        received += chunk.length;
        if (received > _maxBytes) {
          throw const DownloadException('This file is larger than the 4 GB download limit.');
        }
        sink.add(chunk);
        final now = DateTime.now();
        if (now.difference(lastEmit).inMilliseconds >= 180) {
          lastEmit = now;
          _update(id, (task) => task.copyWith(receivedBytes: received));
        }
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (cancelled) {
        await _deleteQuietly(target);
        _update(
          id,
          (task) => task.copyWith(status: DownloadStatus.cancelled, error: null, receivedBytes: received),
        );
        return;
      }

      final settings = ref.read(settingsProvider);
      var location = target.path;
      var note = settings.saveLocation == SaveLocation.deviceDownloads
          ? null
          : 'Saved inside Trioload storage. Open it from History.';
      var savedToDownloads = false;

      if (settings.saveLocation == SaveLocation.deviceDownloads) {
        try {
          final saved = await ref.read(storageBridgeProvider).publishToDownloads(
                path: target.path,
                displayName: p.basename(target.path),
                mimeType: initial.mimeType ?? 'application/octet-stream',
              );
          location = saved.location;
          savedToDownloads = true;
          if (saved.isContentUri) {
            await _deleteQuietly(target);
          }
        } catch (_) {
          note = 'The Downloads folder was unavailable. A copy was kept in Trioload storage.';
        }
      }

      _update(
        id,
        (task) => task.copyWith(
          status: DownloadStatus.completed,
          receivedBytes: received,
          totalBytes: received,
          location: location,
          fileName: p.basename(target!.path),
          note: note,
        ),
      );

      final completed = _find(id);
      if (completed != null) {
        await _recordHistory(completed);
        if (settings.notificationsEnabled) {
          unawaited(
            ref.read(notificationBridgeProvider).showDownloadResult(
                  title: 'Download complete',
                  message: savedToDownloads
                      ? '${completed.fileName} was saved to your Downloads folder.'
                      : '${completed.fileName} was saved inside Trioload.',
                  success: true,
                ),
          );
        }
      }
    } catch (error) {
      if (_cancelled.contains(id)) {
        await _deleteQuietly(target);
        _update(
          id,
          (task) => task.copyWith(status: DownloadStatus.cancelled, error: null, note: null),
        );
      } else {
        final message = _friendlyError(error);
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
      if (sink != null) {
        try {
          await sink.close();
        } catch (_) {
          // Ignore a secondary close failure.
        }
      }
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

  Future<File> _uniqueFile(Directory directory, String fileName) async {
    final base = p.basenameWithoutExtension(fileName);
    final extension = p.extension(fileName);
    var candidate = File(p.join(directory.path, fileName));
    var index = 1;
    while (await candidate.exists()) {
      candidate = File(p.join(directory.path, '$base ($index)$extension'));
      index++;
    }
    return candidate;
  }

  Future<void> _deleteQuietly(File? file) async {
    if (file == null) return;
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Best effort cleanup.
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

  String _friendlyError(Object error) {
    if (error is DownloadException) return error.message;
    if (error is TimeoutException) return 'The download timed out. Try again.';
    if (error is SocketException || error is http.ClientException) {
      return 'The connection was interrupted. Check your network and retry.';
    }
    if (error is FileSystemException) return 'The file could not be written to storage.';
    return 'The download failed. Try again.';
  }
}

class DownloadException implements Exception {
  const DownloadException(this.message);
  final String message;

  @override
  String toString() => message;
}
