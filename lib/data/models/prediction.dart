class DistrictPrediction {
  const DistrictPrediction({
    required this.pcode,
    required this.name,
    required this.division,
    required this.targetDate,
    required this.status,
    this.probability,
    this.alertLevel,
    this.reason,
    this.rain1d,
    this.rain3d,
    this.lastFloodedShare,
    this.daysSinceLastObservation,
    this.recentRainDays,
    this.dataThrough,
    this.issuedAt,
  });

  final String pcode;
  final String name;
  final String division;
  final String targetDate;
  final String status; // "predicted" | "unsupported" | "inputs_missing"
  final double? probability;
  final String? alertLevel; // "none" | "watch" | "alert" | null
  final String? reason;
  final double? rain1d;
  final double? rain3d;
  final double? lastFloodedShare;
  final int? daysSinceLastObservation;
  final int? recentRainDays;
  final String? dataThrough;
  final String? issuedAt;

  factory DistrictPrediction.fromJson(Map<String, dynamic> json) {
    final features = json['features'] as Map<String, dynamic>?;
    return DistrictPrediction(
      pcode: json['pcode'] as String? ?? '',
      name: json['name'] as String? ?? '',
      division: json['division'] as String? ?? '',
      targetDate: json['target_date'] as String? ?? '',
      status: json['status'] as String? ?? 'inputs_missing',
      probability: (json['probability'] as num?)?.toDouble(),
      alertLevel: json['alert_level'] as String?,
      reason: json['reason'] as String?,
      rain1d: (features?['rain_1d'] as num?)?.toDouble(),
      rain3d: (features?['rain_3d'] as num?)?.toDouble(),
      lastFloodedShare: (features?['last_flooded_share'] as num?)?.toDouble(),
      daysSinceLastObservation:
          (features?['days_since_last_observation'] as num?)?.toInt(),
      recentRainDays: (features?['recent_rain_days'] as num?)?.toInt(),
      dataThrough: json['data_through'] as String?,
      issuedAt: json['issued_at'] as String?,
    );
  }
}

class ModelStatus {
  const ModelStatus({
    required this.status,
    this.message,
    this.version,
    this.trainedOn,
    this.algorithm,
    this.whatIsPredicted,
    this.issueTime,
    this.testResults,
    this.featureNames = const [],
  });

  final String status;
  final String? message;
  final String? version;
  final String? trainedOn;
  final String? algorithm;
  final String? whatIsPredicted;
  final String? issueTime;
  final Map<String, dynamic>? testResults;
  final List<String> featureNames;

  factory ModelStatus.fromJson(Map<String, dynamic> json) {
    final model = json['model'] as Map<String, dynamic>?;
    return ModelStatus(
      status: json['status'] as String? ?? 'unknown',
      message: json['message'] as String?,
      version: (model?['model_version'] ?? model?['version']) as String?,
      trainedOn: model?['trained_on'] as String?,
      algorithm: model?['algorithm'] as String?,
      whatIsPredicted: model?['what_is_predicted'] as String?,
      issueTime: model?['issue_time'] as String?,
      testResults: model?['test_results'] as Map<String, dynamic>?,
      featureNames: (model?['feature_names'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }
}
