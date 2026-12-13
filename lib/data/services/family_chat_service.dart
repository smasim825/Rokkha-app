import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/auth.dart';
import '../models/family_chat.dart';
import 'api_client.dart';
import 'auth_service.dart';

class FamilyChatService {
  FamilyChatService({
    ApiClient? client,
    AuthService? auth,
  })  : _client = client ?? ApiClient(),
        _auth = auth ?? AuthService();

  final ApiClient _client;
  final AuthService _auth;

  Future<String> _requireToken() async {
    final token = await _auth.getToken();
    if (token == null || token.isEmpty) {
      throw const ApiException(
        statusCode: 401,
        message: 'Sign in to access family chat and emergency coordination.',
      );
    }
    return token;
  }

  Future<ChatTokenPayload> getChatToken() async {
    final token = await _requireToken();
    final res = await _client.getJson('/chat/token', token: token);
    return ChatTokenPayload.fromJson(res as Map<String, dynamic>);
  }

  static const _localGroupsKey = 'rokkha_local_family_groups_v1';

  Future<AccountUser?> _localUserForToken(String token) async {
    final id = AuthService.localUserIdFromToken(token);
    if (id != null) {
      return _auth.findLocalAccountById(id);
    }
    return _auth.getCurrentUser();
  }

  bool _shouldFallbackToLocal(ApiException e) {
    return e.isNetworkError ||
        e.statusCode == 403 ||
        e.statusCode == 404 ||
        e.statusCode == 503 ||
        e.message.toLowerCase().contains('read-only');
  }

