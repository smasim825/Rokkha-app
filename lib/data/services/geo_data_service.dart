import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart' show rootBundle;
import 'package:latlong2/latlong.dart';

class DistrictGeo {
  const DistrictGeo({
    required this.pcode,
    required this.name,
    required this.nameBn,
    required this.division,
    required this.polygons,
    required this.center,
  });

  final String pcode;
  final String name;
  final String nameBn;
  final String division;
  final List<List<LatLng>> polygons; // Outer rings for map rendering & hit test
  final LatLng center;
}

class DivisionGeo {
  const DivisionGeo({
    required this.name,
    required this.polygons,
    required this.center,
  });

  final String name;
  final List<List<LatLng>> polygons;
  final LatLng center;
}

class RiverLabelGeo {
  const RiverLabelGeo({
    required this.en,
    this.bn,
    required this.rank,
    required this.point,
  });

  final String en;
  final String? bn;
  final int rank;
  final LatLng point;
}

class MaskGeo {
  const MaskGeo({
    required this.outer,
    required this.holes,
  });

  final List<LatLng> outer;
  final List<List<LatLng>> holes;
}

class GeoDataService {
  List<DistrictGeo>? _districts;
  List<DivisionGeo>? _divisions;
  List<List<LatLng>>? _rivers;
  List<RiverLabelGeo>? _riverLabels;
  MaskGeo? _mask;
  Map<String, String> _namesBn = {};

  Future<List<DistrictGeo>> loadDistricts() async {
    if (_districts != null) return _districts!;

    final namesRaw = await rootBundle.loadString('assets/geo/names-bn.json');
    final namesMap = jsonDecode(namesRaw) as Map<String, dynamic>;
    _namesBn = namesMap.map((k, v) => MapEntry(k, v.toString()));

    final raw = await rootBundle.loadString('assets/geo/districts.json');
    final fc = jsonDecode(raw) as Map<String, dynamic>;
    final features = fc['features'] as List<dynamic>? ?? const [];

    final result = <DistrictGeo>[];
    for (final f in features) {
      final feature = f as Map<String, dynamic>;
      final props = feature['properties'] as Map<String, dynamic>? ?? const {};
      final geom = feature['geometry'] as Map<String, dynamic>? ?? const {};
      final pcode = (props['pcode'] ?? props['ADM2_PCODE'] ?? '').toString();
      final name = (props['name'] ?? props['ADM2_EN'] ?? pcode).toString();
      final division =
          (props['parent_name'] ?? props['ADM1_EN'] ?? 'Bangladesh').toString();
      final polygons = _extractPolygons(geom);
      if (polygons.isEmpty) continue;
      final center = _computeCenter(polygons);
      result.add(DistrictGeo(
        pcode: pcode,
        name: name,
        nameBn: _namesBn[pcode] ?? name,
        division: division,
        polygons: polygons,
        center: center,
      ));
    }

    result.sort((a, b) => a.name.compareTo(b.name));
    _districts = result;
    return result;
  }

  Future<List<List<LatLng>>> loadRivers() async {
    if (_rivers != null) return _rivers!;
    final raw = await rootBundle.loadString('assets/geo/rivers.json');
    final fc = jsonDecode(raw) as Map<String, dynamic>;
    final features = fc['features'] as List<dynamic>? ?? const [];
    final lines = <List<LatLng>>[];
    for (final f in features) {
      final geom = (f as Map<String, dynamic>)['geometry'] as Map<String, dynamic>?;
      if (geom == null) continue;
      final type = geom['type'] as String?;
      final coords = geom['coordinates'] as List<dynamic>?;
      if (coords == null) continue;
      if (type == 'LineString') {
        lines.add(_toLatLngList(coords));
      } else if (type == 'MultiLineString') {
        for (final part in coords) {
          lines.add(_toLatLngList(part as List<dynamic>));
        }
      }
    }
    _rivers = lines;
    return lines;
  }

  Future<List<DivisionGeo>> loadDivisions() async {
    if (_divisions != null) return _divisions!;
    final raw = await rootBundle.loadString('assets/geo/divisions.json');
    final fc = jsonDecode(raw) as Map<String, dynamic>;
    final features = fc['features'] as List<dynamic>? ?? const [];
    final result = <DivisionGeo>[];
    for (final f in features) {
      final feature = f as Map<String, dynamic>;
      final props = feature['properties'] as Map<String, dynamic>? ?? const {};
      final geom = feature['geometry'] as Map<String, dynamic>? ?? const {};
      final name = (props['name'] ?? props['ADM1_EN'] ?? '').toString();
      final polygons = _extractPolygons(geom);
      if (polygons.isEmpty || name.isEmpty) continue;
      result.add(DivisionGeo(
        name: name.toUpperCase(),
        polygons: polygons,
        center: _computeCenter(polygons),
      ));
    }
    _divisions = result;
    return result;
  }

