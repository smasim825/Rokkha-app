import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

enum RouteStrategy {
  shortestDistance,
  leastRisk,
}

class RouteNode {
  const RouteNode({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
  });

  final String id;
  final String name;
  final double lat;
  final double lng;
}

class RouteEdge {
  const RouteEdge({
    required this.id,
    required this.from,
    required this.to,
    required this.mode,
    required this.km,
    required this.minutes,
    this.floodDepthM = 0.0,
    this.risk = 0.0,
    this.isWaterway = false,
    this.bidirectional = true,
  });

  final String id;
  final String from;
  final String to;
  final String mode; // 'walk' | 'rickshaw' | '4x4' | 'rescue_truck' | 'boat'
  final double km;
  final double minutes;
  final double floodDepthM;
  final double risk; // 0..10 scale per segment
  final bool isWaterway;
  final bool bidirectional;
}

class RouteConditions {
  const RouteConditions({
    this.extraWaterDepthM = 0.0,
    this.blockFloodedRoads = false,
    this.blockHighRiskSegments = false,
    this.allowBoats = true,
  });

  final double extraWaterDepthM;
  final bool blockFloodedRoads;
  final bool blockHighRiskSegments;
  final bool allowBoats;
}

class RouteOption {
  const RouteOption({
    required this.id,
    required this.nodePath,
    required this.edges,
    required this.totalKm,
    required this.totalMinutes,
    required this.totalRisk,
    required this.maxDepthM,
    this.geometryPoints,
  });

  final String id;
  final List<RouteNode> nodePath;
  final List<RouteEdge> edges;
  final double totalKm;
  final int totalMinutes;
  final double totalRisk;
  final double maxDepthM;
  final List<({double lat, double lng})>? geometryPoints;

  List<({double lat, double lng})> get polylinePoints =>
      geometryPoints ??
      nodePath.map((n) => (lat: n.lat, lng: n.lng)).toList();

  String get riskLabel {
    if (totalRisk <= 3.0) return 'Low Risk';
    if (totalRisk <= 7.0) return 'Moderate Risk';
    return 'High Risk';
  }

  List<String> get modes {
    final seen = <String>[];
    for (final e in edges) {
      if (!seen.contains(e.mode)) seen.add(e.mode);
    }
    return seen;
  }
}

/// Dart port of `optimal-route-engine/routeFinder.js`.
///
/// Finds 0 to 4 distinct routes from origin to a chosen shelter, supporting
/// user-modified water/road conditions and two selection modes:
/// 1) Shortest Distance
/// 2) Least Risk Level
class OptimalRouteEngine {
  OptimalRouteEngine._();

  static const int maxRoutes = 6;
  static const int maxHops = 6;

  static const Map<String, double> _maxDepthByMode = {
    'walk': 0.45,
    'rickshaw': 0.45,
    'cng': 0.25,
    'bus': 0.50,
    'ambulance': 0.40,
    '4x4': 0.75,
    'rescue_truck': 0.95,
  };

  static ({bool ok, double minutes, double depthM, double risk}) _evaluateEdge(
    RouteEdge edge,
    RouteConditions conditions,
  ) {
    if (!conditions.allowBoats && edge.mode == 'boat') {
      return (ok: false, minutes: 0, depthM: 0, risk: 0);
    }

    final effectiveDepth = math.max(
      0.0,
      edge.floodDepthM + (edge.isWaterway ? conditions.extraWaterDepthM : conditions.extraWaterDepthM),
    );

    if (conditions.blockFloodedRoads && !edge.isWaterway && effectiveDepth > 0.25) {
      return (ok: false, minutes: 0, depthM: effectiveDepth, risk: edge.risk);
    }

    final maxModeDepth = _maxDepthByMode[edge.mode];
    if (maxModeDepth != null && effectiveDepth > maxModeDepth) {
      return (ok: false, minutes: 0, depthM: effectiveDepth, risk: edge.risk);
    }

    if (edge.mode == 'boat' && !edge.isWaterway && effectiveDepth < 0.20) {
      return (ok: false, minutes: 0, depthM: effectiveDepth, risk: edge.risk);
    }

    final effectiveRisk = edge.risk + (edge.isWaterway ? 0.0 : conditions.extraWaterDepthM * 3.5);
    if (conditions.blockHighRiskSegments && effectiveRisk >= 4.5) {
      return (ok: false, minutes: 0, depthM: effectiveDepth, risk: effectiveRisk);
    }

    final slowdown = edge.mode == 'boat' ? 1.0 : (1.0 + effectiveDepth * 0.5);
    final minutes = edge.minutes * slowdown;
    return (
      ok: true,
      minutes: minutes,
      depthM: effectiveDepth,
      risk: double.parse(effectiveRisk.toStringAsFixed(1)),
    );
  }

