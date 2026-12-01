import 'package:flutter/foundation.dart';

Map<String, dynamic> asMap(dynamic value) {
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  return const {};
}

List<dynamic> asList(dynamic value) => value is List ? value : const [];

String? asString(dynamic value) {
  if (value is String) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
  return null;
}

int? asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String) return int.tryParse(value);
  return null;
}

bool asBool(dynamic value, {bool fallback = false}) {
  if (value is bool) return value;
  return fallback;
}

enum MediaPlatform {
  instagram,
  youtube,
  tiktok,
  unsupported;

  static MediaPlatform fromWire(String? value) {
    return switch (value) {
      'instagram' => MediaPlatform.instagram,
      'youtube' => MediaPlatform.youtube,
      'tiktok' => MediaPlatform.tiktok,
      _ => MediaPlatform.unsupported,
    };
  }

  String get wire => name;

  String get label => switch (this) {
        MediaPlatform.instagram => 'Instagram',
        MediaPlatform.youtube => 'YouTube',
        MediaPlatform.tiktok => 'TikTok',
        MediaPlatform.unsupported => 'Unsupported',
      };
}

enum MediaContentType {
  video,
  short,
  reel,
  story,
  photoPost,
  carousel,
  videoPost,
  slideshow,
  unknown;

  static MediaContentType fromWire(String? value) {
    return switch (value) {
      'video' => MediaContentType.video,
      'short' => MediaContentType.short,
      'reel' => MediaContentType.reel,
      'story' => MediaContentType.story,
      'photo_post' => MediaContentType.photoPost,
      'carousel' => MediaContentType.carousel,
      'video_post' => MediaContentType.videoPost,
      'slideshow' => MediaContentType.slideshow,
      _ => MediaContentType.unknown,
    };
  }

  String get wire => switch (this) {
        MediaContentType.video => 'video',
        MediaContentType.short => 'short',
        MediaContentType.reel => 'reel',
        MediaContentType.story => 'story',
        MediaContentType.photoPost => 'photo_post',
        MediaContentType.carousel => 'carousel',
        MediaContentType.videoPost => 'video_post',
        MediaContentType.slideshow => 'slideshow',
        MediaContentType.unknown => 'unknown',
      };

  String get label => switch (this) {
        MediaContentType.video => 'Video',
        MediaContentType.short => 'YouTube Short',
        MediaContentType.reel => 'Reel',
        MediaContentType.story => 'Story',
        MediaContentType.photoPost => 'Photo post',
        MediaContentType.carousel => 'Carousel',
        MediaContentType.videoPost => 'Video post',
        MediaContentType.slideshow => 'Photo slideshow',
        MediaContentType.unknown => 'Unknown',
      };
}

enum ClassificationConfidence {
  verified,
  inferred,
  unknown;

  static ClassificationConfidence fromWire(String? value) {
    return switch (value) {
      'verified' => ClassificationConfidence.verified,
      'inferred' => ClassificationConfidence.inferred,
      _ => ClassificationConfidence.unknown,
    };
  }

  String get label => switch (this) {
        ClassificationConfidence.verified => 'Verified',
        ClassificationConfidence.inferred => 'Inferred',
        ClassificationConfidence.unknown => 'Unverified',
      };
}

enum AvailabilityStatus {
  available,
  metadataUnavailable,
  adapterNotConfigured,
  unsupportedContent,
  upstreamError,
  invalidUrl,
  unsupportedPlatform;

  static AvailabilityStatus fromWire(String? value) {
    return switch (value) {
      'available' => AvailabilityStatus.available,
      'metadata_unavailable' => AvailabilityStatus.metadataUnavailable,
      'adapter_not_configured' => AvailabilityStatus.adapterNotConfigured,
      'unsupported_content' => AvailabilityStatus.unsupportedContent,
      'upstream_error' => AvailabilityStatus.upstreamError,
      'invalid_url' => AvailabilityStatus.invalidUrl,
      'unsupported_platform' => AvailabilityStatus.unsupportedPlatform,
      _ => AvailabilityStatus.metadataUnavailable,
    };
  }

