import 'package:flutter_test/flutter_test.dart';
import 'package:trioload/core/utils/url_utils.dart';

void main() {
  group('extractFirstUrl', () {
    test('extracts a link from share text', () {
      expect(
        extractFirstUrl('Check this out: https://www.instagram.com/reel/ABC123/?igsh=xyz'),
        'https://www.instagram.com/reel/ABC123/?igsh=xyz',
      );
    });

    test('trims common trailing punctuation', () {
      expect(extractFirstUrl('https://youtu.be/dQw4w9WgXcQ.'), 'https://youtu.be/dQw4w9WgXcQ');
      expect(extractFirstUrl('(https://tiktok.com/@a/video/1)'), 'https://tiktok.com/@a/video/1');
    });

    test('returns null when no link is present', () {
      expect(extractFirstUrl('just some text'), isNull);
      expect(extractFirstUrl(''), isNull);
    });
  });

  group('isHttpUrl', () {
    test('accepts http(s) links with a host', () {
      expect(isHttpUrl('https://youtube.com/watch?v=1'), isTrue);
      expect(isHttpUrl('http://localhost:8000'), isFalse); // no dot in host
    });

    test('rejects other schemes and malformed links', () {
      expect(isHttpUrl('file:///etc/passwd'), isFalse);
      expect(isHttpUrl('javascript:alert(1)'), isFalse);
      expect(isHttpUrl('not a url'), isFalse);
      expect(isHttpUrl('https://user:pass@example.com/'), isFalse);
    });
  });

  group('platformKeyForUrl', () {
    test('recognises supported hosts and subdomains', () {
      expect(platformKeyForUrl('https://www.instagram.com/reel/x'), 'instagram');
      expect(platformKeyForUrl('https://youtube.com/shorts/x'), 'youtube');
      expect(platformKeyForUrl('https://youtu.be/x'), 'youtube');
      expect(platformKeyForUrl('https://www.tiktok.com/@u/video/1'), 'tiktok');
    });

    test('does not confuse lookalike domains', () {
      expect(platformKeyForUrl('https://instagram.com.evil.test/reel/x'), isNull);
      expect(platformKeyForUrl('https://example.com/youtube.com/'), isNull);
    });
  });

  group('normalizeBaseUrl', () {
    test('adds a scheme and removes trailing slashes', () {
      expect(normalizeBaseUrl(' 10.0.2.2:8000/api/ '), 'http://10.0.2.2:8000/api');
      expect(normalizeBaseUrl('https://api.example.com'), 'https://api.example.com');
    });

    test('rejects unsupported schemes', () {
      expect(normalizeBaseUrl('ftp://example.com'), isNull);
      expect(normalizeBaseUrl(''), isNull);
    });
  });

  group('filenameFromUrl', () {
    test('sanitises a path segment and adds an extension', () {
      final name = filenameFromUrl('https://cdn.example.com/files/my%20clip.mp4');
      expect(name, 'my clip.mp4');
    });

    test('falls back to a timestamped name', () {
      final name = filenameFromUrl('https://cdn.example.com/', mimeType: 'image/jpeg');
      expect(name, startsWith('trioload_'));
      expect(name, endsWith('.jpg'));
    });
  });
}
