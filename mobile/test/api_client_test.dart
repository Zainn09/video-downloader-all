import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:flutter_test/flutter_test.dart';
import 'package:trioload/data/services/api_client.dart';

class FakeClient extends http.BaseClient {
  FakeClient(this._response);

  final http.Response _response;
  http.BaseRequest? lastRequest;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    lastRequest = request;
    return http.StreamedResponse(
      Stream<List<int>>.value(_response.bodyBytes),
      _response.statusCode,
      headers: _response.headers,
    );
  }
}

class FailingClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    throw http.ClientException('offline');
  }
}

http.Response jsonResponse(Map<String, dynamic> body, {int status = 200}) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );

const detectionBody = {
  'request_id': 'req-1',
  'mode': 'detect',
  'input_url': 'https://youtu.be/abc',
  'valid': true,
  'supported_platform': true,
  'platform': 'youtube',
  'platform_name': 'YouTube',
  'adapter': {
    'platform': 'youtube',
    'display_name': 'YouTube',
    'configured': false,
    'integration': 'none',
    'notes': [],
  },
  'content': {
    'content_type': 'unknown',
    'label': 'Unknown',
    'confidence': 'unknown',
    'reason': 'No reliable classification.',
  },
  'availability': {'state': 'adapter_not_configured', 'message': 'Not configured'},
  'saving': {
    'file_download_supported': false,
    'method': 'open_external',
    'formats': [],
    'message': 'Open in YouTube',
    'official_open_url': 'https://youtu.be/abc',
  },
  'warnings': [],
};

void main() {
  test('detect posts JSON to the versioned endpoint', () async {
    final httpClient = FakeClient(jsonResponse(detectionBody));
    final api = ApiClient(baseUrl: 'http://10.0.2.2:8000/', client: httpClient);

    final result = await api.detect('https://youtu.be/abc');

    expect(result.platform.label, 'YouTube');
    expect(httpClient.lastRequest?.method, 'POST');
    expect(httpClient.lastRequest?.url.path, '/api/v1/detect');
    expect(
      httpClient.lastRequest?.headers['X-Client'],
      'trioload-android/1.0',
    );
    api.close();
  });

  test('health reads the health endpoint', () async {
    final httpClient = FakeClient(jsonResponse({
      'status': 'ok',
      'service': 'Trioload API',
      'version': '1.0.0',
      'environment': 'test',
      'timestamp': '2026-01-01T00:00:00Z',
      'uptime_seconds': 1,
      'adapters': [],
    }));
    final api = ApiClient(baseUrl: 'https://api.example.com', client: httpClient);

    final health = await api.health();
    expect(health.isOk, isTrue);
    expect(httpClient.lastRequest?.url.path, '/api/v1/health');
    api.close();
  });

  test('surfaces backend error envelopes', () async {
    final httpClient = FakeClient(
      jsonResponse(
        {
          'error': {
            'code': 'invalid_url',
            'message': 'That link is not valid.',
            'request_id': 'req-err',
          }
        },
        status: 422,
      ),
    );
    final api = ApiClient(baseUrl: 'https://api.example.com', client: httpClient);

    expect(
      () => api.detect('not-a-url'),
      throwsA(
        isA<ApiException>()
            .having((error) => error.message, 'message', 'That link is not valid.')
            .having((error) => error.requestId, 'requestId', 'req-err'),
      ),
    );
    api.close();
  });

  test('maps connection failures to a network error', () async {
    final api = ApiClient(baseUrl: 'https://api.example.com', client: FailingClient());

    expect(
      () => api.health(),
      throwsA(isA<ApiException>().having((error) => error.isNetworkError, 'network', isTrue)),
    );
    api.close();
  });
}
