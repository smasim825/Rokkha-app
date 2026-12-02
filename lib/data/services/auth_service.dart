import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

  Future<AccountUser> _saveSessionResponse(Map<String, dynamic> res) async {
    final token = (res['token'] ?? res['access_token']) as String?;
    if (token == null || token.isEmpty) {
      throw const ApiException(
        statusCode: 500,
        message: 'Auth response did not include a session token.',
      );
    }
    await _saveToken(token);
    return AccountUser.fromJson(res['user'] as Map<String, dynamic>);
  }

  Future<AccountUser> exchangeSupabaseSession(
    String accessToken, {
    String? phone,
    String? name,
  }) async {
    final res = await _client.postJson(
      '/auth/supabase',
      body: {
        'access_token': accessToken,
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      },
    ) as Map<String, dynamic>;
    return _saveSessionResponse(res);
  }

  Future<AccountUser> login(String identifier, String password) async {
    final cleaned = identifier.trim();
    try {
      final res = await _client.postJson(
        '/auth/login',
        body: {'email': cleaned, 'password': password},
      ) as Map<String, dynamic>;
      return await _saveSessionResponse(res);
    } on ApiException catch (e) {
      if (e.statusCode != 401 || !cleaned.contains('@')) rethrow;
      // Fallback: verify against Supabase Auth if user signed up in Supabase.
      try {
        final sbRes = await Supabase.instance.client.auth.signInWithPassword(
          email: cleaned,
          password: password,
        );
        final accessToken = sbRes.session?.accessToken;
        if (accessToken != null && accessToken.isNotEmpty) {
          return await exchangeSupabaseSession(accessToken);
        }
      } catch (_) {}
      rethrow;
    }
  }

  Future<AccountUser> register({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    // Try Supabase Auth first so the user is also registered in Supabase.
    try {
      final sbRes = await Supabase.instance.client.auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'name': name.trim(),
          'phone': phone.trim(),
        },
      );
      final accessToken = sbRes.session?.accessToken;
      if (accessToken != null && accessToken.isNotEmpty) {
        return await exchangeSupabaseSession(
          accessToken,
          phone: phone.trim(),
          name: name.trim(),
        );
      }
    } catch (_) {
      // Fall back to direct backend registration if Supabase is unavailable
      // or email confirmation is enabled.
    }

    final res = await _client.postJson(
      '/auth/register',
      body: {
        'name': name.trim(),
        'email': email.trim(),
        'phone': phone.trim(),
        'password': password,
      },
    ) as Map<String, dynamic>;
    return _saveSessionResponse(res);
  }

  Future<AccountUser> signInWithGoogle() async {
    final client = Supabase.instance.client;
    final completer = Completer<Session>();
    late final StreamSubscription<AuthState> sub;

    sub = client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.signedIn && data.session != null) {
        if (!completer.isCompleted) {
          completer.complete(data.session!);
        }
      }
    });

    try {
      final launched = await client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: kIsWeb ? null : 'com.rokkha.rokkhamobile://login-callback/',
        authScreenLaunchMode: LaunchMode.inAppBrowserView,
      );
      if (!launched) {
        throw const ApiException(
          statusCode: 400,
          message: 'Could not open Google sign-in.',
        );
      }
      final session = await completer.future.timeout(
        const Duration(minutes: 2),
        onTimeout: () => throw const ApiException(
          statusCode: 408,
          message: 'Google sign-in timed out. Please try again.',
        ),
      );
      return await exchangeSupabaseSession(session.accessToken);
    } finally {
      await sub.cancel();
    }
  }

  Future<AccountUser> savePhone(String phone) async {
    final token = await getToken();
    if (token == null) {
      throw const ApiException(statusCode: 401, message: 'Not signed in');
    }
    final res = await _client.putJson(
      '/auth/me/phone',
      token: token,
      body: {'phone': phone.trim()},
    ) as Map<String, dynamic>;

    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(data: {'phone': phone.trim()}),
      );
    } catch (_) {}

    return AccountUser.fromJson(res);
  }

  Future<AccountUser> updateProfile({
    String? name,
    String? email,
    String? avatarUrl,
    List<EmergencyContact>? emergencyContacts,
    MedicalProfile? medicalProfile,
  }) async {
    final token = await getToken();
    if (token == null) {
      throw const ApiException(statusCode: 401, message: 'Not signed in');
    }
    final res = await _client.patchJson(
      '/auth/me',
      token: token,
      body: {
        if (name != null) 'name': name.trim(),
        if (email != null) 'email': email.trim(),
        'avatar_url': ?avatarUrl,
        if (emergencyContacts != null)
          'emergency_contacts':
              emergencyContacts.map((e) => e.toJson()).toList(),
        if (medicalProfile != null) 'medical_profile': medicalProfile.toJson(),
      },
    ) as Map<String, dynamic>;
    return AccountUser.fromJson(res);
  }

  Future<PhoneOtpPayload> requestPhoneOtp(String phone) async {
    final token = await getToken();
    if (token == null) {
      throw const ApiException(statusCode: 401, message: 'Not signed in');
    }
    final res = await _client.postJson(
      '/auth/me/phone/request-otp',
      token: token,
      body: {'phone': phone.trim()},
    ) as Map<String, dynamic>;
    return PhoneOtpPayload.fromJson(res);
  }

  Future<AccountUser> verifyPhoneOtp(String phone, String code) async {
    final token = await getToken();
    if (token == null) {
      throw const ApiException(statusCode: 401, message: 'Not signed in');
    }
    final res = await _client.postJson(
      '/auth/me/phone/verify-otp',
      token: token,
      body: {'phone': phone.trim(), 'code': code.trim()},
    ) as Map<String, dynamic>;
    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(data: {'phone': phone.trim()}),
      );
    } catch (_) {}
    return AccountUser.fromJson(res);
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final token = await getToken();
    if (token == null) {
      throw const ApiException(statusCode: 401, message: 'Not signed in');
    }
    await _client.postJson(
      '/auth/me/password',
      token: token,
      body: {
        'current_password': currentPassword,
        'new_password': newPassword,
      },
    );
  }

  Future<List<UserSessionItem>> listSessions() async {
    final token = await getToken();
    if (token == null) {
      throw const ApiException(statusCode: 401, message: 'Not signed in');
    }
    final res = await _client.getJson('/auth/me/sessions', token: token);
    if (res is! List) return const [];
    return res
        .map((e) => UserSessionItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<int> revokeOtherSessions() async {
    final token = await getToken();
    if (token == null) {
      throw const ApiException(statusCode: 401, message: 'Not signed in');
    }
    final res = await _client.postJson(
      '/auth/me/sessions/revoke-others',
      token: token,
    ) as Map<String, dynamic>;
    return (res['revoked_count'] as num?)?.toInt() ?? 0;
  }

  Future<void> deleteAccount() async {
    final token = await getToken();
    if (token == null) {
      throw const ApiException(statusCode: 401, message: 'Not signed in');
    }
    await _client.deleteJson('/auth/me', token: token);
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {}
    await _saveToken(null);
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
        try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {}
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
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {}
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
