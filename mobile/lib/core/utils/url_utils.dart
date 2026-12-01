final RegExp _urlPattern = RegExp(r'https?://[^\s<>"'']+', caseSensitive: false);
const String _trailingJunk = '.,;:!?)]}>';

/// Extracts the first http(s) URL from arbitrary shared text.
String? extractFirstUrl(String input) {
  final match = _urlPattern.firstMatch(input.trim());
  if (match == null) return null;
  var value = match.group(0)!;
  while (value.isNotEmpty && _trailingJunk.contains(value[value.length - 1])) {
    value = value.substring(0, value.length - 1);
  }
  return value.isEmpty ? null : value;
}

bool isHttpUrl(String value) {
  final uri = Uri.tryParse(value.trim());
  if (uri == null) return false;
  if (uri.scheme != 'http' && uri.scheme != 'https') return false;
  if (uri.host.isEmpty || !uri.host.contains('.')) return false;
  if (uri.userInfo.isNotEmpty) return false;
  return true;
}

bool hostMatches(String host, String domain) {
  final normalizedHost = host.toLowerCase().replaceAll(RegExp(r'\.$'), '');
  final normalizedDomain = domain.toLowerCase();
  return normalizedHost == normalizedDomain || normalizedHost.endsWith('.$normalizedDomain');
}

const Map<String, String> _supportedDomains = {
  'instagram.com': 'instagram',
  'youtube.com': 'youtube',
  'youtu.be': 'youtube',
  'youtube-nocookie.com': 'youtube',
  'tiktok.com': 'tiktok',
};

/// Returns `instagram`, `youtube`, `tiktok`, or null.
String? platformKeyForHost(String host) {
  for (final entry in _supportedDomains.entries) {
    if (hostMatches(host, entry.key)) return entry.value;
  }
  return null;
}

String? platformKeyForUrl(String value) {
  final uri = Uri.tryParse(value.trim());
  if (uri == null) return null;
  return platformKeyForHost(uri.host);
}

String hostLabel(String value) {
  final uri = Uri.tryParse(value.trim());
  if (uri == null || uri.host.isEmpty) return value;
  return uri.host.replaceFirst(RegExp(r'^www\.'), '');
}

String truncateMiddle(String value, {int max = 56}) {
  if (value.length <= max) return value;
  final half = (max - 3) ~/ 2;
  return '${value.substring(0, half)}…${value.substring(value.length - half)}';
}

/// Normalises a base URL entered in Settings.
String? normalizeBaseUrl(String raw) {
  var value = raw.trim();
  if (value.isEmpty) return null;
  if (!value.contains('://')) value = 'http://$value';
  final uri = Uri.tryParse(value);
  if (uri == null) return null;
  if (uri.scheme != 'http' && uri.scheme != 'https') return null;
  if (uri.host.isEmpty) return null;
  var result = uri.toString();
  while (result.endsWith('/')) {
    result = result.substring(0, result.length - 1);
  }
  return result;
}

String filenameFromUrl(String url, {String? mimeType}) {
  final uri = Uri.tryParse(url);
  var name = uri?.pathSegments.isNotEmpty == true ? uri!.pathSegments.last : '';
  name = Uri.decodeComponent(name);
  name = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
  if (name.isEmpty) {
    name = 'trioload_${DateTime.now().millisecondsSinceEpoch}';
  }
  if (!name.contains('.')) {
    name += _extensionForMime(mimeType ?? '');
  }
  if (name.length > 120) {
    final dot = name.lastIndexOf('.');
    final extension = dot > 0 ? name.substring(dot) : '';
    name = name.substring(0, 120 - extension.length) + extension;
  }
  return name;
}

String _extensionForMime(String mimeType) {
  final normalized = mimeType.toLowerCase();
  if (normalized.contains('mp4')) return '.mp4';
  if (normalized.contains('webm')) return '.webm';
  if (normalized.contains('jpeg')) return '.jpg';
  if (normalized.contains('png')) return '.png';
  if (normalized.contains('webp')) return '.webp';
  if (normalized.contains('gif')) return '.gif';
  if (normalized.contains('audio')) return '.m4a';
  return '.bin';
}
