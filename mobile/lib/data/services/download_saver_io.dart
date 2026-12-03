import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/app_settings.dart';
import 'download_saver_types.dart';
import 'storage_bridge.dart';

Future<DownloadOutcome> executeDownload({
  required String url,
  required String fileName,
  required int? initialTotalBytes,
  required String? mimeType,
  required SaveLocation saveLocation,
  required StorageBridge storageBridge,
  required int maxBytes,
  required bool Function() isCancelled,
  required void Function(http.Client client) registerClient,
  required void Function({String? fileName, int? totalBytes, required int receivedBytes}) onProgress,
}) async {
  final client = http.Client();
  registerClient(client);

  File? target;
  IOSink? sink;
  var cancelled = false;

  try {
    final request = http.Request('GET', Uri.parse(url));
    request.headers['User-Agent'] = 'Trioload-Android/1.0';
    request.headers['Accept'] = '*/*';

    final response = await client.send(request).timeout(const Duration(seconds: 30));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw DownloadException('The file server returned HTTP ${response.statusCode}.');
    }
    if (response.contentLength != null && response.contentLength! > maxBytes) {
      throw const DownloadException('This file is larger than the 4 GB download limit.');
    }

    final documents = await getApplicationDocumentsDirectory();
    final directory = Directory(p.join(documents.path, 'Trioload', 'downloads'));
    await directory.create(recursive: true);
    target = await _uniqueFile(directory, fileName);

    final total = response.contentLength ?? initialTotalBytes;
    final resolvedName = p.basename(target.path);
    onProgress(fileName: resolvedName, totalBytes: total, receivedBytes: 0);

    sink = target.openWrite();
    var received = 0;
    var lastEmit = DateTime.now();

    await for (final chunk in response.stream) {
      if (isCancelled()) {
        cancelled = true;
        break;
      }
      received += chunk.length;
      if (received > maxBytes) {
        throw const DownloadException('This file is larger than the 4 GB download limit.');
      }
      sink.add(chunk);
      final now = DateTime.now();
      if (now.difference(lastEmit).inMilliseconds >= 180) {
        lastEmit = now;
        onProgress(receivedBytes: received);
      }
    }

    await sink.flush();
    await sink.close();
    sink = null;

    if (cancelled) {
      await _deleteQuietly(target);
      return DownloadOutcome(cancelled: true, receivedBytes: received);
    }

    var location = target.path;
    var note = saveLocation == SaveLocation.deviceDownloads
        ? null
        : 'Saved inside Trioload storage. Open it from History.';
    var savedToDownloads = false;

    if (saveLocation == SaveLocation.deviceDownloads) {
      try {
        final saved = await storageBridge.publishToDownloads(
          path: target.path,
          displayName: resolvedName,
          mimeType: mimeType ?? 'application/octet-stream',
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

    return DownloadOutcome(
      cancelled: false,
      receivedBytes: received,
      fileName: resolvedName,
      location: location,
      note: note,
      savedToDownloads: savedToDownloads,
    );
  } catch (error) {
    if (isCancelled()) {
      await _deleteQuietly(target);
      return const DownloadOutcome(cancelled: true);
    }
    rethrow;
  } finally {
    if (sink != null) {
      try {
        await sink.close();
      } catch (_) {
        // Ignore a secondary close failure.
      }
    }
  }
}

String mapDownloadError(Object error) {
  if (error is DownloadException) return error.message;
  if (error is TimeoutException) return 'The download timed out. Try again.';
  if (error is SocketException || error is http.ClientException) {
    return 'The connection was interrupted. Check your network and retry.';
  }
  if (error is FileSystemException) return 'The file could not be written to storage.';
  return 'The download failed. Try again.';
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
