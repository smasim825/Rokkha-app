import 'package:latlong2/latlong.dart';

enum DemoMissionStatus {
  assigned,
  accepted,
  enRoute,
  onSite,
  rescued,
  rejected,
  cancelled,
  reassigned,
}

extension DemoMissionStatusX on DemoMissionStatus {
  String get label => switch (this) {
        DemoMissionStatus.assigned => 'ASSIGNED',
        DemoMissionStatus.accepted => 'ACCEPTED',
        DemoMissionStatus.enRoute => 'EN_ROUTE',
        DemoMissionStatus.onSite => 'ON_SITE',
        DemoMissionStatus.rescued => 'RESCUED',
        DemoMissionStatus.rejected => 'REJECTED',
        DemoMissionStatus.cancelled => 'CANCELLED',
        DemoMissionStatus.reassigned => 'REASSIGNED',
      };

  bool get isActive =>
      this == DemoMissionStatus.assigned ||
      this == DemoMissionStatus.accepted ||
      this == DemoMissionStatus.enRoute ||
      this == DemoMissionStatus.onSite;
}

class MissionRouteOption {
  const MissionRouteOption({
    required this.id,
    required this.name,
    required this.distanceKm,
    required this.etaMinutes,
    required this.riskLevel,
    required this.isSafest,
    required this.points,
    this.notes,
  });

  final String id;
  final String name;
  final double distanceKm;
  final int etaMinutes;
  final String riskLevel; // Low | Medium | High | Unverified
  final bool isSafest;
  final List<LatLng> points;
  final String? notes;
}

class DemoMission {
  const DemoMission({
    required this.missionId,
    required this.locationName,
    required this.victimCount,
    required this.vulnerableCount,
    required this.severity,
    required this.distanceKm,
    required this.etaMinutes,
    required this.routeRisk,
    required this.status,
    required this.lat,
    required this.lng,
    this.requiredCapabilities = const [],
    this.safestRoute,
    this.shortestRoute,
    this.notes,
    this.assignedAt,
    this.completedAt,
    this.rescuedCount,
    this.stillNeedsHelp = 0,
  });

  final String missionId;
  final String locationName;
  final int victimCount;
  final int vulnerableCount;
  final String severity; // Critical | High | Medium
  final double distanceKm;
  final int etaMinutes;
  final String routeRisk; // Low | Medium | High
  final DemoMissionStatus status;
  final double lat;
  final double lng;
  final List<String> requiredCapabilities;
  final MissionRouteOption? safestRoute;
  final MissionRouteOption? shortestRoute;
  final String? notes;
  final DateTime? assignedAt;
  final DateTime? completedAt;
  final int? rescuedCount;
  final int stillNeedsHelp;

  DemoMission copyWith({
    DemoMissionStatus? status,
    String? notes,
    DateTime? completedAt,
    int? rescuedCount,
    int? stillNeedsHelp,
  }) {
    return DemoMission(
      missionId: missionId,
      locationName: locationName,
      victimCount: victimCount,
      vulnerableCount: vulnerableCount,
      severity: severity,
      distanceKm: distanceKm,
      etaMinutes: etaMinutes,
      routeRisk: routeRisk,
      status: status ?? this.status,
      lat: lat,
      lng: lng,
      requiredCapabilities: requiredCapabilities,
      safestRoute: safestRoute,
      shortestRoute: shortestRoute,
      notes: notes ?? this.notes,
      assignedAt: assignedAt,
      completedAt: completedAt ?? this.completedAt,
      rescuedCount: rescuedCount ?? this.rescuedCount,
      stillNeedsHelp: stillNeedsHelp ?? this.stillNeedsHelp,
    );
  }
}
