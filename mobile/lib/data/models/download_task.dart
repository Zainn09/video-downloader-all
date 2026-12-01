import 'package:flutter/foundation.dart';

import 'inspection.dart';

enum DownloadStatus { queued, downloading, completed, failed, cancelled }

extension DownloadStatusX on DownloadStatus {
  String get label => switch (this) {
        DownloadStatus.queued => 'Queued',
        DownloadStatus.downloading => 'Downloading',
        DownloadStatus.completed => 'Saved',
        DownloadStatus.failed => 'Failed',
        DownloadStatus.cancelled => 'Cancelled',
      };

  bool get isActive => this == DownloadStatus.queued || this == DownloadStatus.downloading;
  bool get isFinished => this == DownloadStatus.completed || this == DownloadStatus.failed || this == DownloadStatus.cancelled;
}

@immutable
class DownloadTask {
  const DownloadTask({
    required this.id,
    required this.title,
    required this.fileName,
    required this.url,
    required this.platform,
    required this.contentType,
    required this.sourceUrl,
    required this.createdAt,
    this.mimeType,
    this.thumbnailUrl,
    this.totalBytes,
    this.receivedBytes = 0,
    this.status = DownloadStatus.queued,
    this.error,
    this.location,
    this.note,
  });

  final String id;
  final String title;
  final String fileName;
  final String url;
  final MediaPlatform platform;
  final String contentType;
  final String sourceUrl;
  final DateTime createdAt;
  final String? mimeType;
  final String? thumbnailUrl;
  final int? totalBytes;
  final int receivedBytes;
  final DownloadStatus status;
  final String? error;
  final String? location;
  final String? note;

  double get progress {
    final total = totalBytes;
    if (total == null || total <= 0) return status == DownloadStatus.completed ? 1 : 0;
    return (receivedBytes / total).clamp(0, 1);
  }

  DownloadTask copyWith({
    String? title,
    String? fileName,
    int? totalBytes,
    int? receivedBytes,
    DownloadStatus? status,
    Object? error = _sentinel,
    Object? location = _sentinel,
    Object? note = _sentinel,
  }) {
    return DownloadTask(
      id: id,
      title: title ?? this.title,
      fileName: fileName ?? this.fileName,
      url: url,
      platform: platform,
      contentType: contentType,
      sourceUrl: sourceUrl,
      createdAt: createdAt,
      mimeType: mimeType,
      thumbnailUrl: thumbnailUrl,
      totalBytes: totalBytes ?? this.totalBytes,
      receivedBytes: receivedBytes ?? this.receivedBytes,
      status: status ?? this.status,
      error: error == _sentinel ? this.error : error as String?,
      location: location == _sentinel ? this.location : location as String?,
      note: note == _sentinel ? this.note : note as String?,
    );
  }

  @override
  bool operator ==(Object other) => other is DownloadTask && other.id == id && other.status == status;

  @override
  int get hashCode => Object.hash(id, status);
}

const Object _sentinel = Object();