  Future<List<Map<String, dynamic>>> _loadLocalGroupsRaw() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_localGroupsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveLocalGroupsRaw(List<Map<String, dynamic>> groups) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_localGroupsKey, jsonEncode(groups));
  }

  FamilyGroup _groupFromRawForUser(Map<String, dynamic> raw, String userId) {
    final members = (raw['members'] as List<dynamic>? ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    String myRole = 'member';
    for (final m in members) {
      if (m['user_id'] == userId) {
        myRole = (m['role'] as String?) ?? 'member';
        break;
      }
    }
    return FamilyGroup.fromJson({
      ...raw,
      'my_role': myRole,
    });
  }

  Future<List<FamilyGroup>> listGroups() async {
    final token = await _requireToken();
    final remoteGroups = <FamilyGroup>[];
    if (!AuthService.isLocalToken(token)) {
      try {
        final res = await _client.getJson('/family/groups', token: token);
        if (res is List) {
          remoteGroups.addAll(
            res.map((e) => FamilyGroup.fromJson(e as Map<String, dynamic>)),
          );
        }
      } catch (_) {}
    }
    final userId = AuthService.localUserIdFromToken(token) ??
        (await _auth.getCurrentUser())?.id ??
        '';
    final groups = await _loadLocalGroupsRaw();
    final localGroups = userId.isEmpty
        ? const <FamilyGroup>[]
        : groups
            .where((g) {
              final members = g['members'] as List<dynamic>? ?? const [];
              return members.any((m) => (m as Map)['user_id'] == userId);
            })
            .map((g) => _groupFromRawForUser(g, userId))
            .toList();
    if (remoteGroups.isEmpty) return localGroups;
    final seenIds = remoteGroups.map((g) => g.id).toSet();
    return [
      ...remoteGroups,
      ...localGroups.where((g) => !seenIds.contains(g.id)),
    ];
  }

  Future<FamilyGroup> createGroup(String name) async {
    final token = await _requireToken();
    if (!AuthService.isLocalToken(token)) {
      try {
        final res = await _client.postJson(
          '/family/groups',
          token: token,
          body: {'name': name.trim()},
        );
        return FamilyGroup.fromJson(res as Map<String, dynamic>);
      } on ApiException catch (e) {
        if (!_shouldFallbackToLocal(e)) rethrow;
      }
    }
    final user = await _localUserForToken(token);
    if (user == null) {
      throw const ApiException(statusCode: 401, message: 'Not signed in.');
    }
    final groups = await _loadLocalGroupsRaw();
    final rng = Random.secure();
    final codeNum = 100000 + rng.nextInt(900000);
    final inviteCode = 'RK-$codeNum';
    final id = 'grp_${DateTime.now().millisecondsSinceEpoch}';
    final rawGroup = <String, dynamic>{
      'id': id,
      'name': name.trim(),
      'created_by': user.id,
      'invite_code': inviteCode,
      'stream_channel_type': 'messaging',
      'stream_channel_id': 'family_$id',
      'members': [
        {
          'user_id': user.id,
          'name': user.name,
          'email': user.email,
          'role': 'admin',
        },
      ],
    };
    groups.add(rawGroup);
    await _saveLocalGroupsRaw(groups);
    return _groupFromRawForUser(rawGroup, user.id);
  }

  Future<FamilyGroup> joinByCode(String inviteCode) async {
    final token = await _requireToken();
    if (!AuthService.isLocalToken(token)) {
      try {
        final res = await _client.postJson(
          '/family/groups/join',
          token: token,
          body: {'invite_code': inviteCode.trim()},
        );
        return FamilyGroup.fromJson(res as Map<String, dynamic>);
      } on ApiException catch (e) {
        if (!_shouldFallbackToLocal(e)) rethrow;
      }
    }
    final user = await _localUserForToken(token);
    if (user == null) {
      throw const ApiException(statusCode: 401, message: 'Not signed in.');
    }
    final cleaned = inviteCode.trim().toUpperCase();
    final groups = await _loadLocalGroupsRaw();
    for (final g in groups) {
      if ((g['invite_code'] as String? ?? '').toUpperCase() == cleaned) {
        final members = (g['members'] as List<dynamic>? ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        if (!members.any((m) => m['user_id'] == user.id)) {
          members.add({
            'user_id': user.id,
            'name': user.name,
            'email': user.email,
            'role': 'member',
          });
          g['members'] = members;
          await _saveLocalGroupsRaw(groups);
        }
        return _groupFromRawForUser(g, user.id);
      }
    }
    throw const ApiException(
      statusCode: 404,
      message: 'No family group found with that invite code.',
    );
  }

  Future<FamilyGroup> updateGroup(String groupId, {String? name}) async {
    final token = await _requireToken();
    final res = await _client.patchJson(
      '/family/groups/$groupId',
      token: token,
      body: {if (name != null) 'name': name.trim()},
    );
    return FamilyGroup.fromJson(res as Map<String, dynamic>);
  }

  Future<FamilyInvitation> inviteByEmail(String groupId, String email) async {
    final token = await _requireToken();
    if (!AuthService.isLocalToken(token)) {
      try {
        final res = await _client.postJson(
          '/family/groups/$groupId/invite',
          token: token,
          body: {'email': email.trim()},
        );
        return FamilyInvitation.fromJson(res as Map<String, dynamic>);
      } on ApiException catch (e) {
        if (!_shouldFallbackToLocal(e)) rethrow;
      }
    }
    final invitedUser = await _auth.findLocalAccountByEmail(email.trim());
    if (invitedUser == null) {
      throw const ApiException(
        statusCode: 404,
        message: 'No account found with that email.',
      );
    }
    final groups = await _loadLocalGroupsRaw();
    for (final g in groups) {
      if (g['id'] == groupId) {
        final members = (g['members'] as List<dynamic>? ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        if (!members.any((m) => m['user_id'] == invitedUser.id)) {
          members.add({
            'user_id': invitedUser.id,
            'name': invitedUser.name,
            'email': invitedUser.email,
            'role': 'member',
          });
          g['members'] = members;
          await _saveLocalGroupsRaw(groups);
        }
        return FamilyInvitation.fromJson({
          'id': 'inv_${DateTime.now().millisecondsSinceEpoch}',
          'group_id': groupId,
          'group_name': g['name'] ?? 'Family Group',
          'invited_email': invitedUser.email,
          'status': 'accepted',
        });
      }
    }
    throw const ApiException(statusCode: 404, message: 'Family group not found.');
  }

  Future<List<FamilyInvitation>> listInvitations() async {
    final token = await _requireToken();
    if (AuthService.isLocalToken(token)) return const [];
    try {
      final res = await _client.getJson('/family/invitations', token: token);
      if (res is! List) return const [];
      return res
          .map((e) => FamilyInvitation.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<FamilyInvitation> respondInvitation(
    String invitationId, {
    required bool accept,
  }) async {
    final token = await _requireToken();
    final res = await _client.postJson(
      '/family/invitations/$invitationId/respond',
      token: token,
      body: {'action': accept ? 'accept' : 'reject'},
    );
    return FamilyInvitation.fromJson(res as Map<String, dynamic>);
  }

  Future<FamilyGroup> setMemberRole(
    String groupId,
    String memberUserId,
    String role,
  ) async {
    final token = await _requireToken();
    final res = await _client.patchJson(
      '/family/groups/$groupId/members/$memberUserId/role',
      token: token,
      body: {'role': role},
    );
    return FamilyGroup.fromJson(res as Map<String, dynamic>);
  }

  Future<FamilyGroup> removeMember(String groupId, String memberUserId) async {
    final token = await _requireToken();
    final res = await _client.deleteJson(
      '/family/groups/$groupId/members/$memberUserId',
      token: token,
    );
    return FamilyGroup.fromJson(res as Map<String, dynamic>);
  }

  Future<void> leaveGroup(String groupId) async {
    final token = await _requireToken();
    await _client.postJson('/family/groups/$groupId/leave', token: token);
  }

  Future<DirectMessageChannel> startDirectMessage({
    String? targetUserId,
    String? email,
  }) async {
    final token = await _requireToken();
    final res = await _client.postJson(
      '/family/dm',
      token: token,
      body: {
        'target_user_id': ?targetUserId,
        if (email != null) 'email': email.trim(),
      },
    );
    return DirectMessageChannel.fromJson(res as Map<String, dynamic>);
  }

  Future<List<ActiveSosRecord>> getActiveSos() async {
    final token = await _requireToken();
    if (AuthService.isLocalToken(token)) return const [];
    try {
      final res = await _client.getJson('/sos/active', token: token);
      if (res is! List) return const [];
      return res
          .map((e) => ActiveSosRecord.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  String generateSosClientId() {
    final rng = Random.secure();
    final hex = List.generate(
      16,
      (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    return 'rokkha-$hex';
  }

  Future<Map<String, dynamic>> activateSos({
    String? clientId,
    String? triggerSource,
    DateTime? savedAt,
    double? lat,
    double? lng,
    double? accuracyM,
    String? districtPcode,
    String? areaNote,
    List<String> needs = const ['evacuation'],
    int people = 1,
    bool seriousInjury = false,
    List<String> vulnerable = const [],
    String? contactName,
    String? contactPhone,
    String? note,
  }) async {
    final token = await _auth.getToken();
    final resolvedClientId = (clientId != null && clientId.length >= 32)
        ? clientId
        : generateSosClientId();
    final body = <String, dynamic>{
      'client_id': resolvedClientId,
      'needs': needs.isEmpty ? ['evacuation'] : needs,
      'people': people.clamp(1, 500),
      'serious_injury': seriousInjury,
      if (triggerSource != null && triggerSource.isNotEmpty)
        'trigger_source': triggerSource,
      if (savedAt != null) 'saved_at': savedAt.toUtc().toIso8601String(),
      if (vulnerable.isNotEmpty) 'vulnerable': vulnerable,
      if (contactName != null && contactName.isNotEmpty)
        'contact_name': contactName,
      if (contactPhone != null && contactPhone.isNotEmpty)
        'contact_phone': contactPhone,
      if (note != null && note.isNotEmpty) 'note': note,
      if (lat != null && lng != null) ...{
        'location': {
          'type': 'Point',
          'coordinates': [lng, lat],
        },
        'location_source': 'gps',
        'accuracy_m': ?accuracyM,
      } else if (districtPcode != null && districtPcode.isNotEmpty) ...{
        'place': {
          'district_pcode': districtPcode,
          if (areaNote != null && areaNote.isNotEmpty) 'area': areaNote,
        },
      },
    };
    final res = await _client.postJson('/sos', token: token, body: body);
    return res as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> resolveSosAsSafe(String requestId) async {
    final token = await _requireToken();
    final res = await _client.postJson(
      '/sos/$requestId/resolve',
      token: token,
    );
    return res as Map<String, dynamic>;
  }
}
