import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import '../models/emergency_request.dart';
import 'api_client.dart';

class EmergencyRequestService {
  EmergencyRequestService({http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final http.Client _http;

  static const Duration _timeout = Duration(seconds: 6);

  String get _base => ApiConfig.emergencyApiBaseUrl.replaceAll(RegExp(r'/$'), '');

  Uri _uri(String path, [Map<String, String>? query]) {
    final normalized = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$_base$normalized').replace(queryParameters: query);
  }

  Map<String, dynamic> _decode(http.Response res) {
    Map<String, dynamic> body = const {};
    if (res.body.isNotEmpty) {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) body = decoded;
    }
    if (res.statusCode < 200 || res.statusCode >= 300 || body['success'] == false) {
      final msg = body['message']?.toString() ??
          'Request failed (${res.statusCode})';
      throw ApiException(statusCode: res.statusCode, message: msg);
    }
    return body;
  }

  Future<EmergencyRequestModel> createRequest({
    required String description,
    required double latitude,
    required double longitude,
    required String address,
  }) async {
    try {
      final res = await _http
          .post(
            _uri('/api/emergency-requests'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'description': description.trim(),
              'location': {
                'latitude': latitude,
                'longitude': longitude,
                'address': address.trim().isNotEmpty
                    ? address.trim()
                    : 'Bangladesh (${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)})',
              },
            }),
          )
          .timeout(_timeout);
      final body = _decode(res);
      return EmergencyRequestModel.fromJson(
        Map<String, dynamic>.from(body['data'] as Map),
      );
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        statusCode: 0,
        isNetworkError: true,
        message: 'Server is taking too long to respond. Please try again.',
      );
    } on SocketException {
      throw const ApiException(
        statusCode: 0,
        isNetworkError: true,
        message: 'Server is unreachable right now. Check your connection.',
      );
    }
  }

  Future<EmergencyRequestModel?> getRequestById(String requestId) async {
    try {
      final res = await _http
          .get(_uri('/api/emergency-requests', {'id': requestId}))
          .timeout(_timeout);
      final body = _decode(res);
      final data = body['data'];
      if (data is Map<String, dynamic>) {
        return EmergencyRequestModel.fromJson(data);
      }
      return null;
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        statusCode: 0,
        isNetworkError: true,
        message: 'Server is taking too long to respond. Please try again.',
      );
    } on SocketException {
      throw const ApiException(
        statusCode: 0,
        isNetworkError: true,
        message: 'Server is unreachable right now. Check your connection.',
      );
    }
  }

  Future<List<EmergencyRequestModel>> getAssignedRequests(String teamId) async {
    try {
      final res = await _http
          .get(_uri('/api/emergency-requests', {'assignedTeamId': teamId}))
          .timeout(_timeout);
      final body = _decode(res);
      final data = body['data'];
      if (data is List) {
        return data
            .map((e) => EmergencyRequestModel.fromJson(
                Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      return const [];
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        statusCode: 0,
        isNetworkError: true,
        message: 'Server is taking too long to respond. Please try again.',
      );
    } on SocketException {
      throw const ApiException(
        statusCode: 0,
        isNetworkError: true,
        message: 'Server is unreachable right now. Check your connection.',
      );
    }
  }

  Future<EmergencyRequestModel> updateStatus(
    String requestId,
    String status,
  ) async {
    try {
      final res = await _http
          .patch(
            _uri('/api/emergency-requests/$requestId'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'status': status}),
          )
          .timeout(_timeout);
      final body = _decode(res);
      return EmergencyRequestModel.fromJson(
        Map<String, dynamic>.from(body['data'] as Map),
      );
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        statusCode: 0,
        isNetworkError: true,
        message: 'Server is taking too long to respond. Please try again.',
      );
    } on SocketException {
      throw const ApiException(
        statusCode: 0,
        isNetworkError: true,
        message: 'Server is unreachable right now. Check your connection.',
      );
    }
  }

  Future<EmergencyRequestModel> releaseAssignment(String requestId) async {
    try {
      final res = await _http
          .patch(
            _uri('/api/emergency-requests/$requestId'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'status': 'pending', 'assignedTeam': null}),
          )
          .timeout(_timeout);
      final body = _decode(res);
      return EmergencyRequestModel.fromJson(
        Map<String, dynamic>.from(body['data'] as Map),
      );
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        statusCode: 0,
        isNetworkError: true,
        message: 'Server is taking too long to respond. Please try again.',
      );
    } on SocketException {
      throw const ApiException(
        statusCode: 0,
        isNetworkError: true,
        message: 'Server is unreachable right now. Check your connection.',
      );
    }
  }
}