  bool get isSuccess => this == AvailabilityStatus.available;
  bool get isBlocking => this == AvailabilityStatus.invalidUrl || this == AvailabilityStatus.unsupportedPlatform;
}

enum SavingMethod {
  none,
  directFile,
  openExternal;

  static SavingMethod fromWire(String? value) {
    return switch (value) {
      'direct_file' => SavingMethod.directFile,
      'open_external' => SavingMethod.openExternal,
      _ => SavingMethod.none,
    };
  }
}

@immutable
class UrlHint {
  const UrlHint({required this.slug, required this.label, required this.note});

  final String slug;
  final String label;
  final String note;

  factory UrlHint.fromJson(dynamic raw) {
    final json = asMap(raw);
    return UrlHint(
      slug: asString(json['slug']) ?? 'hint',
      label: asString(json['label']) ?? 'Link hint',
      note: asString(json['note']) ?? 'This is a structural hint, not a verified classification.',
    );
  }
}

@immutable
class MediaItem {
  const MediaItem({
    required this.id,
    required this.kind,
    required this.label,
    this.url,
    this.mimeType,
    this.width,
    this.height,
    this.sizeBytes,
    this.downloadable = false,
    this.note,
  });

  final String id;
  final String kind;
  final String label;
  final String? url;
  final String? mimeType;
  final int? width;
  final int? height;
  final int? sizeBytes;
  final bool downloadable;
  final String? note;

  factory MediaItem.fromJson(dynamic raw) {
    final json = asMap(raw);
    return MediaItem(
      id: asString(json['id']) ?? 'media',
      kind: asString(json['kind']) ?? 'image',
      label: asString(json['label']) ?? 'Media',
      url: asString(json['url']),
      mimeType: asString(json['mime_type']),
      width: asInt(json['width']),
      height: asInt(json['height']),
      sizeBytes: asInt(json['size_bytes']),
      downloadable: asBool(json['downloadable']),
      note: asString(json['note']),
    );
  }
}

@immutable
class MediaMetadata {
  const MediaMetadata({
    this.title,
    this.description,
    this.author,
    this.authorUrl,
    this.thumbnailUrl,
    this.durationSeconds,
    this.publishedAt,
    required this.providerName,
    this.providerUrl,
    required this.sourceUrl,
    this.media = const [],
  });

  final String? title;
  final String? description;
  final String? author;
  final String? authorUrl;
  final String? thumbnailUrl;
  final int? durationSeconds;
  final String? publishedAt;
  final String providerName;
  final String? providerUrl;
  final String sourceUrl;
  final List<MediaItem> media;

  factory MediaMetadata.fromJson(Map<String, dynamic> json) {
    return MediaMetadata(
      title: asString(json['title']),
      description: asString(json['description']),
      author: asString(json['author']),
      authorUrl: asString(json['author_url']),
      thumbnailUrl: asString(json['thumbnail_url']),
      durationSeconds: asInt(json['duration_seconds']),
      publishedAt: asString(json['published_at']),
      providerName: asString(json['provider_name']) ?? 'Platform',
      providerUrl: asString(json['provider_url']),
      sourceUrl: asString(json['source_url']) ?? '',
      media: asList(json['media']).map(MediaItem.fromJson).toList(growable: false),
    );
  }
}

@immutable
class ContentClassification {
  const ContentClassification({
    required this.contentType,
    required this.label,
    required this.confidence,
    required this.reason,
    this.urlHint,
  });

  final MediaContentType contentType;
  final String label;
  final ClassificationConfidence confidence;
  final String reason;
  final UrlHint? urlHint;

  bool get isUnknown => contentType == MediaContentType.unknown;

  factory ContentClassification.fromJson(dynamic raw) {
    final json = asMap(raw);
    return ContentClassification(
      contentType: MediaContentType.fromWire(asString(json['content_type'])),
      label: asString(json['label']) ?? 'Unknown',
      confidence: ClassificationConfidence.fromWire(asString(json['confidence'])),
      reason: asString(json['reason']) ?? 'No reliable classification is available.',
      urlHint: json['url_hint'] == null ? null : UrlHint.fromJson(json['url_hint']),
    );
  }
}

