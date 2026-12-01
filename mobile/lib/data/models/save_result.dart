import 'package:flutter/foundation.dart';

import 'inspection.dart';

enum SaveResolutionStatus {
  ready,
  actionRequired,
  notSupported;

  static SaveResolutionStatus fromWire(String? value) {
    return switch (value) {
      'ready' => SaveResolutionStatus.ready,
      'action_required' => SaveResolutionStatus.actionRequired,
      _ => SaveResolutionStatus.notSupported,
    };
  }
}

@immutable
class SaveAction {
  const SaveAction({
    required this.type,
    required this.url,
    this.filename,
    this.mimeType,
    this.sizeBytes,
  });

  final String type;
  final String url;
  final String? filename;
  final String? mimeType;
  final int? sizeBytes;

  bool get isExternal => type == 'open_external';
  bool get isDirectDownload => type == 'direct_download';

  factory SaveAction.fromJson(Map<String, dynamic> json) {
    return SaveAction(
      type: asString(json['type']) ?? 'open_external',
      url: asString(json['url']) ?? '',
      filename: asString(json['filename']),
      mimeType: asString(json['mime_type']),
      sizeBytes: asInt(json['size_bytes']),
    );
  }
}

@immutable
class SaveResult {
  const SaveResult({
    required this.requestId,
    required this.platform,
    required this.status,
    required this.message,
    this.action,
    this.saving,
  });

  final String requestId;
  final MediaPlatform platform;
  final SaveResolutionStatus status;
  final String message;
  final SaveAction? action;
  final SavingCapability? saving;

  factory SaveResult.fromJson(Map<String, dynamic> json) {
    final action = json['action'];
    return SaveResult(
      requestId: asString(json['request_id']) ?? '',
      platform: MediaPlatform.fromWire(asString(json['platform'])),
      status: SaveResolutionStatus.fromWire(asString(json['status'])),
      message: asString(json['message']) ?? 'No saving action is available.',
      action: action == null ? null : SaveAction.fromJson(asMap(action)),
      saving: json['saving'] == null ? null : SavingCapability.fromJson(json['saving']),
    );
  }
}
