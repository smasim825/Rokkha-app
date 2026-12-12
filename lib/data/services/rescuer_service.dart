import '../models/rescue_assignment.dart';
import 'api_client.dart';
import 'auth_service.dart';

class RescuerService {
  RescuerService({
    ApiClient? client,
    AuthService? auth,
  })  : _client = client ?? ApiClient(),
        _auth = auth ?? AuthService();

  final ApiClient _client;
  final AuthService _auth;

  Future<String> _requireToken() async {
    final token = await _auth.getToken();
    if (token == null || token.isEmpty || AuthService.isLocalToken(token)) {
      throw const ApiException(
        statusCode: 401,
        message: 'Live rescue server connection required.',
      );
    }
    return token;
  }

  Future<List<RescueAssignment>> getMyAssignments() async {
    final token = await _requireToken();
    final res = await _client.getJson(
      '/ops/assignments/mine',
      token: token,
    ) as Map<String, dynamic>;
    final list = res['assignments'] as List<dynamic>? ?? const [];
    return list
        .map((e) => RescueAssignment.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<RescueAssignment> acceptAssignment(String assignmentId) async {
    final token = await _requireToken();
    final res = await _client.postJson(
      '/ops/assignments/$assignmentId/accept',
      token: token,
      body: const <String, dynamic>{},
    ) as Map<String, dynamic>;
    return RescueAssignment.fromJson(res);
  }

  Future<RescueAssignment> rejectAssignment(
    String assignmentId, {
    required String reason,
    String? note,
  }) async {
    final token = await _requireToken();
    final res = await _client.postJson(
      '/ops/assignments/$assignmentId/reject',
      token: token,
      body: <String, dynamic>{
        'reason': reason,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    ) as Map<String, dynamic>;
    return RescueAssignment.fromJson(res);
  }

  Future<RescueAssignment> completeAssignment(
    String assignmentId, {
    required int peopleHelped,
    String? note,
  }) async {
    final token = await _requireToken();
    final res = await _client.postJson(
      '/ops/assignments/$assignmentId/complete',
      token: token,
      body: <String, dynamic>{
        'people_helped': peopleHelped,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    ) as Map<String, dynamic>;
    return RescueAssignment.fromJson(res);
  }

  Future<List<RescueNotification>> getNotifications({bool unread = false}) async {
    final token = await _requireToken();
    final res = await _client.getJson(
      '/ops/notifications',
      token: token,
      query: {'unread': unread ? 'true' : 'false'},
    ) as Map<String, dynamic>;
    final list = res['notifications'] as List<dynamic>? ?? const [];
    return list
        .map((e) =>
            RescueNotification.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> markNotificationRead(String notificationId) async {
    final token = await _requireToken();
    await _client.postJson(
      '/ops/notifications/$notificationId/read',
      token: token,
      body: const <String, dynamic>{},
    );
  }
}
