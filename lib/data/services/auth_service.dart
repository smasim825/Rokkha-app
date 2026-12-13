import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  static const _localAccountsKey = 'rokkha_local_accounts_v1';
  static const localTokenPrefix = 'local_jwt_';

  /// Two built-in email accounts for instant login, creating a family group,
  /// and joining that group from a second account without external dependencies.
  static const List<
      ({
        String id,
        String name,
        String email,
        String phone,
        String password,
      })> demoAccounts = [
    (
      id: 'user_asim',
      name: 'Asim',
      email: 'asim@gmail.com',
      phone: '+8801711000001',
      password: '123456',
    ),
    (
      id: 'user_sami',
      name: 'Sami',
      email: 'sami@gmail.com',
      phone: '+8801711000002',
      password: '123456',
    ),
  ];

  static bool isLocalToken(String? token) =>
      token != null && token.startsWith(localTokenPrefix);

  static String? localUserIdFromToken(String? token) {
    if (!isLocalToken(token)) return null;
    return token!.substring(localTokenPrefix.length);
  }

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

  Future<List<Map<String, dynamic>>> _loadStoredAccounts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_localAccountsKey);
    final List<Map<String, dynamic>> accounts = [
      for (final d in demoAccounts)
        {
          'id': d.id,
          'name': d.name,
          'email': d.email,
          'phone': d.phone,
          'password': d.password,
          'role': 'user',
          'phone_verified': true,
          'created_at': '2026-01-01T00:00:00Z',
        },
    ];
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        for (final item in decoded) {
          final m = Map<String, dynamic>.from(item as Map);
          final email = (m['email'] as String? ?? '').toLowerCase();
          if (email.isNotEmpty &&
              !accounts.any((a) => (a['email'] as String).toLowerCase() == email)) {
            accounts.add(m);
          }
        }
      } catch (_) {}
    }
    return accounts;
  }

  Future<AccountUser?> findLocalAccountByEmail(String email) async {
    final cleaned = email.trim().toLowerCase();
    final accounts = await _loadStoredAccounts();
    for (final a in accounts) {
      if ((a['email'] as String? ?? '').toLowerCase() == cleaned) {
        return AccountUser.fromJson(a);
      }
    }
    return null;
  }

  Future<AccountUser?> findLocalAccountById(String id) async {
    final accounts = await _loadStoredAccounts();
    for (final a in accounts) {
      if (a['id'] == id) {
        return AccountUser.fromJson(a);
      }
    }
    return null;
  }

  Future<AccountUser> login(String identifier, String password) async {
    final cleaned = identifier.trim();
    final accounts = await _loadStoredAccounts();
    Map<String, dynamic>? localMatch;
    for (final a in accounts) {
      final email = (a['email'] as String? ?? '').toLowerCase();
      final phone = (a['phone'] as String? ?? '');
      if (email == cleaned.toLowerCase() || phone == cleaned) {
        localMatch = a;
        break;
      }
    }

    // 1. Always try the live backend first so family groups & chat sync across devices.
    try {
      final res = await _client.postJson(
        '/auth/login',
        body: {'email': cleaned, 'password': password},
      ) as Map<String, dynamic>;
      return await _saveSessionResponse(res);
    } on ApiException catch (e) {
      // If user signed in with the short local password for a built-in account,
      // exchange for the backend session using its backend password.
      if (localMatch != null && localMatch['password'] == password) {
        try {
          final res = await _client.postJson(
            '/auth/login',
            body: {'email': cleaned, 'password': 'Rokkha@2026'},
          ) as Map<String, dynamic>;
          return await _saveSessionResponse(res);
        } catch (_) {}
      } else if (e.statusCode < 500) {
        rethrow;
      }
    } catch (_) {
      // Network/timeout fallback below.
    }

    // 2. Offline / 5xx fallback for local / built-in accounts.
    if (localMatch != null &&
        (localMatch['password'] == password ||
            (password == 'Rokkha@2026' &&
                (localMatch['email'] == 'asim@gmail.com' ||
                    localMatch['email'] == 'sami@gmail.com')))) {
      final user = AccountUser.fromJson(localMatch);
      await _saveToken('$localTokenPrefix${user.id}');
      return user;
    }
    throw const ApiException(
      statusCode: 503,
      message: 'Unable to reach server. Please check your connection.',
    );
  }

  Future<AccountUser> loginDemoRescuer() async {
    final teamAlphaUser = <String, dynamic>{
      'id': 'rescuer_team_alpha',
      'name': 'Rescue Team Alpha',
      'email': 'team_alpha@rokkha.app',
      'role': 'rescuer',
      'status': 'active',
      'team': {
        'id': 'team_alpha',
        'name': 'Rescue Team Alpha',
        'organization': 'Rokkha Response Network',
      },
      'created_at': '2026-01-01T00:00:00Z',
    };
    await _saveToken('${localTokenPrefix}rescuer_team_alpha');
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_localAccountsKey);
    final list = raw != null && raw.isNotEmpty
        ? (jsonDecode(raw) as List<dynamic>)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList()
        : <Map<String, dynamic>>[];
    list.removeWhere((a) => a['id'] == 'rescuer_team_alpha');
    list.add(teamAlphaUser);
    await prefs.setString(_localAccountsKey, jsonEncode(list));
    return AccountUser.fromJson(teamAlphaUser);
  }

  Future<AccountUser> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    String role = 'user',
  }) async {
    try {
      final res = await _client.postJson(
        '/auth/register',
        body: {
          'name': name.trim(),
          'email': email.trim(),
          'phone': phone.trim(),
          'password': password,
          'role': role,
        },
      ) as Map<String, dynamic>;
      return await _saveSessionResponse(res);
    } catch (_) {
      // Save locally so registration works reliably even offline.
      final cleanedEmail = email.trim().toLowerCase();
      final existing = await findLocalAccountByEmail(cleanedEmail);
      if (existing != null) {
        throw const ApiException(
          statusCode: 409,
          message: 'An account with this email already exists.',
        );
      }
      final id = 'user_${DateTime.now().millisecondsSinceEpoch}';
      final record = <String, dynamic>{
        'id': id,
        'name': name.trim(),
        'email': cleanedEmail,
        'phone': phone.trim(),
        'password': password,
        'role': 'user',
        'phone_verified': phone.trim().isNotEmpty,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      };
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_localAccountsKey);
      final list = raw != null && raw.isNotEmpty
          ? (jsonDecode(raw) as List<dynamic>)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList()
          : <Map<String, dynamic>>[];
      list.add(record);
      await prefs.setString(_localAccountsKey, jsonEncode(list));
      await _saveToken('$localTokenPrefix$id');
      return AccountUser.fromJson(record);
    }
  }

  Future<AccountUser> savePhone(String phone) async {
    final token = await getToken();
    if (token == null) {
      throw const ApiException(statusCode: 401, message: 'Not signed in');
    }
    final cleaned = phone.trim();
    if (!isLocalToken(token)) {
      try {
        final res = await _client.patchJson(
          '/auth/me',
          token: token,
          body: {'phone': cleaned},
        ) as Map<String, dynamic>;
        final user = AccountUser.fromJson(res);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('rokkha_saved_phone_${user.id}', cleaned);
        if (user.phone != null && user.phone!.isNotEmpty) return user;
      } catch (_) {
        // Backend may not expose /auth/me/phone; persist locally below.
      }
    }

    final current = await getCurrentUser();
    if (current == null) {
      throw const ApiException(statusCode: 401, message: 'Not signed in');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('rokkha_saved_phone_${current.id}', cleaned);
    final raw = prefs.getString(_localAccountsKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = (jsonDecode(raw) as List<dynamic>)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        for (final item in list) {
          if (item['id'] == current.id) {
            item['phone'] = cleaned;
            item['phone_verified'] = true;
          }
        }
        await prefs.setString(_localAccountsKey, jsonEncode(list));
      } catch (_) {}
    }
    return AccountUser(
      id: current.id,
      name: current.name,
      email: current.email,
      role: current.role,
      phone: cleaned,
      phoneVerified: true,
      avatarUrl: current.avatarUrl,
      emergencyContacts: current.emergencyContacts,
      medicalProfile: current.medicalProfile,
      teamName: current.teamName,
      teamOrg: current.teamOrg,
      teamId: current.teamId,
      status: current.status,
      lng: current.lng,
      lat: current.lat,
      locationLabel: current.locationLabel,
      districtPcode: current.districtPcode,
      districtName: current.districtName,
      districtDivision: current.districtDivision,
      locationUpdatedAt: current.locationUpdatedAt,
      createdAt: current.createdAt,
    );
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
    await _saveToken(null);
  }

  Future<AccountUser?> getCurrentUser() async {
    final token = await getToken();
    if (token == null || token.isEmpty) return null;
    final localId = localUserIdFromToken(token);
    if (localId != null) {
      return findLocalAccountById(localId);
    }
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
    if (token != null && token.isNotEmpty && !isLocalToken(token)) {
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
