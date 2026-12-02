import 'asset.dart';
import 'geospatial.dart';
import 'prediction.dart';

class AccountUser {
  const AccountUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.phone,
    this.teamName,
    this.teamOrg,
    this.lng,
    this.lat,
    this.locationLabel,
    this.districtPcode,
    this.districtName,
    this.districtDivision,
    this.locationUpdatedAt,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String email;
  final String role; // "user" | "rescuer" | "admin"
  final String? phone;
  final String? teamName;
  final String? teamOrg;
  final double? lng;
  final double? lat;
  final String? locationLabel;
  final String? districtPcode;
  final String? districtName;
  final String? districtDivision;
  final String? locationUpdatedAt;
  final String createdAt;

  factory AccountUser.fromJson(Map<String, dynamic> json) {
    final team = json['team'] as Map<String, dynamic>?;
    final loc = json['location'] as Map<String, dynamic>?;
    final coords = loc?['coordinates'] as List<dynamic>?;
    final dist = json['district'] as Map<String, dynamic>?;
    return AccountUser(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      role: json['role'] as String? ?? 'user',
      phone: json['phone'] as String?,
      teamName: team?['name'] as String?,
      teamOrg: team?['organization'] as String?,
      lng: coords != null && coords.isNotEmpty
          ? (coords[0] as num).toDouble()
          : null,
      lat: coords != null && coords.length > 1
          ? (coords[1] as num).toDouble()
          : null,
      locationLabel: json['location_label'] as String?,
      districtPcode: dist?['pcode'] as String?,
      districtName: dist?['name'] as String?,
      districtDivision: dist?['division'] as String?,
      locationUpdatedAt: json['location_updated_at'] as String?,
      createdAt: json['created_at'] as String? ?? '',
    );
  }
}

class LocationReport {
  const LocationReport({
    required this.targetDate,
    required this.lng,
    required this.lat,
    this.locationLabel,
    required this.districtName,
    required this.districtPcode,
    required this.division,
    required this.forecastStatus,
    this.forecast,
    this.districtHistory,
    this.cellHistory,
    this.nearestAssets = const [],
    required this.nearestAssetsRadiusMeters,
  });

  final String targetDate;
  final double lng;
  final double lat;
  final String? locationLabel;
  final String districtName;
  final String districtPcode;
  final String division;
  final String forecastStatus;
  final DistrictPrediction? forecast;
  final DistrictFloodSummary? districtHistory;
  final CellFloodHazard? cellHistory;
  final List<AssetNearResult> nearestAssets;
  final int nearestAssetsRadiusMeters;

  factory LocationReport.fromJson(Map<String, dynamic> json) {
    final loc = json['location'] as Map<String, dynamic>? ?? const {};
    final coords = loc['coordinates'] as List<dynamic>? ?? const [0, 0];
    final dist = json['district'] as Map<String, dynamic>? ?? const {};
    final fc = json['forecast'] as Map<String, dynamic>?;
    final fh = json['flood_history'] as Map<String, dynamic>? ?? const {};
    final distHist = fh['district'] as Map<String, dynamic>?;
    final cellHist = fh['cell'] as Map<String, dynamic>?;
    return LocationReport(
      targetDate: json['target_date'] as String? ?? '',
      lng: coords.isNotEmpty ? (coords[0] as num).toDouble() : 0.0,
      lat: coords.length > 1 ? (coords[1] as num).toDouble() : 0.0,
      locationLabel: json['location_label'] as String?,
      districtName: dist['name'] as String? ?? '',
      districtPcode: dist['pcode'] as String? ?? '',
      division: dist['division'] as String? ?? '',
      forecastStatus:
          json['forecast_status'] as String? ?? 'no_forecast_for_this_day',
      forecast: fc != null ? DistrictPrediction.fromJson(fc) : null,
      districtHistory: distHist != null
          ? DistrictFloodSummary.fromJson({...dist, ...distHist})
          : null,
      cellHistory: cellHist != null ? CellFloodHazard.fromJson(cellHist) : null,
      nearestAssets: (json['nearest_assets'] as List<dynamic>?)
              ?.map((e) => AssetNearResult.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      nearestAssetsRadiusMeters:
          (json['nearest_assets_radius_meters'] as num?)?.toInt() ?? 5000,
    );
  }
}

class Announcement {
  const Announcement({
    required this.id,
    required this.title,
    required this.body,
    required this.severity,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String body;
  final String severity;
  final String createdAt;

  factory Announcement.fromJson(Map<String, dynamic> json) {
    return Announcement(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      title: json['title'] as String? ?? '',
      body: json['body'] as String? ?? json['message'] as String? ?? '',
      severity: json['severity'] as String? ?? 'info',
      createdAt: json['created_at'] as String? ?? '',
    );
  }
}
