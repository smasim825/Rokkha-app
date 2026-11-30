class HazardDepth {
  const HazardDepth({
    required this.returnPeriodYears,
    this.depthClass,
    this.depthLabel,
  });

  final int returnPeriodYears;
  final int? depthClass;
  final String? depthLabel;

  factory HazardDepth.fromJson(Map<String, dynamic> json) {
    return HazardDepth(
      returnPeriodYears: (json['return_period_years'] as num?)?.toInt() ?? 0,
      depthClass: (json['depth_class'] as num?)?.toInt(),
      depthLabel: json['depth_label'] as String?,
    );
  }
}

class DistrictFloodSummary {
  const DistrictFloodSummary({
    required this.pcode,
    required this.name,
    required this.division,
    this.rank,
    this.eventsObserved,
    this.eventsFlooded,
    this.maxFloodedShare,
  });

  final String pcode;
  final String name;
  final String division;
  final int? rank;
  final int? eventsObserved;
  final int? eventsFlooded;
  final double? maxFloodedShare;

  factory DistrictFloodSummary.fromJson(Map<String, dynamic> json) {
    return DistrictFloodSummary(
      pcode: json['pcode'] as String? ?? '',
      name: json['name'] as String? ?? '',
      division: json['division'] as String? ?? '',
      rank: (json['rank'] as num?)?.toInt(),
      eventsObserved: (json['events_observed'] as num?)?.toInt(),
      eventsFlooded: (json['events_flooded'] as num?)?.toInt(),
      maxFloodedShare: (json['max_flooded_share'] as num?)?.toDouble(),
    );
  }
}

class CellFloodHazard {
  const CellFloodHazard({
    required this.timesObserved,
    required this.timesFlooded,
    this.observedEventIds = const [],
    this.floodedEventIds = const [],
    this.hazard = const [],
    this.permanentWater = false,
    this.gridCellSizeM,
  });

  final int timesObserved;
  final int timesFlooded;
  final List<String> observedEventIds;
  final List<String> floodedEventIds;
  final List<HazardDepth> hazard;
  final bool permanentWater;
  final int? gridCellSizeM;

  factory CellFloodHazard.fromJson(Map<String, dynamic> json) {
    return CellFloodHazard(
      timesObserved: (json['times_observed'] as num?)?.toInt() ?? 0,
      timesFlooded: (json['times_flooded'] as num?)?.toInt() ?? 0,
      observedEventIds: (json['observed_event_ids'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      floodedEventIds: (json['flooded_event_ids'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      hazard: (json['hazard'] as List<dynamic>?)
              ?.map((e) => HazardDepth.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      permanentWater: json['permanent_water'] == true,
      gridCellSizeM: (json['grid_cell_size_m'] as num?)?.toInt(),
    );
  }
}

class PointFloodCheck {
  const PointFloodCheck({
    this.district,
    this.cell,
    this.attribution,
    this.limitations = const [],
  });

  final DistrictFloodSummary? district;
  final CellFloodHazard? cell;
  final String? attribution;
  final List<String> limitations;

  factory PointFloodCheck.fromJson(Map<String, dynamic> json) {
    final d = json['district'] as Map<String, dynamic>?;
    final c = json['cell'] as Map<String, dynamic>?;
    final lim = json['limitations'];
    return PointFloodCheck(
      district: d != null ? DistrictFloodSummary.fromJson(d) : null,
      cell: c != null ? CellFloodHazard.fromJson(c) : null,
      attribution: json['attribution']?.toString(),
      limitations: lim is List ? lim.map((e) => e.toString()).toList() : const [],
    );
  }
}

class SatelliteObservation {
  const SatelliteObservation({
    required this.date,
    required this.observedShare,
    required this.floodedShare,
    this.advisoryShare,
    this.flooded,
  });

  final String date;
  final double observedShare;
  final double floodedShare;
  final double? advisoryShare;
  final bool? flooded;

  factory SatelliteObservation.fromJson(Map<String, dynamic> json) {
    return SatelliteObservation(
      date: json['date'] as String? ?? '',
      observedShare: (json['observed_share'] as num?)?.toDouble() ?? 0.0,
      floodedShare: (json['flooded_share'] as num?)?.toDouble() ?? 0.0,
      advisoryShare: (json['advisory_share'] as num?)?.toDouble(),
      flooded: json['flooded'] as bool?,
    );
  }
}

class DistrictLatestObservation {
  const DistrictLatestObservation({
    required this.pcode,
    required this.name,
    required this.division,
    required this.observable,
    this.observation,
    this.daysAgo,
  });

  final String pcode;
  final String name;
  final String division;
  final bool observable;
  final SatelliteObservation? observation;
  final int? daysAgo;

  factory DistrictLatestObservation.fromJson(Map<String, dynamic> json) {
    final obs = json['observation'] as Map<String, dynamic>?;
    return DistrictLatestObservation(
      pcode: json['pcode'] as String? ?? '',
      name: json['name'] as String? ?? '',
      division: json['division'] as String? ?? '',
      observable: json['observable'] != false,
      observation: obs != null ? SatelliteObservation.fromJson(obs) : null,
      daysAgo: (json['days_ago'] as num?)?.toInt(),
    );
  }
}

class DistrictHistoryRow {
  const DistrictHistoryRow({
    required this.pcode,
    required this.name,
    required this.division,
    required this.eventsObserved,
    required this.eventsFlooded,
    this.maxFloodedShare,
    this.hazardShare10yr,
    this.hazardShare100yr,
    this.rank,
  });

  final String pcode;
  final String name;
  final String division;
  final int eventsObserved;
  final int eventsFlooded;
  final double? maxFloodedShare;
  final double? hazardShare10yr;
  final double? hazardShare100yr;
  final int? rank;

  factory DistrictHistoryRow.fromJson(Map<String, dynamic> json) {
    return DistrictHistoryRow(
      pcode: json['pcode'] as String? ?? '',
      name: json['name'] as String? ?? '',
      division: json['division'] as String? ?? '',
      eventsObserved: (json['events_observed'] as num?)?.toInt() ?? 0,
      eventsFlooded: (json['events_flooded'] as num?)?.toInt() ?? 0,
      maxFloodedShare: (json['max_flooded_share'] as num?)?.toDouble(),
      hazardShare10yr: (json['hazard_share_10yr'] as num?)?.toDouble(),
      hazardShare100yr: (json['hazard_share_100yr'] as num?)?.toDouble(),
      rank: (json['rank'] as num?)?.toInt(),
    );
  }
}

class PlaceNameAnswer {
  const PlaceNameAnswer({
    this.placeName,
    this.upazilaName,
    this.districtName,
    this.divisionName,
  });

  final String? placeName;
  final String? upazilaName;
  final String? districtName;
  final String? divisionName;

  factory PlaceNameAnswer.fromJson(Map<String, dynamic> json) {
    return PlaceNameAnswer(
      placeName: (json['place_name'] ?? json['label'] ?? json['name']) as String?,
      upazilaName: (json['upazila']?['name'] ?? json['upazila_name']) as String?,
      districtName: (json['district']?['name'] ?? json['district_name']) as String?,
      divisionName: (json['division']?['name'] ?? json['division_name']) as String?,
    );
  }
}