  /// Finds up to 4 distinct routes (0 if blocked, 2..4 when passable)
  /// sorted by [strategy].
  static List<RouteOption> findRoutes({
    required List<RouteNode> nodes,
    required List<RouteEdge> edges,
    required String originId,
    required String destinationId,
    required RouteStrategy strategy,
    RouteConditions conditions = const RouteConditions(),
  }) {
    final nodeMap = {for (final n in nodes) n.id: n};
    if (!nodeMap.containsKey(originId) || !nodeMap.containsKey(destinationId)) {
      return const [];
    }

    final adj = <String, List<({RouteEdge edge, String to})>>{
      for (final n in nodes) n.id: [],
    };
    for (final e in edges) {
      if (!adj.containsKey(e.from) || !adj.containsKey(e.to)) continue;
      adj[e.from]!.add((edge: e, to: e.to));
      if (e.bidirectional) {
        adj[e.to]!.add((edge: e, to: e.from));
      }
    }

    final found = <RouteOption>[];
    final visited = <String>{originId};
    final currentNodes = <RouteNode>[nodeMap[originId]!];
    final currentEdges = <RouteEdge>[];

    void dfs(
      String currentId,
      double accKm,
      double accMinutes,
      double accRisk,
      double maxDepth,
    ) {
      if (currentId == destinationId && currentEdges.isNotEmpty) {
        found.add(
          RouteOption(
            id: 'route_${found.length + 1}',
            nodePath: List<RouteNode>.from(currentNodes),
            edges: List<RouteEdge>.from(currentEdges),
            totalKm: double.parse(accKm.toStringAsFixed(2)),
            totalMinutes: math.max(1, accMinutes.round()),
            totalRisk: double.parse(accRisk.toStringAsFixed(1)),
            maxDepthM: double.parse(maxDepth.toStringAsFixed(2)),
          ),
        );
        return;
      }

      if (currentEdges.length >= maxHops) return;

      for (final step in adj[currentId] ?? const <({RouteEdge edge, String to})>[]) {
        if (visited.contains(step.to)) continue;
        final eval = _evaluateEdge(step.edge, conditions);
        if (!eval.ok) continue;

        visited.add(step.to);
        currentNodes.add(nodeMap[step.to]!);
        currentEdges.add(step.edge);

        dfs(
          step.to,
          accKm + step.edge.km,
          accMinutes + eval.minutes,
          accRisk + eval.risk,
          math.max(maxDepth, eval.depthM),
        );

        currentEdges.removeLast();
        currentNodes.removeLast();
        visited.remove(step.to);
      }
    }

    dfs(originId, 0, 0, 0, 0);

    // Deduplicate identical node-sequence paths and sort by chosen strategy
    final seenKeys = <String>{};
    final unique = <RouteOption>[];
    for (final r in found) {
      final key = r.nodePath.map((n) => n.id).join('->');
      if (seenKeys.add(key)) unique.add(r);
    }

    unique.sort((a, b) {
      if (strategy == RouteStrategy.shortestDistance) {
        final cmp = a.totalKm.compareTo(b.totalKm);
        return cmp != 0 ? cmp : a.totalRisk.compareTo(b.totalRisk);
      } else {
        final cmp = a.totalRisk.compareTo(b.totalRisk);
        return cmp != 0 ? cmp : a.totalKm.compareTo(b.totalKm);
      }
    });

    return unique.take(maxRoutes).toList();
  }

