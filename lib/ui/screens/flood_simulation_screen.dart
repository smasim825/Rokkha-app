import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../data/models/flood_simulation_scenario.dart';
import '../../data/services/optimal_route_engine.dart';

enum _SimStage { situation, mapSelect, compareRoutes, playback, completed }

class FloodSimulationScreen extends StatefulWidget {
  const FloodSimulationScreen({super.key});

  @override
  State<FloodSimulationScreen> createState() => _FloodSimulationScreenState();
}

class _FloodSimulationScreenState extends State<FloodSimulationScreen>
    with SingleTickerProviderStateMixin {
  final MapController _mapController = MapController();
  late final AnimationController _pulseCtrl;

  HistoricalFloodScenario _scenario = HistoricalFloodScenarios.sunamganjJune2022;
  _SimStage _stage = _SimStage.situation;

  bool _showHazards = true;
  bool _showShelters = true;

  SimShelter? _selectedShelter;
  RouteStrategy _preference = RouteStrategy.leastRisk; // Option A vs Option B
  SimRouteMetrics? _optionA; // Safest (Green)
  SimRouteMetrics? _optionB; // Shortest (Amber)

  // Playback state
  Timer? _playTimer;
  bool _isPlaying = false;
  double _progress = 0.0; // 0.0 .. 1.0
  bool _closureTriggered = false;
  Set<String> _extraBlockedEdges = {};
  String? _recalcBanner;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _playTimer?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }

  double _haversineKm(double lat1, double lng1, double lat2, double lng2) {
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

  void _switchScenario(HistoricalFloodScenario next) {
    _playTimer?.cancel();
    setState(() {
      _scenario = next;
      _stage = _SimStage.situation;
      _selectedShelter = null;
      _optionA = null;
      _optionB = null;
      _isPlaying = false;
      _progress = 0.0;
      _closureTriggered = false;
      _extraBlockedEdges = {};
      _recalcBanner = null;
    });
    _mapController.move(
      LatLng(next.houseLat, next.houseLng),
      14.5,
    );
  }

  void _resetSimulation() => _switchScenario(_scenario);

  void _recomputeComparison() {
    final s = _selectedShelter;
    if (s == null) return;
    final res = _scenario.computeComparison(
      shelterId: s.id,
      extraBlockedEdgeIds: _extraBlockedEdges,
    );
    setState(() {
      _optionA = res.safest;
      _optionB = res.shortest;
    });
  }

  void _selectShelter(SimShelter s) {
    setState(() {
      _selectedShelter = s;
      _recalcBanner = null;
    });
    _recomputeComparison();
    if (_stage == _SimStage.compareRoutes) {
      _fitHouseAndShelter(s);
    }
  }

  void _fitHouseAndShelter(SimShelter s) {
    final midLat = (_scenario.houseLat + s.lat) / 2;
    final midLng = (_scenario.houseLng + s.lng) / 2;
    _mapController.move(LatLng(midLat, midLng), 14.3);
  }

  SimRouteMetrics? get _activeMetrics =>
      _preference == RouteStrategy.leastRisk ? _optionA : _optionB;

  LatLng get _movingPersonPosition {
    final active = _activeMetrics;
    if (active == null || active.option.nodePath.isEmpty) {
      return LatLng(_scenario.houseLat, _scenario.houseLng);
    }
    final pts = active.option.nodePath
        .map((n) => LatLng(n.lat, n.lng))
        .toList();
    if (pts.length == 1 || _progress <= 0) return pts.first;
    if (_progress >= 1) return pts.last;

    final scaled = _progress * (pts.length - 1);
    final idx = scaled.floor().clamp(0, pts.length - 2);
    final t = scaled - idx;
    final a = pts[idx];
    final b = pts[idx + 1];
    return LatLng(
      a.latitude + (b.latitude - a.latitude) * t,
      a.longitude + (b.longitude - a.longitude) * t,
    );
  }

  String get _nextSegmentName {
    final active = _activeMetrics;
    if (active == null || active.option.nodePath.length < 2) {
      return 'Shelter Approach';
    }
    final pts = active.option.nodePath;
    final idx = (_progress * (pts.length - 1)).floor().clamp(0, pts.length - 2);
    return '${pts[idx].name} → ${pts[idx + 1].name}';
  }

  void _startPlayback() {
    _playTimer?.cancel();
    setState(() {
      _stage = _SimStage.playback;
      _isPlaying = true;
      _progress = 0.0;
      _closureTriggered = false;
      _extraBlockedEdges = {};
      _recalcBanner = null;
    });
    _recomputeComparison();
    _resumePlayback();
  }

  void _resumePlayback() {
    _playTimer?.cancel();
    setState(() => _isPlaying = true);
    _playTimer = Timer.periodic(const Duration(milliseconds: 140), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final next = (_progress + 0.025).clamp(0.0, 1.0);

      // Demonstrate dynamic route recalculation at ~42% if the active route
      // uses the dynamic closure edge (or user triggers closure).
      if (!_closureTriggered && next >= 0.42) {
        final active = _activeMetrics;
        final usesDynamicEdge = active?.option.edges
                .any((e) => e.id == _scenario.dynamicClosureEdgeId) ??
            false;
        if (usesDynamicEdge) {
          _triggerDynamicClosure();
        }
      }

      if (next >= 1.0) {
        timer.cancel();
        setState(() {
          _progress = 1.0;
          _isPlaying = false;
          _stage = _SimStage.completed;
        });
      } else {
        setState(() => _progress = next);
      }
    });
  }

  void _pausePlayback() {
    _playTimer?.cancel();
    setState(() => _isPlaying = false);
  }

  void _triggerDynamicClosure() {
    setState(() {
      _closureTriggered = true;
      _extraBlockedEdges = {_scenario.dynamicClosureEdgeId};
      _recalcBanner =
          'Flash-flood surge blocked a road ahead — Rokkha recalculated a safer detour.';
    });
    _recomputeComparison();
  }

  String _recommendationWhy() {
    final a = _optionA;
    final b = _optionB;
    if (a == null || b == null) {
      return 'Calculated directly from the accessible road graph excluding blocked segments.';
    }
    if (_preference == RouteStrategy.leastRisk) {
      final avoidedFlooded =
          math.max(0, b.floodedSegments - a.floodedSegments);
      final extraKm =
          (a.option.totalKm - b.option.totalKm).toStringAsFixed(2);
      if (avoidedFlooded > 0) {
        return 'Option A (Safest) avoids $avoidedFlooded flooded road segment(s) '
            'and lowers route risk (${a.option.totalRisk} vs ${b.option.totalRisk}) '
            'for +$extraKm km.';
      }
      return 'Option A (Safest) selects the lowest flood-risk corridor '
          '(risk ${a.option.totalRisk}, ${a.hazardousSegments} hazard segment(s)).';
    } else {
      final savedKm =
          (a.option.totalKm - b.option.totalKm).toStringAsFixed(2);
      return 'Option B (Shortest) saves $savedKm km while strictly avoiding '
          '${b.blockedSegmentsAvoided} blocked road(s), traversing '
          '${b.floodedSegments} flooded and ${b.damagedSegments} damaged segment(s).';
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _scenario;
    final active = _activeMetrics;

    return Scaffold(
      backgroundColor: RokkhaColors.page,
      appBar: AppBar(
        backgroundColor: const Color(0xFF263B32),
        foregroundColor: Colors.white,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${s.dateLabel} • ${s.locationLabel}',
              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
            ),
            const Text(
              'Historical Reconstruction — Not Live Conditions',
              style: TextStyle(fontSize: 10.5, color: Color(0xFFE5DFC9)),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<HistoricalFloodScenario>(
            tooltip: 'Switch Historical Scenario',
            icon: const Icon(Icons.history_rounded),
            onSelected: _switchScenario,
            itemBuilder: (ctx) => HistoricalFloodScenarios.all
                .map(
                  (sc) => PopupMenuItem(
                    value: sc,
                    child: Text('${sc.dateLabel} — ${sc.locationLabel}'),
                  ),
                )
                .toList(),
          ),
          IconButton(
            tooltip: 'Reset Simulation',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _resetSimulation,
          ),
        ],
      ),
      body: Column(
        children: [
          // Top Judge Control Strip (Layer toggles + stage indicator)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: const BoxDecoration(
              color: Color(0xFFEDEBE2),
              border: Border(bottom: BorderSide(color: RokkhaColors.border)),
            ),
            child: Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFC69A50).withAlpha(40),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFC69A50)),
                  ),
                  child: Text(
                    _stageLabel(),
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF263B32),
                    ),
                  ),
                ),
                const Spacer(),
                if (_stage != _SimStage.situation) ...[
                  _MiniToggle(
                    active: _showHazards,
                    icon: Icons.waves_rounded,
                    label: 'Hazards',
                    onTap: () => setState(() => _showHazards = !_showHazards),
                  ),
                  const SizedBox(width: 6),
                  _MiniToggle(
                    active: _showShelters,
                    icon: Icons.home_rounded,
                    label: 'Shelters',
                    onTap: () => setState(() => _showShelters = !_showShelters),
                  ),
                ],
              ],
            ),
          ),

          // Main Content: Stage 1 Situation OR Interactive Map + Bottom Panel
          Expanded(
            child: _stage == _SimStage.situation
                ? _buildStage1Situation(s)
                : Stack(
                    children: [
                      // Full-focus GIS Map
                      _buildFloodMap(s, active),

                      // Compact Top-Left Map Legend
                      Positioned(
                        left: 10,
                        top: 10,
                        child: _MapLegend(
                          showRoutes: _stage == _SimStage.compareRoutes ||
                              _stage == _SimStage.playback,
                        ),
                      ),

                      // Bottom Stage Panel
                      Positioned(
                        left: 10,
                        right: 10,
                        bottom: 10 + MediaQuery.of(context).padding.bottom,
                        child: _buildBottomStagePanel(s, active),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  String _stageLabel() {
    switch (_stage) {
      case _SimStage.situation:
        return 'STAGE 1 • EMERGENCY SITUATION';
      case _SimStage.mapSelect:
        return 'STAGE 2–3 • SELECT SHELTER';
      case _SimStage.compareRoutes:
        return 'STAGE 4–5 • COMPARE A vs B';
      case _SimStage.playback:
        return 'STAGE 6 • EVACUATION (${(_progress * 100).round()}%)';
      case _SimStage.completed:
        return 'EVACUATION COMPLETED';
    }
  }

  Widget _buildStage1Situation(HistoricalFloodScenario s) {
    final blockedCount =
        s.hazards.where((h) => h.type == HazardRoadType.blocked).length;
    final affectedCount = s.hazards.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      children: [
        // Hero Flood Scene Banner
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: 160,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/images/onboarding_wave_banner.jpeg',
                  fit: BoxFit.cover,
                ),
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Color(0xD9263B32), Color(0x22263B32)],
                    ),
                  ),
                ),
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 14,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: RokkhaColors.dangerAccent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          s.severityLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${s.dateLabel} — ${s.locationLabel}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Emergency Summary Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: RokkhaColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: RokkhaColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.home_outlined,
                      size: 18, color: RokkhaColors.dangerAccent),
                  SizedBox(width: 6),
                  Text(
                    'RESIDENT TRAPPED IN FLOODED HOUSE',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: RokkhaColors.dangerAccent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                s.summary,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: RokkhaColors.ink,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _StatBox(
                    label: 'Nearby Shelters',
                    value: '${s.shelters.length}',
                    color: const Color(0xFF263B32),
                  ),
                  const SizedBox(width: 8),
                  _StatBox(
                    label: 'Affected Roads',
                    value: '$affectedCount',
                    color: const Color(0xFFC69A50),
                  ),
                  const SizedBox(width: 8),
                  _StatBox(
                    label: 'Blocked Roads',
                    value: '$blockedCount',
                    color: RokkhaColors.dangerAccent,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Historical Context vs Simulated Data Distinction
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFEDEBE2),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: RokkhaColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Verified Historical Context vs. Simulated Data',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF263B32),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                '• Verified Context: June 2022 Sunamganj/Sylhet severe flash floods (UN, BDRCS, UNOSAT, New Age).\n'
                '• Simulated Demo Data: House coordinates, shelter occupancy, water depths, road closures, and travel times.',
                style: TextStyle(fontSize: 11.5, height: 1.4),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: s.historicalSources
                    .map(
                      (src) => InkWell(
                        onTap: () async {
                          final uri = Uri.parse(src.url);
                          if (await canLaunchUrl(uri)) {
                            await launchUrl(uri,
                                mode: LaunchMode.externalApplication);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: RokkhaColors.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: RokkhaColors.border),
                          ),
                          child: Text(
                            '${src.org} ↗',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF263B32),
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        SizedBox(
          height: 50,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF263B32),
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
            ),
            onPressed: () {
              setState(() => _stage = _SimStage.mapSelect);
            },
            icon: const Icon(Icons.directions_run_rounded),
            label: const Text(
              'Start Evacuation →',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFloodMap(
    HistoricalFloodScenario s,
    SimRouteMetrics? active,
  ) {
    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: LatLng(s.houseLat, s.houseLng),
        initialZoom: 14.5,
        minZoom: 11.5,
        maxZoom: 17.5,
      ),
      children: [
        TileLayer(
          urlTemplate:
              'https://mt1.google.com/vt/lyrs=m&hl=en&x={x}&y={y}&z={z}',
          userAgentPackageName: 'com.rokkha.rokkha_mobile',
          maxZoom: 18,
        ),

        // Flood-Risk Zones + House Residential Floodwater
        if (_showHazards)
          PolygonLayer(
            polygons: [
              for (final rz in s.riskZones)
                Polygon(
                  points: rz.polygon.map((p) => LatLng(p.lat, p.lng)).toList(),
                  color: rz.level == 'high'
                      ? Colors.blue.withAlpha(38)
                      : const Color(0xFFC69A50).withAlpha(35),
                  borderColor: rz.level == 'high'
                      ? Colors.blue.withAlpha(110)
                      : const Color(0xFFC69A50).withAlpha(110),
                  borderStrokeWidth: 1.2,
                ),
              Polygon(
                points: s.houseFloodPolygon
                    .map((p) => LatLng(p.lat, p.lng))
                    .toList(),
                color: Colors.lightBlue.withAlpha(75),
                borderColor: Colors.blueAccent,
                borderStrokeWidth: 1.5,
              ),
            ],
          ),

        // Flooded (Blue), Damaged (Orange), and Blocked (Red) Road Segments
        if (_showHazards)
          PolylineLayer(
            polylines: [
              for (final h in s.hazards)
                Polyline(
                  points: h.points.map((p) => LatLng(p.lat, p.lng)).toList(),
                  color: switch (h.type) {
                    HazardRoadType.flooded => Colors.blue.shade600,
                    HazardRoadType.damaged => Colors.orange.shade700,
                    HazardRoadType.blocked => Colors.red.shade700,
                  },
                  strokeWidth: h.type == HazardRoadType.blocked ? 5.0 : 4.0,
                ),
            ],
          ),

        // Option A (Green) and Option B (Amber) Routes
        if ((_stage == _SimStage.compareRoutes ||
                _stage == _SimStage.playback ||
                _stage == _SimStage.completed) &&
            (_optionA != null || _optionB != null))
          PolylineLayer(
            polylines: [
              if (_optionB != null && _preference != RouteStrategy.shortestDistance)
                Polyline(
                  points: _optionB!.option.nodePath
                      .map((n) => LatLng(n.lat, n.lng))
                      .toList(),
                  color: const Color(0xFFC69A50).withAlpha(190),
                  strokeWidth: 4.0,
                ),
              if (_optionA != null && _preference != RouteStrategy.leastRisk)
                Polyline(
                  points: _optionA!.option.nodePath
                      .map((n) => LatLng(n.lat, n.lng))
                      .toList(),
                  color: const Color(0xFF15803D).withAlpha(190),
                  strokeWidth: 4.0,
                ),
              if (active != null)
                Polyline(
                  points: active.option.nodePath
                      .map((n) => LatLng(n.lat, n.lng))
                      .toList(),
                  color: _preference == RouteStrategy.leastRisk
                      ? const Color(0xFF15803D)
                      : const Color(0xFFC69A50),
                  strokeWidth: 6.5,
                ),
            ],
          ),

        // Markers: House (YOUR LOCATION), Shelters, and Moving Person during Playback
        MarkerLayer(
          markers: [
            // House Location with pulsing emergency ring
            Marker(
              point: LatLng(s.houseLat, s.houseLng),
              width: 112,
              height: 62,
              child: AnimatedBuilder(
                animation: _pulseCtrl,
                builder: (context, _) {
                  final scale = 1.0 + _pulseCtrl.value * 0.25;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          Transform.scale(
                            scale: scale,
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: RokkhaColors.dangerAccent.withAlpha(65),
                              ),
                            ),
                          ),
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: RokkhaColors.dangerAccent,
                              shape: BoxShape.circle,
                              border:
                                  Border.all(color: Colors.white, width: 2),
                            ),
                            child: const Icon(Icons.home_rounded,
                                size: 15, color: Colors.white),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFF263B32),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'YOUR LOCATION',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),

            // Selectable Shelters
            if (_showShelters)
              for (final sh in s.shelters)
                Marker(
                  point: LatLng(sh.lat, sh.lng),
                  width: 66,
                  height: 44,
                  child: GestureDetector(
                    onTap: () {
                      _selectShelter(sh);
                      if (_stage == _SimStage.playback ||
                          _stage == _SimStage.completed) {
                        _playTimer?.cancel();
                        setState(() {
                          _isPlaying = false;
                          _stage = _SimStage.compareRoutes;
                        });
                      }
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: _selectedShelter?.id == sh.id ? 30 : 25,
                          height: _selectedShelter?.id == sh.id ? 30 : 25,
                          decoration: BoxDecoration(
                            color: _selectedShelter?.id == sh.id
                                ? const Color(0xFF15803D)
                                : const Color(0xFF263B32),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black26,
                                blurRadius: 4,
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              sh.code,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 1),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: Colors.white.withAlpha(235),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '${_haversineKm(s.houseLat, s.houseLng, sh.lat, sh.lng).toStringAsFixed(1)}km',
                            style: const TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF263B32),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

            // Animated Moving Person Marker during Playback
            if (_stage == _SimStage.playback || _stage == _SimStage.completed)
              Marker(
                point: _movingPersonPosition,
                width: 30,
                height: 30,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF0284C7),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2.5),
                    boxShadow: const [
                      BoxShadow(color: Colors.black38, blurRadius: 5),
                    ],
                  ),
                  child: const Icon(Icons.directions_walk_rounded,
                      size: 16, color: Colors.white),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildBottomStagePanel(
    HistoricalFloodScenario s,
    SimRouteMetrics? active,
  ) {
    if (_stage == _SimStage.mapSelect) {
      final sel = _selectedShelter;
      if (sel == null) {
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: _panelDecoration(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Select a Safe Shelter (S1–S3) on the Map',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: Color(0xFF263B32),
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: s.shelters.map((sh) {
                    final dist = _haversineKm(
                            s.houseLat, s.houseLng, sh.lat, sh.lng)
                        .toStringAsFixed(2);
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        avatar: CircleAvatar(
                          backgroundColor: const Color(0xFF263B32),
                          child: Text(
                            sh.code,
                            style: const TextStyle(
                                color: Colors.white, fontSize: 10),
                          ),
                        ),
                        label: Text(
                          '${sh.name.replaceAll(' (Sim)', '')} ($dist km)',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        onPressed: () => _selectShelter(sh),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        );
      }

      final straightDist =
          _haversineKm(s.houseLat, s.houseLng, sel.lat, sel.lng);
      final estMin = _optionA?.option.totalMinutes ??
          _optionB?.option.totalMinutes ??
          (straightDist * 14).round();
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: _panelDecoration(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: const Color(0xFF263B32),
                  child: Text(
                    sel.code,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    sel.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: Color(0xFF263B32),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _selectedShelter = null),
                  child: const Text('Change'),
                ),
              ],
            ),
            Text(
              'Distance: ${straightDist.toStringAsFixed(2)} km • '
              'Available: ${sel.available}/${sel.capacity} beds • '
              'Est. ~$estMin min (sim.)',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              '${sel.elevationNote} • Note: shelter data is simulated.',
              style: const TextStyle(fontSize: 11, color: RokkhaColors.muted),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF263B32),
                  foregroundColor: Colors.white,
                  shape: const StadiumBorder(),
                ),
                onPressed: () {
                  setState(() => _stage = _SimStage.compareRoutes);
                  _fitHouseAndShelter(sel);
                },
                icon: const Icon(Icons.compare_arrows_rounded),
                label: const Text(
                  'Compare Routes (Option A vs B)',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_stage == _SimStage.compareRoutes) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: _panelDecoration(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'Choose Evacuation Route',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: Color(0xFF263B32),
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () =>
                      setState(() => _stage = _SimStage.mapSelect),
                  child: const Text('Change Shelter'),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: _RouteCompareCard(
                    title: 'Option A — Safest',
                    color: const Color(0xFF15803D),
                    selected: _preference == RouteStrategy.leastRisk,
                    metrics: _optionA,
                    onTap: () =>
                        setState(() => _preference = RouteStrategy.leastRisk),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _RouteCompareCard(
                    title: 'Option B — Shortest',
                    color: const Color(0xFFC69A50),
                    selected: _preference == RouteStrategy.shortestDistance,
                    metrics: _optionB,
                    onTap: () => setState(
                        () => _preference = RouteStrategy.shortestDistance),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _recommendationWhy(),
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF263B32),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _preference == RouteStrategy.leastRisk
                      ? const Color(0xFF15803D)
                      : const Color(0xFFC69A50),
                  foregroundColor: Colors.white,
                  shape: const StadiumBorder(),
                ),
                onPressed: active != null ? _startPlayback : null,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text(
                  'Start Evacuation Playback',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_stage == _SimStage.playback) {
      final remKm = active == null
          ? '0.00'
          : (active.option.totalKm * (1 - _progress)).toStringAsFixed(2);
      final remMin = active == null
          ? 0
          : (active.option.totalMinutes * (1 - _progress)).ceil();

      return Container(
        padding: const EdgeInsets.all(12),
        decoration: _panelDecoration(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_recalcBanner != null) ...[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: RokkhaColors.warningSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFC69A50)),
                ),
                child: Text(
                  _recalcBanner!,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: RokkhaColors.warning,
                  ),
                ),
              ),
            ],
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Next: $_nextSegmentName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      color: Color(0xFF263B32),
                    ),
                  ),
                ),
                Text(
                  '$remKm km • $remMin min left (sim.)',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: RokkhaColors.muted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: _progress,
              minHeight: 7,
              borderRadius: BorderRadius.circular(4),
              backgroundColor: const Color(0xFFEDEBE2),
              color: _preference == RouteStrategy.leastRisk
                  ? const Color(0xFF15803D)
                  : const Color(0xFFC69A50),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF263B32),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    minimumSize: Size.zero,
                  ),
                  onPressed: _isPlaying ? _pausePlayback : _resumePlayback,
                  icon: Icon(
                    _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 16,
                  ),
                  label: Text(
                    _isPlaying ? 'Pause' : 'Resume',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                  ),
                  onPressed: _startPlayback,
                  child: const Text('Restart', style: TextStyle(fontSize: 12)),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                  ),
                  onPressed: () {
                    setState(() {
                      _preference = _preference == RouteStrategy.leastRisk
                          ? RouteStrategy.shortestDistance
                          : RouteStrategy.leastRisk;
                    });
                  },
                  child: Text(
                    _preference == RouteStrategy.leastRisk
                        ? 'Switch to Option B'
                        : 'Switch to Option A',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                if (!_closureTriggered)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      minimumSize: Size.zero,
                    ),
                    onPressed: _triggerDynamicClosure,
                    child: const Text('Simulate Closure',
                        style: TextStyle(fontSize: 12)),
                  ),
              ],
            ),
          ],
        ),
      );
    }

    // Completed Screen
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _panelDecoration(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.check_circle_rounded,
                  color: Color(0xFF15803D), size: 22),
              SizedBox(width: 8),
              Text(
                'Evacuation Completed',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: Color(0xFF263B32),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Shelter: ${_selectedShelter?.name ?? "Safe Shelter"}\n'
            'Route: ${_preference == RouteStrategy.leastRisk ? "Option A — Safest Route" : "Option B — Shortest Route"}\n'
            'Distance: ${active?.option.totalKm ?? 0} km • Est. Duration: ${active?.option.totalMinutes ?? 0} min (simulated)\n'
            'Risk Summary: ${active?.option.riskLabel ?? "Low"} • '
            '${active?.floodedSegments ?? 0} flooded, ${active?.damagedSegments ?? 0} damaged segment(s)',
            style: const TextStyle(fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF263B32),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _startPlayback,
                  child: const Text('Replay'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => setState(() {
                    _progress = 0;
                    _stage = _SimStage.mapSelect;
                  }),
                  child: const Text('Change Shelter'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  BoxDecoration _panelDecoration() => BoxDecoration(
        color: RokkhaColors.surface.withAlpha(248),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: RokkhaColors.border),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      );
}

class _MiniToggle extends StatelessWidget {
  const _MiniToggle({
    required this.active,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool active;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF263B32) : RokkhaColors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: RokkhaColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 13,
                color: active ? Colors.white : const Color(0xFF263B32)),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: active ? Colors.white : const Color(0xFF263B32),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: RokkhaColors.page,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: RokkhaColors.border),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: RokkhaColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapLegend extends StatelessWidget {
  const _MapLegend({required this.showRoutes});

  final bool showRoutes;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: RokkhaColors.surface.withAlpha(235),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: RokkhaColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const _LegendDot(color: Colors.blue, label: 'Flooded (sim.)'),
          const _LegendDot(color: Colors.orange, label: 'Damaged Road'),
          const _LegendDot(color: Colors.red, label: 'Blocked (Closed)'),
          if (showRoutes) ...[
            const _LegendDot(
                color: Color(0xFF15803D), label: 'Option A: Safest'),
            const _LegendDot(
                color: Color(0xFFC69A50), label: 'Option B: Shortest'),
          ],
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 4,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF263B32),
            ),
          ),
        ],
      ),
    );
  }
}

class _RouteCompareCard extends StatelessWidget {
  const _RouteCompareCard({
    required this.title,
    required this.color,
    required this.selected,
    required this.metrics,
    required this.onTap,
  });

  final String title;
  final Color color;
  final bool selected;
  final SimRouteMetrics? metrics;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final m = metrics;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? color.withAlpha(24) : RokkhaColors.page,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? color : RokkhaColors.border,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            if (m == null)
              const Text('No accessible route', style: TextStyle(fontSize: 11))
            else ...[
              Text(
                '${m.option.totalKm} km • ${m.option.totalMinutes} min',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF263B32),
                ),
              ),
              Text(
                '${m.option.riskLabel} (${m.option.totalRisk})\n'
                '${m.floodedSegments} flooded • ${m.damagedSegments} damaged',
                style: const TextStyle(
                  fontSize: 10.5,
                  color: RokkhaColors.muted,
                  height: 1.25,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
