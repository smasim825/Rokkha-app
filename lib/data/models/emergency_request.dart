class EmergencyAssignedTeam {
  const EmergencyAssignedTeam({
    required this.id,
    required this.name,
  });

  final String id;
  final String name;

  factory EmergencyAssignedTeam.fromJson(Map<String, dynamic> json) {
    return EmergencyAssignedTeam(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name};
}

/// Predefined static rescue teams matching the Next.js moderator-api.
const List<EmergencyAssignedTeam> kPredefinedRescueTeams = [
  EmergencyAssignedTeam(id: 'team_alpha', name: 'Rescue Team Alpha'),
  EmergencyAssignedTeam(id: 'team_beta', name: 'Rescue Team Beta'),
  EmergencyAssignedTeam(id: 'team_gamma', name: 'Rescue Team Gamma'),
];

class EmergencyRequestLocation {
  const EmergencyRequestLocation({
    required this.latitude,
    required this.longitude,
    required this.address,
  });

  final double latitude;
  final double longitude;
  final String address;

  factory EmergencyRequestLocation.fromJson(Map<String, dynamic> json) {
    return EmergencyRequestLocation(
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      address: (json['address'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'latitude': latitude,
        'longitude': longitude,
        'address': address,
      };
}

class EmergencyRequestModel {
  const EmergencyRequestModel({
    required this.id,
    required this.description,
    required this.location,
    required this.status,
    this.assignedTeam,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String description;
  final EmergencyRequestLocation location;
  final String status; // pending | assigned | in_progress | completed
  final EmergencyAssignedTeam? assignedTeam;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory EmergencyRequestModel.fromJson(Map<String, dynamic> json) {
    final teamRaw = json['assignedTeam'];
    final locRaw = json['location'] as Map<String, dynamic>? ?? const {};
    return EmergencyRequestModel(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      location: EmergencyRequestLocation.fromJson(locRaw),
      status: (json['status'] ?? 'pending').toString(),
      assignedTeam: teamRaw is Map<String, dynamic>
          ? EmergencyAssignedTeam.fromJson(teamRaw)
          : null,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
    );
  }
}