@immutable
class Availability {
  const Availability({required this.status, required this.message});

  final AvailabilityStatus status;
  final String message;

  factory Availability.fromJson(dynamic raw) {
    final json = asMap(raw);
    return Availability(
      status: AvailabilityStatus.fromWire(asString(json['state'])),
      message: asString(json['message']) ?? 'Availability is unknown.',
    );
  }
}

@immutable
class SavingCapability {
  const SavingCapability({
    required this.fileDownloadSupported,
    required this.method,
    required this.formats,
    required this.message,
    this.officialOpenUrl,
  });

  final bool fileDownloadSupported;
  final SavingMethod method;
  final List<String> formats;
  final String message;
  final String? officialOpenUrl;

  bool get canOpenExternal => method == SavingMethod.openExternal && officialOpenUrl != null;

  factory SavingCapability.fromJson(dynamic raw) {
    final json = asMap(raw);
    return SavingCapability(
      fileDownloadSupported: asBool(json['file_download_supported']),
      method: SavingMethod.fromWire(asString(json['method'])),
      formats: asList(json['formats']).whereType<String>().toList(growable: false),
      message: asString(json['message']) ?? 'No permitted saving action is available.',
      officialOpenUrl: asString(json['official_open_url']),
    );
  }
}

@immutable
class AdapterInfo {
  const AdapterInfo({
    required this.platform,
    required this.displayName,
    required this.configured,
    required this.integration,
    required this.notes,
  });

  final MediaPlatform platform;
  final String displayName;
  final bool configured;
  final String integration;
  final List<String> notes;

  factory AdapterInfo.fromJson(dynamic raw) {
    final json = asMap(raw);
    return AdapterInfo(
      platform: MediaPlatform.fromWire(asString(json['platform'])),
      displayName: asString(json['display_name']) ?? 'Platform',
      configured: asBool(json['configured']),
      integration: asString(json['integration']) ?? 'none',
      notes: asList(json['notes']).whereType<String>().toList(growable: false),
    );
  }
}

@immutable
class Inspection {
  const Inspection({
    required this.requestId,
    required this.mode,
    required this.inputUrl,
    required this.valid,
    required this.supportedPlatform,
    required this.platform,
    required this.platformName,
    required this.adapter,
    required this.content,
    required this.availability,
    required this.saving,
    this.normalizedUrl,
    this.metadata,
    this.warnings = const [],
  });

  final String requestId;
  final String mode;
  final String inputUrl;
  final String? normalizedUrl;
  final bool valid;
  final bool supportedPlatform;
  final MediaPlatform platform;
  final String platformName;
  final AdapterInfo adapter;
  final ContentClassification content;
  final MediaMetadata? metadata;
  final Availability availability;
  final SavingCapability saving;
  final List<String> warnings;

  String get canonicalUrl => (normalizedUrl?.isNotEmpty ?? false) ? normalizedUrl! : inputUrl;

  bool get canPreview => valid && supportedPlatform;

  bool get isUnavailable => availability.status.isBlocking;

  factory Inspection.fromJson(Map<String, dynamic> json) {
    return Inspection(
      requestId: asString(json['request_id']) ?? '',
      mode: asString(json['mode']) ?? 'detect',
      inputUrl: asString(json['input_url']) ?? '',
      normalizedUrl: asString(json['normalized_url']),
      valid: asBool(json['valid']),
      supportedPlatform: asBool(json['supported_platform']),
      platform: MediaPlatform.fromWire(asString(json['platform'])),
      platformName: asString(json['platform_name']) ?? 'Unsupported',
      adapter: AdapterInfo.fromJson(json['adapter']),
      content: ContentClassification.fromJson(json['content']),
      metadata: json['metadata'] == null ? null : MediaMetadata.fromJson(asMap(json['metadata'])),
      availability: Availability.fromJson(json['availability']),
      saving: SavingCapability.fromJson(json['saving']),
      warnings: asList(json['warnings']).whereType<String>().toList(growable: false),
    );
  }
}
