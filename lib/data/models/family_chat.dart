class ChatTokenPayload {
  const ChatTokenPayload({
    required this.apiKey,
    required this.token,
    required this.userId,
    required this.userName,
    this.avatarUrl,
  });

  final String apiKey;
  final String token;
  final String userId;
  final String userName;
  final String? avatarUrl;

  factory ChatTokenPayload.fromJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>? ?? const {};
    return ChatTokenPayload(
      apiKey: json['api_key'] as String? ?? '',
      token: json['token'] as String? ?? '',
      userId: user['id'] as String? ?? '',
      userName: user['name'] as String? ?? 'Rokkha User',
      avatarUrl: user['avatar_url'] as String?,
    );
  }
}

class FamilyMember {
  const FamilyMember({
    required this.userId,
    required this.name,
    this.email,
    this.avatarUrl,
    required this.role,
  });

  final String userId;
  final String name;
  final String? email;
  final String? avatarUrl;
  final String role;

  factory FamilyMember.fromJson(Map<String, dynamic> json) {
    return FamilyMember(
      userId: json['user_id'] as String? ?? '',
      name: json['name'] as String? ?? 'Rokkha User',
      email: json['email'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      role: json['role'] as String? ?? 'member',
    );
  }
}

class FamilyGroup {
  const FamilyGroup({
    required this.id,
    required this.name,
    this.avatarUrl,
    required this.createdBy,
    required this.inviteCode,
    required this.streamChannelType,
    required this.streamChannelId,
    required this.myRole,
    required this.members,
  });

  final String id;
  final String name;
  final String? avatarUrl;
  final String createdBy;
  final String inviteCode;
  final String streamChannelType;
  final String streamChannelId;
  final String myRole;
  final List<FamilyMember> members;

  String get cid => '$streamChannelType:$streamChannelId';
  bool get isAdmin => myRole == 'admin';

  factory FamilyGroup.fromJson(Map<String, dynamic> json) {
    final rawMembers = json['members'] as List<dynamic>? ?? const [];
    return FamilyGroup(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Family Group',
      avatarUrl: json['avatar_url'] as String?,
      createdBy: json['created_by'] as String? ?? '',
      inviteCode: json['invite_code'] as String? ?? '',
      streamChannelType: json['stream_channel_type'] as String? ?? 'messaging',
      streamChannelId: json['stream_channel_id'] as String? ?? '',
      myRole: json['my_role'] as String? ?? 'member',
      members: rawMembers
          .map((e) => FamilyMember.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class FamilyInvitation {
  const FamilyInvitation({
    required this.id,
    required this.groupId,
    required this.groupName,
    required this.invitedBy,
    required this.invitedByName,
    required this.status,
  });

  final String id;
  final String groupId;
  final String groupName;
  final String invitedBy;
  final String invitedByName;
  final String status;

  factory FamilyInvitation.fromJson(Map<String, dynamic> json) {
    return FamilyInvitation(
      id: json['id'] as String? ?? '',
      groupId: json['group_id'] as String? ?? '',
      groupName: json['group_name'] as String? ?? 'Family Group',
      invitedBy: json['invited_by'] as String? ?? '',
      invitedByName: json['invited_by_name'] as String? ?? 'Family Member',
      status: json['status'] as String? ?? 'pending',
    );
  }
}

class DirectMessageChannel {
  const DirectMessageChannel({
    required this.channelType,
    required this.channelId,
    required this.cid,
    required this.targetUserId,
    required this.targetUserName,
    this.targetUserEmail,
    this.targetUserAvatarUrl,
  });

  final String channelType;
  final String channelId;
  final String cid;
  final String targetUserId;
  final String targetUserName;
  final String? targetUserEmail;
  final String? targetUserAvatarUrl;

  factory DirectMessageChannel.fromJson(Map<String, dynamic> json) {
    final target = json['target_user'] as Map<String, dynamic>? ?? const {};
    return DirectMessageChannel(
      channelType: json['channel_type'] as String? ?? 'messaging',
      channelId: json['channel_id'] as String? ?? '',
      cid: json['cid'] as String? ?? '',
      targetUserId: target['id'] as String? ?? '',
      targetUserName: target['name'] as String? ?? 'Rokkha User',
      targetUserEmail: target['email'] as String?,
      targetUserAvatarUrl: target['avatar_url'] as String?,
    );
  }
}

class ActiveSosRecord {
  const ActiveSosRecord({
    required this.id,
    required this.userId,
    required this.userName,
    this.userAvatarUrl,
    required this.isMine,
    required this.sosState,
    required this.locationLabel,
    this.lat,
    this.lng,
    this.receivedAt,
  });

  final String id;
  final String userId;
  final String userName;
  final String? userAvatarUrl;
  final bool isMine;
  final String sosState;
  final String locationLabel;
  final double? lat;
  final double? lng;
  final DateTime? receivedAt;

  bool get hasCoordinates => lat != null && lng != null;

  factory ActiveSosRecord.fromJson(Map<String, dynamic> json) {
    double? lat;
    double? lng;
    final loc = json['location'];
    if (loc is Map<String, dynamic>) {
      final coords = loc['coordinates'];
      if (coords is List && coords.length == 2) {
        lng = (coords[0] as num?)?.toDouble();
        lat = (coords[1] as num?)?.toDouble();
      }
    }
    return ActiveSosRecord(
      id: json['id'] as String? ?? '',
      userId: json['user_id'] as String? ?? '',
      userName: json['user_name'] as String? ?? 'Rokkha User',
      userAvatarUrl: json['user_avatar_url'] as String?,
      isMine: json['is_mine'] as bool? ?? false,
      sosState: json['sos_state'] as String? ?? 'ACTIVE',
      locationLabel:
          json['location_label'] as String? ?? 'GPS location unavailable',
      lat: lat,
      lng: lng,
      receivedAt: json['received_at'] != null
          ? DateTime.tryParse(json['received_at'].toString())
          : null,
    );
  }
}
