enum OpsMarkerKind {
  sos,
  victimGroup,
  floodedRoad,
  blockedRoad,
  shelter,
  otherTeam,
}

class OpsMapMarker {
  const OpsMapMarker({
    required this.id,
    required this.kind,
    required this.title,
    required this.location,
    required this.lat,
    required this.lng,
    required this.severity,
    required this.reportedTime,
    this.victimCount,
    this.assignmentStatus,
    this.verificationStatus,
    this.capacityLabel,
  });

  final String id;
  final OpsMarkerKind kind;
  final String title;
  final String location;
  final double lat;
  final double lng;
  final String severity;
  final String reportedTime;
  final int? victimCount;
  final String? assignmentStatus;
  final String? verificationStatus;
  final String? capacityLabel;
}
