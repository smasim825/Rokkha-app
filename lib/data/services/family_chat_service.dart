import 'dart:math';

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

  Future<List<FamilyGroup>> listGroups() async {
    final token = await _requireToken();
    final res = await _client.getJson('/family/groups', token: token);
    if (res is! List) return const [];
    return res
        .map((e) => FamilyGroup.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<FamilyGroup> createGroup(String name) async {
    final token = await _requireToken();
    final res = await _client.postJson(
      '/family/groups',
      token: token,
      body: {'name': name.trim()},
    );
    return FamilyGroup.fromJson(res as Map<String, dynamic>);
  }

  Future<FamilyGroup> joinByCode(String inviteCode) async {
    final token = await _requireToken();
    final res = await _client.postJson(
      '/family/groups/join',
      token: token,
      body: {'invite_code': inviteCode.trim()},
    );
    return FamilyGroup.fromJson(res as Map<String, dynamic>);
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
    final res = await _client.postJson(
      '/family/groups/$groupId/invite',
      token: token,
      body: {'email': email.trim()},
    );
    return FamilyInvitation.fromJson(res as Map<String, dynamic>);
  }

  Future<List<FamilyInvitation>> listInvitations() async {
    final token = await _requireToken();
    final res = await _client.getJson('/family/invitations', token: token);
    if (res is! List) return const [];
    return res
        .map((e) => FamilyInvitation.fromJson(e as Map<String, dynamic>))
        .toList();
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
    final res = await _client.getJson('/sos/active', token: token);
    if (res is! List) return const [];
    return res
        .map((e) => ActiveSosRecord.fromJson(e as Map<String, dynamic>))
        .toList();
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
