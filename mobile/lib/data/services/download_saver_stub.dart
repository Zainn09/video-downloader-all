import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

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
  final uri = Uri.tryParse(url.trim());
  if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
    throw const DownloadException('The file link is invalid.');
  }
  final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!opened) {
    throw const DownloadException('Your browser could not open the authorised file link.');
  }
  return DownloadOutcome(
    cancelled: false,
    receivedBytes: initialTotalBytes ?? 0,
    fileName: fileName,
    note: 'Opened the authorised file link in your browser to save.',
    savedToDownloads: true,
  );
}

String mapDownloadError(Object error) {
  if (error is DownloadException) return error.message;
  if (error is http.ClientException) {
    return 'The connection was interrupted. Check your network and retry.';
  }
  return 'The download failed. Try again.';
}