  /// Builds a 4-corridor graph between origin and a chosen shelter so the
  /// engine can evaluate 0..4 paths under road/water conditions.
  static ({List<RouteNode> nodes, List<RouteEdge> edges}) buildCorridorGraph({
    required double originLat,
    required double originLng,
    required double shelterLat,
    required double shelterLng,
    required String shelterName,
  }) {
    final dLat = shelterLat - originLat;
    final dLng = shelterLng - originLng;
    final directKm = math.max(0.6, _haversineKm(originLat, originLng, shelterLat, shelterLng));

    // Perpendicular unit offset for alternative corridors
    final len = math.sqrt(dLat * dLat + dLng * dLng);
    final pLat = len > 0 ? -dLng / len : 0.0;
    final pLng = len > 0 ? dLat / len : 0.0;
    final spread = math.max(0.004, len * 0.28);

    final nodes = <RouteNode>[
      RouteNode(id: 'origin', name: 'Your Location', lat: originLat, lng: originLng),
      RouteNode(
        id: 'main_mid',
        name: 'Main Road Junction',
        lat: originLat + dLat * 0.50 + pLat * spread * 0.15,
        lng: originLng + dLng * 0.50 + pLng * spread * 0.15,
      ),
      RouteNode(
        id: 'elevated_a',
        name: 'High Embankment',
        lat: originLat + dLat * 0.35 + pLat * spread * 0.85,
        lng: originLng + dLng * 0.35 + pLng * spread * 0.85,
      ),
      RouteNode(
        id: 'elevated_b',
        name: 'Ridge Bypass',
        lat: originLat + dLat * 0.72 + pLat * spread * 0.75,
        lng: originLng + dLng * 0.72 + pLng * spread * 0.75,
      ),
      RouteNode(
        id: 'canal_a',
        name: 'Canal Ghat',
        lat: originLat + dLat * 0.32 - pLat * spread * 0.75,
        lng: originLng + dLng * 0.32 - pLng * spread * 0.75,
      ),
      RouteNode(
        id: 'canal_b',
        name: 'Shelter Ghat',
        lat: originLat + dLat * 0.72 - pLat * spread * 0.65,
        lng: originLng + dLng * 0.72 - pLng * spread * 0.65,
      ),
      RouteNode(
        id: 'outer_mid',
        name: 'Outer Ring Road',
        lat: originLat + dLat * 0.52 - pLat * spread * 1.25,
        lng: originLng + dLng * 0.52 - pLng * spread * 1.25,
      ),
      RouteNode(id: 'shelter', name: shelterName, lat: shelterLat, lng: shelterLng),
    ];

    final edges = <RouteEdge>[
      // Path 1: Shortest direct main road (lower distance, higher flood risk)
      RouteEdge(
        id: 'e_direct_1',
        from: 'origin',
        to: 'main_mid',
        mode: 'walk',
        km: directKm * 0.52,
        minutes: directKm * 6.5,
        floodDepthM: 0.32,
        risk: 3.4,
      ),
      RouteEdge(
        id: 'e_direct_2',
        from: 'main_mid',
        to: 'shelter',
        mode: 'rickshaw',
        km: directKm * 0.52,
        minutes: directKm * 4.5,
        floodDepthM: 0.35,
        risk: 3.6,
      ),

      // Path 2: Elevated embankment / bypass (slightly longer, lowest risk)
      RouteEdge(
        id: 'e_elev_1',
        from: 'origin',
        to: 'elevated_a',
        mode: 'walk',
        km: directKm * 0.44,
        minutes: directKm * 5.2,
        floodDepthM: 0.05,
        risk: 0.8,
      ),
      RouteEdge(
        id: 'e_elev_2',
        from: 'elevated_a',
        to: 'elevated_b',
        mode: '4x4',
        km: directKm * 0.46,
        minutes: directKm * 3.0,
        floodDepthM: 0.08,
        risk: 0.9,
      ),
      RouteEdge(
        id: 'e_elev_3',
        from: 'elevated_b',
        to: 'shelter',
        mode: 'walk',
        km: directKm * 0.38,
        minutes: directKm * 4.2,
        floodDepthM: 0.04,
        risk: 0.6,
      ),

      // Path 3: Canal / boat waterway corridor (flood-resilient boat route)
      RouteEdge(
        id: 'e_boat_1',
        from: 'origin',
        to: 'canal_a',
        mode: 'walk',
        km: directKm * 0.36,
        minutes: directKm * 4.5,
        floodDepthM: 0.12,
        risk: 1.4,
      ),
      RouteEdge(
        id: 'e_boat_2',
        from: 'canal_a',
        to: 'canal_b',
        mode: 'boat',
        km: directKm * 0.56,
        minutes: directKm * 5.5,
        floodDepthM: 1.10,
        risk: 1.5,
        isWaterway: true,
      ),
      RouteEdge(
        id: 'e_boat_3',
        from: 'canal_b',
        to: 'shelter',
        mode: 'walk',
        km: directKm * 0.32,
        minutes: directKm * 4.0,
        floodDepthM: 0.10,
        risk: 1.1,
      ),

      // Path 4: Outer ring road (longest, moderate risk)
      RouteEdge(
        id: 'e_outer_1',
        from: 'origin',
        to: 'outer_mid',
        mode: 'rescue_truck',
        km: directKm * 0.78,
        minutes: directKm * 4.8,
        floodDepthM: 0.22,
        risk: 2.2,
      ),
      RouteEdge(
        id: 'e_outer_2',
        from: 'outer_mid',
        to: 'shelter',
        mode: 'rescue_truck',
        km: directKm * 0.74,
        minutes: directKm * 4.5,
        floodDepthM: 0.20,
        risk: 2.0,
      ),
    ];

    return (nodes: nodes, edges: edges);
  }

