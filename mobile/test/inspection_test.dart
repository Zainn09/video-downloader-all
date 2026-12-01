import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:trioload/data/models/health_status.dart';
import 'package:trioload/data/models/inspection.dart';
import 'package:trioload/data/models/save_result.dart';
import 'package:trioload/data/models/shared_link.dart';

Map<String, dynamic> decode(String source) =>
    jsonDecode(source) as Map<String, dynamic>;

const detectionJson = '''
{
  "request_id": "req-1",
  "mode": "detect",
  "input_url": "https://www.youtube.com/watch?v=abc",
  "normalized_url": "https://www.youtube.com/watch?v=abc",
  "valid": true,
  "supported_platform": true,
  "platform": "youtube",
  "platform_name": "YouTube",
  "adapter": {
    "platform": "youtube",
    "display_name": "YouTube adapter",
    "configured": false,
    "integration": "none",
    "notes": ["No API key configured"]
  },
  "content": {
    "content_type": "unknown",
    "label": "Unknown",
    "confidence": "unknown",
    "reason": "No reliable classification is available.",
    "url_hint": {"slug": "watch", "label": "Watch page", "note": "A structural hint only."}
  },
  "availability": {
    "state": "adapter_not_configured",
    "message": "Configure the YouTube Data API key."
  },
  "saving": {
    "file_download_supported": false,
    "method": "open_external",
    "formats": [],
    "message": "Open the video in YouTube.",
    "official_open_url": "https://www.youtube.com/watch?v=abc"
  },
  "warnings": ["A URL path hint is not proof of content type."]
}
''';

void main() {
  group('Inspection.fromJson', () {
    test('mirrors the backend contract', () {
      final inspection = Inspection.fromJson(decode(detectionJson));

      expect(inspection.requestId, 'req-1');
      expect(inspection.mode, 'detect');
      expect(inspection.valid, isTrue);
      expect(inspection.supportedPlatform, isTrue);
      expect(inspection.platform, MediaPlatform.youtube);
      expect(inspection.platformName, 'YouTube');
      expect(inspection.content.contentType, MediaContentType.unknown);
      expect(inspection.content.confidence, ClassificationConfidence.unknown);
      expect(inspection.content.urlHint?.slug, 'watch');
      expect(inspection.availability.status, AvailabilityStatus.adapterNotConfigured);
      expect(inspection.saving.method, SavingMethod.openExternal);
      expect(inspection.saving.canOpenExternal, isTrue);
      expect(inspection.canPreview, isTrue);
      expect(inspection.isUnavailable, isFalse);
      expect(inspection.warnings, hasLength(1));
      expect(inspection.metadata, isNull);
    });

    test('treats unsupported platforms as blocking', () {
      final raw = decode(detectionJson);
      raw['valid'] = false;
      raw['supported_platform'] = false;
      raw['platform'] = 'unsupported';
      raw['availability']['state'] = 'unsupported_platform';

      final inspection = Inspection.fromJson(raw);
      expect(inspection.canPreview, isFalse);
      expect(inspection.isUnavailable, isTrue);
      expect(inspection.availability.status, AvailabilityStatus.unsupportedPlatform);
    });

    test('parses metadata and media items', () {
      final raw = decode(detectionJson);
      raw['metadata'] = {
        'title': 'A title',
        'description': 'A description',
        'author': 'Creator',
        'thumbnail_url': 'https://i.example/thumb.jpg',
        'duration_seconds': 95,
        'provider_name': 'oEmbed',
        'source_url': 'https://www.youtube.com/watch?v=abc',
        'media': [
          {
            'id': 'thumb',
            'kind': 'thumbnail',
            'label': 'Thumbnail',
            'url': 'https://i.example/thumb.jpg',
            'downloadable': false
          }
        ]
      };

      final inspection = Inspection.fromJson(raw);
      expect(inspection.metadata?.title, 'A title');
      expect(inspection.metadata?.durationSeconds, 95);
      expect(inspection.metadata?.media.single.downloadable, isFalse);
    });
  });

  group('SaveResult.fromJson', () {
    test('parses an external action', () {
      final result = SaveResult.fromJson(decode('''
      {
        "request_id": "req-2",
        "platform": "instagram",
        "status": "action_required",
        "action": {"type": "open_external", "url": "https://instagram.com/reel/x"},
        "message": "Open in Instagram.",
        "saving": {
          "file_download_supported": false,
          "method": "open_external",
          "formats": [],
          "message": "Open in Instagram.",
          "official_open_url": "https://instagram.com/reel/x"
        }
      }
      '''));

      expect(result.status, SaveResolutionStatus.actionRequired);
      expect(result.action?.isExternal, isTrue);
      expect(result.action?.isDirectDownload, isFalse);
      expect(result.saving?.canOpenExternal, isTrue);
    });

    test('parses a not-supported result without an action', () {
      final result = SaveResult.fromJson(decode('''
      {
        "request_id": "req-3",
        "platform": "tiktok",
        "status": "not_supported",
        "message": "No permitted saving action."
      }
      '''));
      expect(result.status, SaveResolutionStatus.notSupported);
      expect(result.action, isNull);
    });
  });

  group('HealthStatus.fromJson', () {
    test('parses adapter health', () {
      final health = HealthStatus.fromJson(decode('''
      {
        "status": "degraded",
        "service": "Trioload API",
        "version": "1.0.0",
        "environment": "production",
        "timestamp": "2026-01-01T00:00:00Z",
        "uptime_seconds": 42.5,
        "adapters": [
          {"platform": "youtube", "display_name": "YouTube", "configured": false,
           "integration": "data_api", "notes": []}
        ]
      }
      '''));

      expect(health.isOk, isFalse);
      expect(health.uptimeSeconds, 42.5);
      expect(health.adapters.single.configured, isFalse);
    });
  });

  group('SharedLink.fromPayload', () {
    test('parses string and map payloads', () {
      final fromString = SharedLink.fromPayload('https://tiktok.com/@u/video/1');
      expect(fromString.url, 'https://tiktok.com/@u/video/1');
      expect(fromString.isSupported, isTrue);

      final fromMap = SharedLink.fromPayload({
        'url': ' https://youtube.com/watch?v=abc ',
        'receivedAt': 1234,
        'multiple': true,
      });
      expect(fromMap.url, 'https://youtube.com/watch?v=abc');
      expect(fromMap.multiple, isTrue);
    });

    test('rejects empty payloads', () {
      expect(() => SharedLink.fromPayload({'url': ''}), throwsFormatException);
      expect(() => SharedLink.fromPayload(42), throwsFormatException);
    });
  });
}
