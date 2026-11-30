class FacilityAsset {
  const FacilityAsset({
    required this.id,
    required this.name,
    required this.assetType,
    required this.lng,
    required this.lat,
    required this.criticality,
    this.occupancy,
    this.replacementValueBdt,
    this.source,
    this.notes,
    this.districtName,
    this.districtPcode,
  });

  final String id;
  final String name;
  final String assetType;
  final double lng;
  final double lat;
  final String criticality;
  final int? occupancy;
  final double? replacementValueBdt;
  final String? source;
  final String? notes;
  final String? districtName;
  final String? districtPcode;

  factory FacilityAsset.fromJson(Map<String, dynamic> json) {
    final loc = json['location'] as Map<String, dynamic>? ?? const {};
    final coords = loc['coordinates'] as List<dynamic>? ?? const [0, 0];
    final district = json['district'] as Map<String, dynamic>?;
    return FacilityAsset(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      name: json['name'] as String? ?? 'Unnamed facility',
      assetType: json['asset_type'] as String? ?? 'flood_shelter',
      lng: (coords.isNotEmpty ? (coords[0] as num).toDouble() : 0.0),
      lat: (coords.length > 1 ? (coords[1] as num).toDouble() : 0.0),
      criticality: json['criticality'] as String? ?? 'medium',
      occupancy: (json['occupancy'] as num?)?.toInt(),
      replacementValueBdt: (json['replacement_value_bdt'] as num?)?.toDouble(),
      source: json['source'] as String?,
      notes: json['notes'] as String?,
      districtName: district?['name'] as String?,
      districtPcode: district?['pcode'] as String?,
    );
  }
}

class AssetNearResult {
  const AssetNearResult({
    required this.asset,
    required this.distanceMeters,
    required this.distanceKilometers,
  });

  final FacilityAsset asset;
  final double distanceMeters;
  final double distanceKilometers;

  factory AssetNearResult.fromJson(Map<String, dynamic> json) {
    return AssetNearResult(
      asset: FacilityAsset.fromJson(
          json['asset'] as Map<String, dynamic>? ?? const {}),
      distanceMeters: (json['distance_meters'] as num?)?.toDouble() ?? 0.0,
      distanceKilometers:
          (json['distance_kilometers'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