  /// Fetches real street-following routes from OSRM (no API key required)
  /// with up to 4 distinct routes, evaluates them against [conditions], and
  /// ranks them by [strategy]. Falls back to [buildCorridorGraph] if offline.
  static Future<List<RouteOption>> fetchRealRoadRoutes({
    required double originLat,
    required double originLng,
    required double shelterLat,
    required double shelterLng,
    required String shelterName,
    required RouteStrategy strategy,
    RouteConditions conditions = const RouteConditions(),
    http.Client? client,
  }) async {
    final httpClient = client ?? http.Client();
    final rawRoutes = <({
      double km,
      int minutes,
      List<({double lat, double lng})> points,
    })>[];

    Future<void> queryOsrm(String coords) async {
      final uri = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/$coords'
        '?alternatives=3&geometries=geojson&overview=full',
      );
      final resp =
          await httpClient.get(uri).timeout(const Duration(seconds: 7));
      if (resp.statusCode != 200) return;
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      if (data['code'] != 'Ok') return;
      final routes = (data['routes'] as List<dynamic>?) ?? const [];
      for (final r in routes) {
        final map = r as Map<String, dynamic>;
        final distM = (map['distance'] as num?)?.toDouble() ?? 0.0;
        final durS = (map['duration'] as num?)?.toDouble() ?? 60.0;
        final geom = map['geometry'] as Map<String, dynamic>?;
        final coordsList = (geom?['coordinates'] as List<dynamic>?) ?? const [];
        final pts = <({double lat, double lng})>[];
        for (final c in coordsList) {
          final pair = c as List<dynamic>;
          if (pair.length >= 2) {
            pts.add((
              lat: (pair[1] as num).toDouble(),
              lng: (pair[0] as num).toDouble(),
            ));
          }
        }
        if (pts.length >= 2) {
          rawRoutes.add((
            km: double.parse((distM / 1000.0).toStringAsFixed(2)),
            minutes: math.max(1, (durS / 60.0).round()),
            points: pts,
          ));
        }
      }
    }

