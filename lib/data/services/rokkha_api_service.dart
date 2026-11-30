import '../../core/config/api_config.dart';
import '../../core/utils/formatters.dart';
import '../models/alert.dart';
import '../models/asset.dart';
import '../models/auth.dart';
import '../models/geospatial.dart';
import '../models/ingestion.dart';
import '../models/prediction.dart';
import 'api_client.dart';

class RokkhaApiService {
  RokkhaApiService({ApiClient? client}) : _client = client ?? ApiClient();

  final ApiClient _client;

  Future<bool> checkHealth() async {
    try {
      final res = await _client.getJson(
        '/health',
        timeout: ApiConfig.coldStartTimeout,
      );
      return res is Map<String, dynamic> && res['status'] == 'healthy';
    } catch (_) {
      return false;
    }
  }

  Future<ModelStatus> getModelStatus() async {
    final res = await _client.getJson('/predictions/model');
    return ModelStatus.fromJson(res as Map<String, dynamic>);
  }

  Future<List<DistrictPrediction>> getPredictions(String targetDate) async {
    try {
      final res = await _client.getJson(
        '/predictions',
        query: {'target_date': targetDate},
      );
      if (res is Map<String, dynamic>) {
        final rows = res['predictions'] as List<dynamic>? ?? const [];
        return rows
            .map((e) => DistrictPrediction.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } on ApiException catch (e) {
      if (e.statusCode == 404) return const [];
      rethrow;
    }
    return const [];
  }

  Future<List<AlertItem>> getAlerts(
    String targetDate, {
    String minLevel = 'watch',
  }) async {
    try {
      final res = await _client.getJson(
        '/alerts',
        query: {'target_date': targetDate, 'min_level': minLevel},
      );
      if (res is Map<String, dynamic>) {
        final rows = res['alerts'] as List<dynamic>? ?? const [];
        return rows
            .map((e) => AlertItem.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } on ApiException catch (e) {
      if (e.statusCode == 404) return const [];
      rethrow;
    }
    return const [];
  }

  Future<PointFloodCheck> checkPointFlood(double lng, double lat) async {
    final res = await _client.postJson(
      '/geospatial/flood/check',
      body: {
        'point': {
          'type': 'Point',
          'coordinates': [lng, lat],
        },
      },
    );
    return PointFloodCheck.fromJson(res as Map<String, dynamic>);
  }

  Future<PlaceNameAnswer?> getPlaceName(double lng, double lat) async {
    try {
      final res = await _client.getJson(
        '/geospatial/place-name',
        query: {'lng': lng.toString(), 'lat': lat.toString()},
      );
      if (res is Map<String, dynamic>) {
        return PlaceNameAnswer.fromJson(res);
      }
    } catch (_) {
      // Optional enrichment; caller falls back to district name.
    }
    return null;
  }

  Future<List<DistrictHistoryRow>> getFloodDistricts() async {
    final res = await _client.getJson('/geospatial/flood/districts');
    if (res is Map<String, dynamic>) {
      final rows = res['districts'] as List<dynamic>? ?? const [];
      return rows
          .map((e) => DistrictHistoryRow.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    return const [];
  }

  Future<List<DistrictLatestObservation>> getLatestSatelliteObservations() async {
    final res = await _client
        .getJson('/geospatial/flood/satellite-observations/latest');
    if (res is Map<String, dynamic>) {
      final rows = res['districts'] as List<dynamic>? ?? const [];
      return rows
          .map((e) =>
              DistrictLatestObservation.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    return const [];
  }

  Future<List<SatelliteObservation>> getDistrictSatelliteObservations(
    String pcode, {
    String? startDate,
    String? endDate,
  }) async {
    final query = <String, String>{};
    if (startDate != null) query['start_date'] = startDate;
    if (endDate != null) query['end_date'] = endDate;
    final res = await _client.getJson(
      '/geospatial/flood/districts/$pcode/satellite-observations',
      query: query,
    );
    if (res is Map<String, dynamic>) {
      final rows = res['observations'] as List<dynamic>? ?? const [];
      return rows
          .map((e) => SatelliteObservation.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    return const [];
  }

  Future<List<AssetNearResult>> findNearestAssets(
    double lng,
    double lat, {
    int radiusMeters = 25000,
    String? assetType,
    int limit = 25,
  }) async {
    final query = <String, String>{
      'lng': lng.toString(),
      'lat': lat.toString(),
      'radius_meters': radiusMeters.toString(),
      'limit': limit.toString(),
    };
    if (assetType != null && assetType.isNotEmpty) {
      query['asset_type'] = assetType;
    }
    final res = await _client.getJson('/assets/near', query: query);
    if (res is Map<String, dynamic>) {
      final rows = res['results'] as List<dynamic>? ?? const [];
      return rows
          .map((e) => AssetNearResult.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    return const [];
  }

  Future<List<RainForecastRow>> getRainForecastSummary() async {
    final res = await _client.getJson('/ingestion/rain-forecast/summary');
    if (res is Map<String, dynamic>) {
      final rows = res['districts'] as List<dynamic>? ??
          res['summaries'] as List<dynamic>? ??
          const [];
      return rows
          .map((e) => RainForecastRow.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    return const [];
  }

  Future<List<RainPoint>> getDistrictRain(
    String pcode, {
    required String startDate,
    required String endDate,
  }) async {
    final res = await _client.getJson(
      '/ingestion/rain',
      query: {
        'site_id': 'district-$pcode',
        'start_date': startDate,
        'end_date': endDate,
      },
    );
    if (res is Map<String, dynamic>) {
      final rows = res['values'] as List<dynamic>? ?? const [];
      return rows.map((e) {
        final m = e as Map<String, dynamic>;
        final missing = m['missing'] == true;
        return RainPoint(
          date: (m['date'] as String? ?? '').substring(0, 10),
          mm: missing ? null : (m['rain_mm'] ?? m['precipitation_mm'] as num?)?.toDouble(),
        );
      }).toList();
    }
    return const [];
  }

  Future<List<RiverSite>> getRiverSitesWithSeries(String todayIso) async {
    final res = await _client.getJson(
      '/ingestion/sites',
      query: {'kind': 'river'},
    );
    final rawSites = (res is Map<String, dynamic>)
        ? (res['sites'] as List<dynamic>? ?? const [])
        : const [];
    final sites = rawSites
        .map((e) => RiverSite.fromSiteJson(e as Map<String, dynamic>))
        .toList();

    final start = Formatters.addDays(todayIso, -90);
    final end = Formatters.addDays(todayIso, 10);

    return Future.wait(sites.map((site) async {
      try {
        final data = await _client.getJson(
          '/ingestion/river',
          query: {
            'site_id': site.siteId,
            'start_date': start,
            'end_date': end,
          },
        );
        if (data is Map<String, dynamic>) {
          final values = data['values'] as List<dynamic>? ?? const [];
          final points = values.map((v) {
            final m = v as Map<String, dynamic>;
            final missing = m['missing'] == true || m['discharge_m3s'] == null;
            return RiverFlowPoint(
              date: (m['date'] as String? ?? '').substring(0, 10),
              value: missing ? null : (m['discharge_m3s'] as num).toDouble(),
              isForecast: m['is_forecast'] == true,
              fetchedAt: m['fetched_at'] as String?,
              source: m['source'] as String?,
            );
          }).toList();
          return site.withSeries(points);
        }
      } catch (_) {
        // Keep station marker even if time series fails.
      }
      return site;
    }));
  }

  Future<List<Announcement>> getAnnouncements() async {
    try {
      final res = await _client.getJson('/announcements');
      if (res is Map<String, dynamic>) {
        final rows = res['announcements'] as List<dynamic>? ?? const [];
        return rows
            .map((e) => Announcement.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {
      // Announcements are optional on home screen.
    }
    return const [];
  }
}
