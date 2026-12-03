import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/utils/url_utils.dart';
import '../models/health_status.dart';
import '../models/inspection.dart';
import '../models/save_result.dart';
import 'network_error_stub.dart' if (dart.library.io) 'network_error_io.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.requestId, this.isNetworkError = false});

  final String message;
  final int? statusCode;
  final String? requestId;
  final bool isNetworkError;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({
    required String baseUrl,
    http.Client? client,
    this.timeout = const Duration(seconds: 22),
  })  : _baseUrl = (normalizeBaseUrl(baseUrl) ?? baseUrl).replaceAll(RegExp(r'/+$'), ''),
        _client = client ?? http.Client(),
        _ownsClient = client == null;

  final String _baseUrl;
  final http.Client _client;
  final bool _ownsClient;
  final Duration timeout;

  String get baseUrl => _baseUrl;

  static const Map<String, String> _headers = {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    'X-Client': 'trioload-android/1.0',
  };

  Future<Inspection> detect(String url) async {
    final response = await _post('/api/v1/detect', {'url': url});
    return Inspection.fromJson(_decode(response));
  }

  Future<Inspection> metadata(String url) async {
    final response = await _post('/api/v1/metadata', {'url': url});
    return Inspection.fromJson(_decode(response));
  }

  Future<SaveResult> save(String url) async {
    final response = await _post('/api/v1/save', {'url': url});
    return SaveResult.fromJson(_decode(response));
  }

  Future<HealthStatus> health() async {
    final response = await _request(() => _client.get(
          Uri.parse('$_baseUrl/api/v1/health'),
          headers: const {'Accept': 'application/json', 'X-Client': 'trioload-android/1.0'},
        ));
    return HealthStatus.fromJson(_decode(response));
  }

  Future<http.Response> _post(String path, Map<String, Object?> body) {
    return _request(() => _client.post(
          Uri.parse('$_baseUrl$path'),
          headers: _headers,
          body: jsonEncode(body),
        ));
  }

  Future<http.Response> _request(Future<http.Response> Function() send) async {
    try {
      return await send().timeout(timeout);
    } on TimeoutException {
      throw ApiException(
        'The Trioload server took too long to respond. Check your connection and try again.',
        isNetworkError: true,
      );
    } on http.ClientException {
      throw ApiException(
        'Cannot reach the Trioload server. Check the API address in Settings.',
        isNetworkError: true,
      );
    } on FormatException {
      throw ApiException('The Trioload server address is invalid. Check Settings.');
    } catch (error) {
      if (isSocketError(error)) {
        throw ApiException(
          'Cannot reach the Trioload server. Check the API address in Settings.',
          isNetworkError: true,
        );
      }
      rethrow;
    }
  }

  Map<String, dynamic> _decode(http.Response response) {
    Map<String, dynamic> body = const {};
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map) {
        body = decoded.map((key, value) => MapEntry(key.toString(), value));
      }
    } on FormatException {
      if (response.statusCode >= 200 && response.statusCode < 300) {
        throw ApiException('The server returned an unreadable response.');
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (body.isEmpty) {
        throw ApiException('The server returned an empty response.');
      }
      return body;
    }

    String? message;
    String? requestId;
    final error = body['error'];
    if (error is Map) {
      message = error['message']?.toString();
      requestId = error['request_id']?.toString();
    }
    throw ApiException(
      message ?? 'The request failed (HTTP ${response.statusCode}).',
      statusCode: response.statusCode,
      requestId: requestId,
    );
  }

  void close() {
    if (_ownsClient) _client.close();
  }
}
