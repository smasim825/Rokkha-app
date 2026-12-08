import 'dart:math' as math;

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
  });

  final String id;
  final List<RouteNode> nodePath;
  final List<RouteEdge> edges;
  final double totalKm;
  final int totalMinutes;
  final double totalRisk;
  final double maxDepthM;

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

  static const int maxRoutes = 4;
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
