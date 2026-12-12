enum ReportCategory {
  floodedRoad,
  blockedRoad,
  newVictimGroup,
  dangerousCurrent,
  medicalEmergency,
  damagedInfrastructure,
  otherHazard,
}

extension ReportCategoryX on ReportCategory {
  String get label => switch (this) {
        ReportCategory.floodedRoad => 'Flooded Road',
        ReportCategory.blockedRoad => 'Blocked Road / Bridge',
        ReportCategory.newVictimGroup => 'New Victim Group',
        ReportCategory.dangerousCurrent => 'Dangerous Water Current',
        ReportCategory.medicalEmergency => 'Medical Emergency',
        ReportCategory.damagedInfrastructure => 'Damaged Infrastructure',
        ReportCategory.otherHazard => 'Other Hazard',
      };
}

enum ReportSeverity { low, medium, high, critical }

extension ReportSeverityX on ReportSeverity {
  String get label => switch (this) {
        ReportSeverity.low => 'Low',
        ReportSeverity.medium => 'Medium',
        ReportSeverity.high => 'High',
        ReportSeverity.critical => 'Critical',
      };
}

enum ReportStatus {
  draft,
  submitted,
  underReview,
  verified,
  rejected,
  pendingSync,
}

extension ReportStatusX on ReportStatus {
  String get label => switch (this) {
        ReportStatus.draft => 'DRAFT',
        ReportStatus.submitted => 'SUBMITTED',
        ReportStatus.underReview => 'UNDER_REVIEW',
        ReportStatus.verified => 'VERIFIED',
        ReportStatus.rejected => 'REJECTED',
        ReportStatus.pendingSync => 'PENDING_SYNC',
      };
}

class FieldReport {
  const FieldReport({
    required this.id,
    required this.category,
    required this.location,
    required this.severity,
    required this.description,
    required this.status,
    required this.createdAt,
    this.lat,
    this.lng,
    this.simulatedPhotoName,
  });

  final String id;
  final ReportCategory category;
  final String location;
  final ReportSeverity severity;
  final String description;
  final ReportStatus status;
  final DateTime createdAt;
  final double? lat;
  final double? lng;
  final String? simulatedPhotoName;

  FieldReport copyWith({ReportStatus? status}) {
    return FieldReport(
      id: id,
      category: category,
      location: location,
      severity: severity,
      description: description,
      status: status ?? this.status,
      createdAt: createdAt,
      lat: lat,
      lng: lng,
      simulatedPhotoName: simulatedPhotoName,
    );
  }
}