  Future<List<RiverLabelGeo>> loadRiverLabels() async {
    if (_riverLabels != null) return _riverLabels!;
    final raw = await rootBundle.loadString('assets/geo/river-labels.json');
    final list = jsonDecode(raw) as List<dynamic>;
    final result = <RiverLabelGeo>[];
    for (final item in list) {
      final m = item as Map<String, dynamic>;
      final at = m['at'] as List<dynamic>?;
      if (at == null || at.length < 2) continue;
      result.add(RiverLabelGeo(
        en: (m['en'] ?? '').toString(),
        bn: m['bn'] as String?,
        rank: (m['rank'] as num?)?.toInt() ?? 3,
        point: LatLng((at[1] as num).toDouble(), (at[0] as num).toDouble()),
      ));
    }
    _riverLabels = result;
    return result;
  }

  Future<MaskGeo?> loadMask() async {
    if (_mask != null) return _mask;
    final raw = await rootBundle.loadString('assets/geo/mask.json');
    final fc = jsonDecode(raw) as Map<String, dynamic>;
    final features = fc['features'] as List<dynamic>? ?? const [];
    if (features.isEmpty) return null;
    final geom = (features.first as Map<String, dynamic>)['geometry']
        as Map<String, dynamic>?;
    final coords = geom?['coordinates'] as List<dynamic>?;
    if (coords == null || coords.isEmpty) return null;
    final outer = _toLatLngList(coords.first as List<dynamic>);
    final holes = coords
        .skip(1)
        .map((r) => _toLatLngList(r as List<dynamic>))
        .toList();
    _mask = MaskGeo(outer: outer, holes: holes);
    return _mask;
  }

  String districtName(String pcode, String fallback, bool isBn) {
    if (!isBn) return fallback;
    return _namesBn[pcode] ?? fallback;
  }

  DistrictGeo? findByPoint(LatLng point) {
    final districts = _districts;
    if (districts == null) return null;
    for (final d in districts) {
      for (final ring in d.polygons) {
        if (_pointInRing(point.longitude, point.latitude, ring)) {
          return d;
        }
      }
    }
    return null;
  }

  List<List<LatLng>> _extractPolygons(Map<String, dynamic> geom) {
    final type = geom['type'] as String?;
    final coords = geom['coordinates'] as List<dynamic>?;
    if (coords == null) return const [];
    final result = <List<LatLng>>[];
    if (type == 'Polygon' && coords.isNotEmpty) {
      result.add(_toLatLngList(coords.first as List<dynamic>));
    } else if (type == 'MultiPolygon') {
      for (final poly in coords) {
        final rings = poly as List<dynamic>;
        if (rings.isNotEmpty) {
          result.add(_toLatLngList(rings.first as List<dynamic>));
        }
      }
    }
    return result;
  }

  List<LatLng> _toLatLngList(List<dynamic> ring) {
    return ring.map((c) {
      final pair = c as List<dynamic>;
      return LatLng(
        (pair[1] as num).toDouble(),
        (pair[0] as num).toDouble(),
      );
    }).toList();
  }

  LatLng _computeCenter(List<List<LatLng>> polygons) {
    double minLat = 90, maxLat = -90, minLng = 180, maxLng = -180;
    for (final ring in polygons) {
      for (final p in ring) {
        minLat = math.min(minLat, p.latitude);
        maxLat = math.max(maxLat, p.latitude);
        minLng = math.min(minLng, p.longitude);
        maxLng = math.max(maxLng, p.longitude);
      }
    }
    return LatLng((minLat + maxLat) / 2, (minLng + maxLng) / 2);
  }

  bool _pointInRing(double lng, double lat, List<LatLng> ring) {
    var inside = false;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final xi = ring[i].longitude;
      final yi = ring[i].latitude;
      final xj = ring[j].longitude;
      final yj = ring[j].latitude;
      final intersect = (yi > lat) != (yj > lat) &&
          lng < ((xj - xi) * (lat - yi)) / ((yj - yi) + 1e-12) + xi;
      if (intersect) inside = !inside;
    }
    return inside;
  }
}
