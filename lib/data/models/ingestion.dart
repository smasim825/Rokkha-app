class RiverFlowPoint {
  const RiverFlowPoint({
    required this.date,
    this.value,
    required this.isForecast,
    this.fetchedAt,
    this.source,
  });

  final String date;
  final double? value;
  final bool isForecast;
  final String? fetchedAt;
  final String? source;
}

enum FlowStatus { high2, high, usual, low, unknown }

enum FlowTrend { rising, falling, steady }

class RiverSite {
  const RiverSite({
    required this.siteId,
    required this.name,
    this.river,
    this.districtPcode,
    required this.lng,
    required this.lat,
    this.series = const [],
    this.latest,
    this.usual,
    this.ratio,
    this.status = FlowStatus.unknown,
    this.trend,
    this.change3d,
  });

  final String siteId;
  final String name;
  final String? river;
  final String? districtPcode;
  final double lng;
  final double lat;
  final List<RiverFlowPoint> series;
  final RiverFlowPoint? latest;
  final double? usual;
  final double? ratio;
  final FlowStatus status;
  final FlowTrend? trend;
  final double? change3d;

  factory RiverSite.fromSiteJson(Map<String, dynamic> json) {
    final loc = json['location'] as Map<String, dynamic>? ?? const {};
    final coords = loc['coordinates'] as List<dynamic>? ?? const [0, 0];
    return RiverSite(
      siteId: json['site_id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      river: json['river'] as String?,
      districtPcode: json['district_pcode'] as String?,
      lng: coords.isNotEmpty ? (coords[0] as num).toDouble() : 0.0,
      lat: coords.length > 1 ? (coords[1] as num).toDouble() : 0.0,
    );
  }

  RiverSite withSeries(List<RiverFlowPoint> points) {
    final observed =
        points.where((p) => !p.isForecast && p.value != null).toList();
    final latestPt = observed.isNotEmpty ? observed.last : null;
    double? usualVal;
    FlowTrend? trendVal;
    double? change3dVal;

    if (latestPt != null) {
      final latestDt = DateTime.tryParse('${latestPt.date}T00:00:00Z');
      if (latestDt != null) {
        final windowStart = latestDt.subtract(const Duration(days: 30));
        final window = observed.where((p) {
          final dt = DateTime.tryParse('${p.date}T00:00:00Z');
          return dt != null && dt.isBefore(latestDt) && !dt.isBefore(windowStart);
        }).toList();
        if (window.length >= 20) {
          usualVal = window.fold<double>(0, (s, p) => s + p.value!) /
              window.length;
        }
        final threeDaysAgo = latestDt.subtract(const Duration(days: 3));
        final before = observed.where((p) {
          final dt = DateTime.tryParse('${p.date}T00:00:00Z');
          return dt != null &&
              dt.year == threeDaysAgo.year &&
              dt.month == threeDaysAgo.month &&
              dt.day == threeDaysAgo.day;
        }).firstOrNull;
        if (before != null && before.value != null && before.value! > 0) {
          change3dVal = (latestPt.value! - before.value!) / before.value!;
          trendVal = change3dVal >= 0.05
              ? FlowTrend.rising
              : change3dVal <= -0.05
                  ? FlowTrend.falling
                  : FlowTrend.steady;
        }
      }
    }

    final ratioVal = (latestPt != null && usualVal != null && usualVal > 0)
        ? latestPt.value! / usualVal
        : null;
    final statusVal = ratioVal == null
        ? FlowStatus.unknown
        : ratioVal >= 2
            ? FlowStatus.high2
            : ratioVal >= 1.25
                ? FlowStatus.high
                : ratioVal >= 0.8
                    ? FlowStatus.usual
                    : FlowStatus.low;

    return RiverSite(
      siteId: siteId,
      name: name,
      river: river,
      districtPcode: districtPcode,
      lng: lng,
      lat: lat,
      series: points,
      latest: latestPt,
      usual: usualVal,
      ratio: ratioVal,
      status: statusVal,
      trend: trendVal,
      change3d: change3dVal,
    );
  }
}

class RainPoint {
  const RainPoint({required this.date, this.mm});
  final String date;
  final double? mm;
}

class RainForecastRow {
  const RainForecastRow({
    required this.districtPcode,
    this.fetchedAt,
    this.totalMm,
    required this.hoursCovered,
    this.windowStart,
    this.windowEnd,
  });

  final String districtPcode;
  final String? fetchedAt;
  final double? totalMm;
  final int hoursCovered;
  final String? windowStart;
  final String? windowEnd;

  factory RainForecastRow.fromJson(Map<String, dynamic> json) {
    return RainForecastRow(
      districtPcode: json['district_pcode'] as String? ?? '',
      fetchedAt: json['fetched_at'] as String?,
      totalMm: (json['total_mm'] as num?)?.toDouble(),
      hoursCovered: (json['hours_covered'] as num?)?.toInt() ?? 0,
      windowStart: json['window_start'] as String?,
      windowEnd: json['window_end'] as String?,
    );
  }
}
