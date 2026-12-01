import 'package:flutter/foundation.dart';

import 'inspection.dart';

enum HistoryKind {
  download,
  external;

  static HistoryKind fromWire(String? value) => value == 'external' ? HistoryKind.external : HistoryKind.download;

  String get wire => name;
}

@immutable
class HistoryEntry {
  const HistoryEntry({
    this.id,
    required this.sourceUrl,
    required this.platform,
    required this.contentType,
    required this.kind,
    required this.savedAt,
    this.title,
    this.thumbnailUrl,
    this.fileName,
    this.location,
    this.mimeType,
    this.sizeBytes,
    this.status = 'saved',
  });

  final int? id;
  final String sourceUrl;
  final MediaPlatform platform;
  final String contentType;
  final HistoryKind kind;
  final DateTime savedAt;
  final String? title;
  final String? thumbnailUrl;
  final String? fileName;
  final String? location;
  final String? mimeType;
  final int? sizeBytes;
  final String status;

  bool get isDownload => kind == HistoryKind.download;
  bool get hasFile => isDownload && location != null && location!.isNotEmpty;

  String get displayTitle {
    final value = title?.trim();
    if (value != null && value.isNotEmpty) return value;
    final file = fileName?.trim();
    if (file != null && file.isNotEmpty) return file;
    return 'Shared ${platform.label} link';
  }

  HistoryEntry copyWith({int? id}) => HistoryEntry(
        id: id ?? this.id,
        sourceUrl: sourceUrl,
        platform: platform,
        contentType: contentType,
        kind: kind,
        savedAt: savedAt,
        title: title,
        thumbnailUrl: thumbnailUrl,
        fileName: fileName,
        location: location,
        mimeType: mimeType,
        sizeBytes: sizeBytes,
        status: status,
      );

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'source_url': sourceUrl,
      'platform': platform.wire,
      'content_type': contentType,
      'title': title,
      'thumbnail_url': thumbnailUrl,
      'file_name': fileName,
      'location': location,
      'mime_type': mimeType,
      'size_bytes': sizeBytes,
      'saved_at': savedAt.toUtc().toIso8601String(),
      'kind': kind.wire,
      'status': status,
    };
  }

  factory HistoryEntry.fromMap(Map<String, Object?> map) {
    final rawDate = map['saved_at'];
    return HistoryEntry(
      id: map['id'] is int ? map['id'] as int : int.tryParse('${map['id']}'),
      sourceUrl: '${map['source_url'] ?? ''}',
      platform: MediaPlatform.fromWire(map['platform'] as String?),
      contentType: '${map['content_type'] ?? 'Unknown'}',
      kind: HistoryKind.fromWire(map['kind'] as String?),
      savedAt: DateTime.tryParse('$rawDate')?.toLocal() ?? DateTime.now(),
      title: map['title'] as String?,
      thumbnailUrl: map['thumbnail_url'] as String?,
      fileName: map['file_name'] as String?,
      location: map['location'] as String?,
      mimeType: map['mime_type'] as String?,
      sizeBytes: map['size_bytes'] is int ? map['size_bytes'] as int : int.tryParse('${map['size_bytes']}'),
      status: '${map['status'] ?? 'saved'}',
    );
  }
}