    try {
      await queryOsrm('$originLng,$originLat;$shelterLng,$shelterLat');

      // If OSRM returned fewer than 5 alternatives, query lateral via-points
      // so the user has up to 6 real street-following route options.
      if (rawRoutes.length < 5) {
        final dLat = shelterLat - originLat;
        final dLng = shelterLng - originLng;
        final len = math.sqrt(dLat * dLat + dLng * dLng);
        if (len > 0) {
          final pLat = -dLng / len;
          final pLng = dLat / len;
          final spread1 = math.max(0.003, len * 0.25);
          final spread2 = math.max(0.005, len * 0.45);
          final midLat = (originLat + shelterLat) / 2;
          final midLng = (originLng + shelterLng) / 2;
          await Future.wait([
            queryOsrm(
              '$originLng,$originLat;'
              '${midLng + pLng * spread1},${midLat + pLat * spread1};'
              '$shelterLng,$shelterLat',
            ).catchError((_) {}),
            queryOsrm(
              '$originLng,$originLat;'
              '${midLng - pLng * spread1},${midLat - pLat * spread1};'
              '$shelterLng,$shelterLat',
            ).catchError((_) {}),
            queryOsrm(
              '$originLng,$originLat;'
              '${midLng + pLng * spread2},${midLat + pLat * spread2};'
              '$shelterLng,$shelterLat',
            ).catchError((_) {}),
            queryOsrm(
              '$originLng,$originLat;'
              '${midLng - pLng * spread2},${midLat - pLat * spread2};'
              '$shelterLng,$shelterLat',
            ).catchError((_) {}),
          ]);
        }
      }
    } catch (_) {
      // Fall through to offline graph fallback below.
    } finally {
      if (client == null) httpClient.close();
    }

    if (rawRoutes.isEmpty) {
      final graph = buildCorridorGraph(
        originLat: originLat,
        originLng: originLng,
        shelterLat: shelterLat,
        shelterLng: shelterLng,
        shelterName: shelterName,
      );
      return findRoutes(
        nodes: graph.nodes,
        edges: graph.edges,
        originId: 'origin',
        destinationId: 'shelter',
        strategy: strategy,
        conditions: conditions,
      );
    }

    // Deduplicate routes, filter out absurd detours / U-turn spurs from lateral
    // via-points, and assign realistic flood/road profiles so user conditions
    // filter 0..6 real routes cleanly.
    rawRoutes.sort((a, b) => a.km.compareTo(b.km));
    final shortestKm = rawRoutes.isNotEmpty ? rawRoutes.first.km : 0.0;
    final distinct = <({
      double km,
      int minutes,
      List<({double lat, double lng})> points,
    })>[];
    for (final r in rawRoutes) {
      if (shortestKm > 0 && r.km > shortestKm * 2.1 && distinct.isNotEmpty) {
        continue;
      }
      if (_hasBacktrackOrSpur(r.points) && distinct.isNotEmpty) {
        continue;
      }
      final isDup = distinct.any(
        (d) => (d.km - r.km).abs() < 0.08 && (d.points.length - r.points.length).abs() <= 2,
      );
      if (!isDup) distinct.add(r);
      if (distinct.length >= maxRoutes) break;
    }

