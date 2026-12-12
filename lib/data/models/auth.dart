import 'asset.dart';
import 'geospatial.dart';
import 'prediction.dart';

class EmergencyContact {
  const EmergencyContact({
    required this.name,
    required this.phone,
    this.relation,
  });

  final String name;
  final String phone;
  final String? relation;

  factory EmergencyContact.fromJson(Map<String, dynamic> json) {
    return EmergencyContact(
      name: json['name'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      relation: json['relation'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'phone': phone,
        if (relation != null && relation!.trim().isNotEmpty)
          'relation': relation!.trim(),
      };
}

class MedicalProfile {
  const MedicalProfile({
    this.bloodGroup,
    this.medicalNotes,
    this.assistanceNeeds,
  });

  final String? bloodGroup;
  final String? medicalNotes;
  final String? assistanceNeeds;

  factory MedicalProfile.fromJson(Map<String, dynamic> json) {
    return MedicalProfile(
      bloodGroup: json['blood_group'] as String?,
      medicalNotes: json['medical_notes'] as String?,
      assistanceNeeds: json['assistance_needs'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'blood_group': bloodGroup,
        'medical_notes': medicalNotes,
        'assistance_needs': assistanceNeeds,
      };
}

class PhoneOtpPayload {
  const PhoneOtpPayload({
    required this.phone,
    required this.expiresInSeconds,
    required this.deliveryMode,
    this.demoOtp,
  });

  final String phone;
  final int expiresInSeconds;
  final String deliveryMode;
  final String? demoOtp;

  factory PhoneOtpPayload.fromJson(Map<String, dynamic> json) {
    return PhoneOtpPayload(
      phone: json['phone'] as String? ?? '',
      expiresInSeconds: (json['expires_in_seconds'] as num?)?.toInt() ?? 300,
      deliveryMode: json['delivery_mode'] as String? ?? 'demo',
      demoOtp: json['demo_otp'] as String?,
    );
  }
}

class UserSessionItem {
  const UserSessionItem({
    required this.id,
    required this.createdAt,
    required this.expiresAt,
    required this.isCurrent,
  });

  final String id;
  final String createdAt;
  final String expiresAt;
  final bool isCurrent;

  factory UserSessionItem.fromJson(Map<String, dynamic> json) {
    return UserSessionItem(
      id: json['id'] as String? ?? '',
      createdAt: json['created_at'] as String? ?? '',
      expiresAt: json['expires_at'] as String? ?? '',
      isCurrent: json['is_current'] as bool? ?? false,
    );
  }
}

class AccountUser {
  const AccountUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.phone,
    this.phoneVerified = false,
    this.avatarUrl,
    this.emergencyContacts = const [],
    this.medicalProfile,
    this.teamName,
    this.teamOrg,
    this.teamId,
    this.status = 'active',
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
  final bool phoneVerified;
  final String? avatarUrl;
  final List<EmergencyContact> emergencyContacts;
  final MedicalProfile? medicalProfile;
  final String? teamName;
  final String? teamOrg;
  final String? teamId;
  final String status; // "active" | "pending"

  bool get isRescuer => role == 'rescuer';
  bool get isActiveRescuer =>
      isRescuer && status == 'active' && teamId != null && teamId!.isNotEmpty;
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
    final rawContacts = json['emergency_contacts'] as List<dynamic>?;
    final rawMed = json['medical_profile'] as Map<String, dynamic>?;
    return AccountUser(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      role: json['role'] as String? ?? 'user',
      phone: json['phone'] as String?,
      phoneVerified: json['phone_verified'] as bool? ?? false,
      avatarUrl: json['avatar_url'] as String?,
      emergencyContacts: rawContacts
              ?.map((e) =>
                  EmergencyContact.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      medicalProfile:
          rawMed != null ? MedicalProfile.fromJson(rawMed) : null,
      teamName: team?['name'] as String?,
      teamOrg: team?['organization'] as String?,
      teamId: team?['id']?.toString(),
      status: (json['status'] ?? 'active').toString(),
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
