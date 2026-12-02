import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/auth.dart';
import 'api_client.dart';

class AuthService {
  AuthService({
    ApiClient? client,
    FlutterSecureStorage? storage,
  })  : _client = client ?? ApiClient(),
        _storage = storage ?? const FlutterSecureStorage();

  final ApiClient _client;
  final FlutterSecureStorage _storage;

  static const _tokenKey = 'rokkha_jwt_token';

  Future<String?> getToken() => _storage.read(key: _tokenKey);

  Future<void> _saveToken(String? token) async {
    if (token == null || token.isEmpty) {
      await _storage.delete(key: _tokenKey);
    } else {
      await _storage.write(key: _tokenKey, value: token);
    }
  }

  Future<AccountUser> login(String email, String password) async {
    final res = await _client.postJson(
      '/auth/login',
      body: {'email': email.trim(), 'password': password},
    ) as Map<String, dynamic>;
    final token = (res['token'] ?? res['access_token']) as String?;
    if (token == null || token.isEmpty) {
      throw const ApiException(
        statusCode: 500,
        message: 'Login response did not include an auth token.',
      );
    }
    await _saveToken(token);
    return AccountUser.fromJson(res['user'] as Map<String, dynamic>);
  }

  Future<AccountUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final res = await _client.postJson(
      '/auth/register',
      body: {
        'name': name.trim(),
        'email': email.trim(),
        'password': password,
      },
    ) as Map<String, dynamic>;
    final token = (res['token'] ?? res['access_token']) as String?;
    if (token == null || token.isEmpty) {
      throw const ApiException(
        statusCode: 500,
        message: 'Registration response did not include an auth token.',
      );
    }
    await _saveToken(token);
    return AccountUser.fromJson(res['user'] as Map<String, dynamic>);
  }

  Future<AccountUser?> getCurrentUser() async {
    final token = await getToken();
    if (token == null || token.isEmpty) return null;
    try {
      final res = await _client.getJson('/auth/me', token: token);
      if (res is Map<String, dynamic>) {
        return AccountUser.fromJson(res);
      }
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) {
        await _saveToken(null);
      }
    } catch (_) {
      // Keep token on transient network failure.
    }
    return null;
  }

  Future<void> logout() async {
    final token = await getToken();
    if (token != null && token.isNotEmpty) {
      try {
        await _client.postJson('/auth/logout', token: token);
      } catch (_) {}
    }
    await _saveToken(null);
  }

  Future<AccountUser> saveMyLocation({
    required double lng,
    required double lat,
    String? label,
  }) async {
    final token = await getToken();
    if (token == null) {
      throw const ApiException(statusCode: 401, message: 'Not signed in');
    }
    final res = await _client.putJson(
      '/auth/me/location',
      token: token,
      body: {
        'location': {
          'type': 'Point',
          'coordinates': [lng, lat],
        },
        if (label != null && label.trim().isNotEmpty)
          'location_label': label.trim(),
      },
    ) as Map<String, dynamic>;
    return AccountUser.fromJson(res);
  }

  Future<LocationReport?> getMyLocationReport(String targetDate) async {
    final token = await getToken();
    if (token == null) return null;
    final res = await _client.getJson(
      '/auth/me/location-report',
      token: token,
      query: {'target_date': targetDate},
    );
    if (res is Map<String, dynamic>) {
      return LocationReport.fromJson(res);
    }
    return null;
  }
}
