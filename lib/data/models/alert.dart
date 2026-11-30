class ExposureMetric {
  const ExposureMetric({
    required this.assets,
    required this.occupancy,
    required this.replacementValueBdt,
  });

  final int assets;
  final int occupancy;
  final double replacementValueBdt;

  factory ExposureMetric.fromJson(Map<String, dynamic> json) {
    return ExposureMetric(
      assets: (json['assets'] as num?)?.toInt() ?? 0,
      occupancy: (json['occupancy'] as num?)?.toInt() ?? 0,
      replacementValueBdt:
          (json['replacement_value_bdt'] as num?)?.toDouble() ?? 0,
    );
  }
}

class AtRiskAssetSummary {
  const AtRiskAssetSummary({
    required this.assetId,
    required this.name,
    required this.assetType,
    required this.criticality,
    required this.occupancy,
    required this.observedFlooding,
    required this.modelledHazard10yr,
    required this.modelledHazard100yr,
  });

  final String assetId;
  final String name;
  final String assetType;
  final String criticality;
  final int occupancy;
  final bool observedFlooding;
  final bool modelledHazard10yr;
  final bool modelledHazard100yr;

  factory AtRiskAssetSummary.fromJson(Map<String, dynamic> json) {
    final flags = json['flags'] as Map<String, dynamic>? ?? const {};
    return AtRiskAssetSummary(
      assetId: json['asset_id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      assetType: json['asset_type'] as String? ?? '',
      criticality: json['criticality'] as String? ?? 'medium',
      occupancy: (json['occupancy'] as num?)?.toInt() ?? 0,
      observedFlooding: flags['observed_flooding'] == true,
      modelledHazard10yr: flags['modelled_hazard_10yr'] == true,
      modelledHazard100yr: flags['modelled_hazard_100yr'] == true,
    );
  }
}

class AssetsAtRisk {
  const AssetsAtRisk({
    required this.total,
    required this.withObservedFlooding,
    required this.withModelledHazard10yr,
    required this.assets,
  });

  final ExposureMetric total;
  final ExposureMetric withObservedFlooding;
  final ExposureMetric withModelledHazard10yr;
  final List<AtRiskAssetSummary> assets;

  factory AssetsAtRisk.fromJson(Map<String, dynamic> json) {
    return AssetsAtRisk(
      total: ExposureMetric.fromJson(
          json['total'] as Map<String, dynamic>? ?? const {}),
      withObservedFlooding: ExposureMetric.fromJson(
          json['with_observed_flooding'] as Map<String, dynamic>? ?? const {}),
      withModelledHazard10yr: ExposureMetric.fromJson(
          json['with_modelled_hazard_10yr'] as Map<String, dynamic>? ??
              const {}),
      assets: (json['assets'] as List<dynamic>?)
              ?.map((e) =>
                  AtRiskAssetSummary.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }
}

class AlertItem {
  const AlertItem({
    required this.alertId,
    required this.level,
    required this.pcode,
    required this.districtName,
    required this.division,
    required this.targetDate,
    required this.probability,
    required this.message,
    this.assetsAtRisk,
    required this.issuedAt,
  });

  final String alertId;
  final String level; // "watch" | "alert"
  final String pcode;
  final String districtName;
  final String division;
  final String targetDate;
  final double probability;
  final String message;
  final AssetsAtRisk? assetsAtRisk;
  final String issuedAt;

  factory AlertItem.fromJson(Map<String, dynamic> json) {
    final district = json['district'] as Map<String, dynamic>? ?? const {};
    final aar = json['assets_at_risk'] as Map<String, dynamic>?;
    return AlertItem(
      alertId: json['alert_id'] as String? ?? '',
      level: json['level'] as String? ?? 'watch',
      pcode: district['pcode'] as String? ?? '',
      districtName: district['name'] as String? ?? '',
      division: district['division'] as String? ?? '',
      targetDate: json['target_date'] as String? ?? '',
      probability: (json['probability'] as num?)?.toDouble() ?? 0.0,
      message: json['message'] as String? ?? '',
      assetsAtRisk: aar != null ? AssetsAtRisk.fromJson(aar) : null,
      issuedAt: json['issued_at'] as String? ?? '',
    );
  }
}
