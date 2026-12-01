import 'package:flutter/foundation.dart';

import '../../core/utils/url_utils.dart';

@immutable
class SharedLink {
  const SharedLink({
    required this.url,
    required this.receivedAt,
    this.multiple = false,
  });

  final String url;
  final int receivedAt;
  final bool multiple;

  bool get isSupported => platformKeyForUrl(url) != null;

  String get host => hostLabel(url);

  factory SharedLink.fromPayload(dynamic raw) {
    if (raw is String) {
      return SharedLink(url: raw, receivedAt: DateTime.now().millisecondsSinceEpoch);
    }
    if (raw is Map) {
      final map = raw.map((key, value) => MapEntry(key.toString(), value));
      final url = map['url'];
      if (url is! String || url.trim().isEmpty) {
        throw const FormatException('Shared link payload is missing a URL.');
      }
      final received = map['receivedAt'] ?? map['received_at'];
      return SharedLink(
        url: url.trim(),
        receivedAt: received is num ? received.round() : DateTime.now().millisecondsSinceEpoch,
        multiple: map['multiple'] == true || map['multipleUrls'] == true,
      );
    }
    throw const FormatException('Unsupported shared link payload.');
  }
}
