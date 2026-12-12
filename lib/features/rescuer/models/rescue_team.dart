enum TeamOperationalStatus {
  available,
  busy,
  onSite,
  returning,
  temporarilyUnavailable,
}

extension TeamOperationalStatusX on TeamOperationalStatus {
  String get label => switch (this) {
        TeamOperationalStatus.available => 'AVAILABLE',
        TeamOperationalStatus.busy => 'BUSY',
        TeamOperationalStatus.onSite => 'ON_SITE',
        TeamOperationalStatus.returning => 'RETURNING',
        TeamOperationalStatus.temporarilyUnavailable =>
          'TEMPORARILY_UNAVAILABLE',
      };

  String get display => switch (this) {
        TeamOperationalStatus.available => 'Available',
        TeamOperationalStatus.busy => 'Busy',
        TeamOperationalStatus.onSite => 'On Site',
        TeamOperationalStatus.returning => 'Returning',
        TeamOperationalStatus.temporarilyUnavailable => 'Unavailable',
      };
}

class TeamMember {
  const TeamMember({
    required this.id,
    required this.name,
    required this.role,
    required this.available,
    required this.capability,
  });

  final String id;
  final String name;
  final String role;
  final bool available;
  final String capability;

  TeamMember copyWith({bool? available}) {
    return TeamMember(
      id: id,
      name: name,
      role: role,
      available: available ?? this.available,
      capability: capability,
    );
  }
}

class EquipmentItem {
  const EquipmentItem({
    required this.id,
    required this.name,
    required this.available,
    required this.quantity,
  });

  final String id;
  final String name;
  final bool available;
  final int quantity;

  EquipmentItem copyWith({bool? available}) {
    return EquipmentItem(
      id: id,
      name: name,
      available: available ?? this.available,
      quantity: quantity,
    );
  }
}

class RescueTeamProfile {
  const RescueTeamProfile({
    required this.teamId,
    required this.teamName,
    required this.leaderName,
    required this.registeredBase,
    required this.baseLat,
    required this.baseLng,
    required this.status,
    required this.capabilities,
    required this.equipment,
    required this.members,
    required this.gpsSharingEnabled,
  });

  final String teamId;
  final String teamName;
  final String leaderName;
  final String registeredBase;
  final double baseLat;
  final double baseLng;
  final TeamOperationalStatus status;
  final Map<String, bool> capabilities;
  final List<EquipmentItem> equipment;
  final List<TeamMember> members;
  final bool gpsSharingEnabled;

  int get totalRescuers => members.length;
  int get availableRescuers => members.where((m) => m.available).length;

  RescueTeamProfile copyWith({
    TeamOperationalStatus? status,
    Map<String, bool>? capabilities,
    List<EquipmentItem>? equipment,
    List<TeamMember>? members,
    bool? gpsSharingEnabled,
  }) {
    return RescueTeamProfile(
      teamId: teamId,
      teamName: teamName,
      leaderName: leaderName,
      registeredBase: registeredBase,
      baseLat: baseLat,
      baseLng: baseLng,
      status: status ?? this.status,
      capabilities: capabilities ?? this.capabilities,
      equipment: equipment ?? this.equipment,
      members: members ?? this.members,
      gpsSharingEnabled: gpsSharingEnabled ?? this.gpsSharingEnabled,
    );
  }
}
