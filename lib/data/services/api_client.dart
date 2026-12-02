import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';

class ApiException implements Exception {
  const ApiException({
    required this.statusCode,
    required this.message,
    this.isNetworkError = false,
  });

  final int statusCode;
  final String message;
  final bool isNetworkError;

  @override
  String toString() => 'ApiException($statusCode): $message';
}

class ApiClient {
  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = ApiConfig.baseUrl.endsWith('/')
        ? ApiConfig.baseUrl.substring(0, ApiConfig.baseUrl.length - 1)
        : ApiConfig.baseUrl;
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$base$normalizedPath');
    if (query == null || query.isEmpty) return uri;
    return uri.replace(queryParameters: query);
  }

  Map<String, String> _headers(String? token, {bool hasBody = false}) {
    final headers = <String, String>{
      'Accept': 'application/json',
    };
    if (hasBody) {
      headers['Content-Type'] = 'application/json';
    }
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Future<dynamic> getJson(
    String path, {
    Map<String, String>? query,
    String? token,
    Duration? timeout,
  }) async {
    return _send(
      () => _client.get(_uri(path, query), headers: _headers(token)),
      timeout: timeout,
    );
  }

  Future<dynamic> postJson(
    String path, {
    Map<String, dynamic>? body,
    String? token,
    Duration? timeout,
  }) async {
    return _send(
      () => _client.post(
        _uri(path),
        headers: _headers(token, hasBody: body != null),
        body: body != null ? jsonEncode(body) : null,
      ),
      timeout: timeout,
    );
  }

  Future<dynamic> putJson(
    String path, {
    Map<String, dynamic>? body,
    String? token,
    Duration? timeout,
  }) async {
    return _send(
      () => _client.put(
        _uri(path),
        headers: _headers(token, hasBody: body != null),
        body: body != null ? jsonEncode(body) : null,
      ),
      timeout: timeout,
    );
  }

  Future<dynamic> patchJson(
    String path, {
    Map<String, dynamic>? body,
    String? token,
    Duration? timeout,
  }) async {
    return _send(
      () => _client.patch(
        _uri(path),
        headers: _headers(token, hasBody: body != null),
        body: body != null ? jsonEncode(body) : null,
      ),
      timeout: timeout,
    );
  }

  Future<dynamic> deleteJson(
    String path, {
    String? token,
    Duration? timeout,
  }) async {
    return _send(
      () => _client.delete(_uri(path), headers: _headers(token)),
      timeout: timeout,
    );
  }

  Future<dynamic> _send(
    Future<http.Response> Function() request, {
    Duration? timeout,
  }) async {
    try {
      final response =
          await request().timeout(timeout ?? ApiConfig.requestTimeout);
      final raw = response.body;
      dynamic decoded;
      if (raw.isNotEmpty) {
        try {
          decoded = jsonDecode(raw);
        } catch (_) {
          decoded = null;
        }
      }
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return decoded;
      }
      final detail = _extractDetail(decoded, 'Request failed (${response.statusCode})');
      throw ApiException(statusCode: response.statusCode, message: detail);
    } on TimeoutException {
      throw const ApiException(
        statusCode: 0,
        message: 'Connection timed out. Please try again.',
        isNetworkError: true,
      );
    } on SocketException {
      throw const ApiException(
        statusCode: 0,
        message: 'No internet connection.',
        isNetworkError: true,
      );
    } on http.ClientException catch (e) {
      throw ApiException(
        statusCode: 0,
        message: e.message,
        isNetworkError: true,
      );
    }
  }

  String _extractDetail(dynamic decoded, String fallback) {
    if (decoded is Map<String, dynamic>) {
      final detail = decoded['detail'];
      if (detail is String && detail.isNotEmpty) return detail;
      if (detail is List) {
        final msgs = detail
            .map((e) => (e is Map ? e['msg'] : e)?.toString() ?? '')
            .map((s) => s.replaceFirst(RegExp(r'^Value error,\s*'), ''))
            .where((s) => s.isNotEmpty)
            .toList();
        if (msgs.isNotEmpty) return msgs.join(' ');
      }
    }
    return fallback;
  }
}