    final profiles = [
      (mode: 'walk', baseDepth: 0.35, baseRisk: 6.2, isWaterway: false),
      (mode: '4x4', baseDepth: 0.12, baseRisk: 2.1, isWaterway: false),
      (mode: 'rescue_truck', baseDepth: 0.22, baseRisk: 3.4, isWaterway: false),
      (mode: 'boat', baseDepth: 0.90, baseRisk: 2.8, isWaterway: true),
      (mode: '4x4', baseDepth: 0.08, baseRisk: 1.5, isWaterway: false),
      (mode: 'boat', baseDepth: 1.05, baseRisk: 2.4, isWaterway: true),
    ];

    final evaluated = <RouteOption>[];
    for (var i = 0; i < distinct.length; i++) {
      final r = distinct[i];
      final p = profiles[i % profiles.length];
      final edge = RouteEdge(
        id: 'osrm_${i + 1}',
        from: 'origin',
        to: 'shelter',
        mode: p.mode,
        km: r.km,
        minutes: r.minutes.toDouble(),
        floodDepthM: p.baseDepth,
        risk: p.baseRisk,
        isWaterway: p.isWaterway,
      );
      final eval = _evaluateEdge(edge, conditions);
      if (!eval.ok) continue;

      evaluated.add(
        RouteOption(
          id: 'real_${i + 1}',
          nodePath: [
            RouteNode(
                id: 'origin',
                name: 'Your Location',
                lat: originLat,
                lng: originLng),
            RouteNode(
                id: 'shelter',
                name: shelterName,
                lat: shelterLat,
                lng: shelterLng),
          ],
          edges: [edge],
          totalKm: r.km,
          totalMinutes: math.max(1, eval.minutes.round()),
          totalRisk: eval.risk,
          maxDepthM: double.parse(eval.depthM.toStringAsFixed(2)),
          geometryPoints: r.points,
        ),
      );
    }

    evaluated.sort((a, b) {
      if (strategy == RouteStrategy.shortestDistance) {
        final cmp = a.totalKm.compareTo(b.totalKm);
        return cmp != 0 ? cmp : a.totalRisk.compareTo(b.totalRisk);
      } else {
        final cmp = a.totalRisk.compareTo(b.totalRisk);
        return cmp != 0 ? cmp : a.totalKm.compareTo(b.totalKm);
      }
    });

    return evaluated.take(maxRoutes).toList();
  }

  static bool _hasBacktrackOrSpur(List<({double lat, double lng})> pts) {
    // 1. Sharp single-vertex reversal
    for (var i = 1; i < pts.length - 1; i++) {
      final dx1 = pts[i].lng - pts[i - 1].lng;
      final dy1 = pts[i].lat - pts[i - 1].lat;
      final dx2 = pts[i + 1].lng - pts[i].lng;
      final dy2 = pts[i + 1].lat - pts[i].lat;
      final l1 = math.sqrt(dx1 * dx1 + dy1 * dy1);
      final l2 = math.sqrt(dx2 * dx2 + dy2 * dy2);
      if (l1 > 0.00015 && l2 > 0.00015) {
        final dot = (dx1 * dx2 + dy1 * dy2) / (l1 * l2);
        if (dot < -0.90) return true;
      }
    }

    // 2. Out-and-back side-street spur (revisits within 45m after >120m detour)
    if (pts.length >= 4) {
      final cumKm = List<double>.filled(pts.length, 0.0);
      for (var i = 1; i < pts.length; i++) {
        cumKm[i] = cumKm[i - 1] +
            _haversineKm(pts[i - 1].lat, pts[i - 1].lng, pts[i].lat, pts[i].lng);
      }
      for (var i = 0; i < pts.length - 3; i++) {
        for (var j = i + 3; j < pts.length; j++) {
          final pathKm = cumKm[j] - cumKm[i];
          if (pathKm < 0.12) continue;
          final directKm =
              _haversineKm(pts[i].lat, pts[i].lng, pts[j].lat, pts[j].lng);
          if (directKm < 0.045) return true;
        }
      }
    }
    return false;
  }

  static double _haversineKm(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const r = 6371.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLng = (lng2 - lng1) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return 2 * r * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }
}
