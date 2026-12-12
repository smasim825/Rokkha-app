class RescueAssignmentGroup {
  const RescueAssignmentGroup({
    required this.id,
    required this.kind,
    required this.people,
    required this.priority,
    this.needs = const [],
    this.vulnerable = const [],
    this.lng,
    this.lat,
    this.areaPcode,
    this.label,
  });

  final String id;
  final String kind;
  final int people;
  final String priority;
  final List<String> needs;
  final List<String> vulnerable;
  final double? lng;
  final double? lat;
  final String? areaPcode;
  final String? label;

  factory RescueAssignmentGroup.fromJson(Map<String, dynamic> json) {
    return RescueAssignmentGroup(
      id: (json['id'] ?? '').toString(),
      kind: (json['kind'] ?? 'sos').toString(),
      people: (json['people'] as num?)?.toInt() ?? 1,
      priority: (json['priority'] ?? 'medium').toString(),
      needs: (json['needs'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      vulnerable: (json['vulnerable'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      lng: (json['lng'] as num?)?.toDouble(),
      lat: (json['lat'] as num?)?.toDouble(),
      areaPcode: json['area_pcode'] as String?,
      label: json['label'] as String?,
    );
  }
}

class RescueAssignmentRoute {
  const RescueAssignmentRoute({
    this.coordinates = const [],
    this.distanceM,
    this.etaS,
    this.source,
    this.safety = 'unverified',
  });

  /// Coordinates in [lng, lat] order as returned by GeoJSON / backend.
  final List<List<double>> coordinates;
  final double? distanceM;
  final double? etaS;
  final String? source;
  final String safety;

  factory RescueAssignmentRoute.fromJson(Map<String, dynamic> json) {
    final rawCoords = json['coordinates'] as List<dynamic>?;
    final coords = <List<double>>[];
    if (rawCoords != null) {
      for (final pt in rawCoords) {
        if (pt is List && pt.length >= 2) {
          coords.add([
            (pt[0] as num).toDouble(),
            (pt[1] as num).toDouble(),
          ]);
        }
      }
    }
    return RescueAssignmentRoute(
      coordinates: coords,
      distanceM: (json['distance_m'] as num?)?.toDouble(),
      etaS: (json['eta_s'] as num?)?.toDouble(),
      source: json['source'] as String?,
      safety: (json['safety'] ?? 'unverified').toString(),
    );
  }
}

class RescueAssignmentHistoryStep {
  const RescueAssignmentHistoryStep({
    required this.status,
    required this.at,
    this.byName,
    this.byRole,
    this.note,
    this.reason,
  });

  final String status;
  final DateTime? at;
  final String? byName;
  final String? byRole;
  final String? note;
  final String? reason;

  factory RescueAssignmentHistoryStep.fromJson(Map<String, dynamic> json) {
    final by = json['by'] as Map<String, dynamic>?;
    return RescueAssignmentHistoryStep(
      status: (json['status'] ?? '').toString(),
      at: json['at'] != null ? DateTime.tryParse(json['at'].toString()) : null,
      byName: by?['name'] as String?,
      byRole: by?['role'] as String?,
      note: json['note'] as String?,
      reason: json['reason'] as String?,
    );
  }
}

class RescueAssignment {
  const RescueAssignment({
    required this.id,
    required this.reference,
    required this.status,
    required this.teamId,
    required this.teamName,
    this.teamColor,
    required this.group,
    this.route,
    this.reasons = const [],
    this.warnings = const [],
    this.note,
    this.assignedAt,
    this.acceptedAt,
    this.closedAt,
    this.peopleHelped,
    this.history = const [],
  });

  final String id;
  final String reference;
  final String status; // assigned | accepted | rescued | rejected | cancelled
  final String teamId;
  final String teamName;
  final String? teamColor;
  final RescueAssignmentGroup group;
  final RescueAssignmentRoute? route;
  final List<String> reasons;
  final List<String> warnings;
  final String? note;
  final DateTime? assignedAt;
  final DateTime? acceptedAt;
  final DateTime? closedAt;
  final int? peopleHelped;
  final List<RescueAssignmentHistoryStep> history;

  bool get isAssigned => status == 'assigned';
  bool get isAccepted => status == 'accepted';
  bool get isActive => isAssigned || isAccepted;

  factory RescueAssignment.fromJson(Map<String, dynamic> json) {
    final team = json['team'] as Map<String, dynamic>? ?? const {};
    final groupMap = json['group'] as Map<String, dynamic>? ?? const {};
    final routeMap = json['route'] as Map<String, dynamic>?;
    final rec = json['recommendation'] as Map<String, dynamic>?;
    final outcome = json['outcome'] as Map<String, dynamic>?;
    final rawHist = json['history'] as List<dynamic>? ?? const [];

    return RescueAssignment(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      reference: (json['reference'] ?? '').toString(),
      status: (json['status'] ?? 'assigned').toString(),
      teamId: (team['id'] ?? '').toString(),
      teamName: (team['name'] ?? 'Rescue Team').toString(),
      teamColor: team['color'] as String?,
      group: RescueAssignmentGroup.fromJson(groupMap),
      route: routeMap != null ? RescueAssignmentRoute.fromJson(routeMap) : null,
      reasons: (rec?['reasons'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      warnings: (rec?['warnings'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      note: json['note'] as String?,
      assignedAt: json['assigned_at'] != null
          ? DateTime.tryParse(json['assigned_at'].toString())
          : null,
      acceptedAt: json['accepted_at'] != null
          ? DateTime.tryParse(json['accepted_at'].toString())
          : null,
      closedAt: json['closed_at'] != null
          ? DateTime.tryParse(json['closed_at'].toString())
          : null,
      peopleHelped: (outcome?['people_helped'] as num?)?.toInt(),
      history: rawHist
          .map((e) => RescueAssignmentHistoryStep.fromJson(
              Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class RescueNotification {
  const RescueNotification({
    required this.id,
    this.assignmentId,
    required this.event,
    required this.title,
    required this.body,
    required this.read,
    this.createdAt,
  });

  final String id;
  final String? assignmentId;
  final String event;
  final String title;
  final String body;
  final bool read;
  final DateTime? createdAt;

  factory RescueNotification.fromJson(Map<String, dynamic> json) {
    return RescueNotification(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      assignmentId: json['assignment_id'] as String?,
      event: (json['event'] ?? '').toString(),
      title: (json['title'] ?? 'Mission Update').toString(),
      body: (json['body'] ?? '').toString(),
      read: json['read'] as bool? ?? false,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}
