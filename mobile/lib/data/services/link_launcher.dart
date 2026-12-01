import 'package:url_launcher/url_launcher.dart';

import '../models/inspection.dart';

/// Opens official platform pages in the installed app or browser.
Future<bool> openExternalUrl(String value) async {
  final uri = Uri.tryParse(value.trim());
  if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) return false;
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

String platformOpenLabel(MediaPlatform platform) {
  return switch (platform) {
    MediaPlatform.instagram => 'Open in Instagram',
    MediaPlatform.youtube => 'Open in YouTube',
    MediaPlatform.tiktok => 'Open in TikTok',
    MediaPlatform.unsupported => 'Open link',
  };
}
