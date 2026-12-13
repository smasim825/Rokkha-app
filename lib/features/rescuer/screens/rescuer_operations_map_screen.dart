import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/rokkha_theme.dart';
import '../../../data/services/optimal_route_engine.dart';
import '../models/ops_map_marker.dart';
import '../services/rescuer_demo_controller.dart';

class RescuerOperationsMapScreen extends StatefulWidget {
  const RescuerOperationsMapScreen({super.key});

  @override
  State<RescuerOperationsMapScreen> createState() =>
      _RescuerOperationsMapScreenState();
}

class _RescuerOperationsMapScreenState
    extends State<RescuerOperationsMapScreen> {
  final MapController _mapController = MapController();

  RouteStrategy _strategy = RouteStrategy.leastRisk;
  double _extraWaterDepthM = 0.0;
  bool _blockFloodedRoads = false;
  bool _blockHighRisk = false;
  bool _allowBoats = true;

  List<RouteOption> _routes = const [];
  int _selectedRouteIdx = 0;
  bool _loadingRoutes = false;
  String? _lastQueryKey;

  void _scheduleRouteFetch(RescuerDemoController demo) {
    final tLat = demo.targetLat ?? 25.0752;
    final tLng = demo.targetLng ?? 91.4112;
    final tLabel = demo.targetLabel ?? 'Victim Group';
    final key =
        '${demo.teamLat.toStringAsFixed(4)},${demo.teamLng.toStringAsFixed(4)}|'
        '${tLat.toStringAsFixed(4)},${tLng.toStringAsFixed(4)}|'
        '${_strategy.name}|$_extraWaterDepthM|$_blockFloodedRoads|$_blockHighRisk|$_allowBoats';
    if (key == _lastQueryKey) return;
    _lastQueryKey = key;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _fetchRoutes(
          originLat: demo.teamLat,
          originLng: demo.teamLng,
          targetLat: tLat,
          targetLng: tLng,
          targetLabel: tLabel,
        );
      }
    });
  }

  Future<void> _fetchRoutes({
    required double originLat,
    required double originLng,
    required double targetLat,
    required double targetLng,
    required String targetLabel,
  }) async {
    setState(() => _loadingRoutes = true);
    try {
      final conditions = RouteConditions(
        extraWaterDepthM: _extraWaterDepthM,
        blockFloodedRoads: _blockFloodedRoads,
        blockHighRiskSegments: _blockHighRisk,
        allowBoats: _allowBoats,
      );
      final found = await OptimalRouteEngine.fetchRealRoadRoutes(
        originLat: originLat,
        originLng: originLng,
        shelterLat: targetLat,
        shelterLng: targetLng,
        shelterName: targetLabel,
        strategy: _strategy,
        conditions: conditions,
      );
      if (!mounted) return;
      setState(() {
        _routes = found.take(6).toList();
        _selectedRouteIdx = 0;
        _loadingRoutes = false;
      });
      if (_routes.isNotEmpty) {
        final pts = <LatLng>[
          LatLng(originLat, originLng),
          LatLng(targetLat, targetLng),
          ..._routes.first.polylinePoints.map((p) => LatLng(p.lat, p.lng)),
        ];
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(pts),
            padding: const EdgeInsets.all(36),
            maxZoom: 15.5,
          ),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _loadingRoutes = false);
    }
  }

  String _modeLabel(String mode) => switch (mode) {
        '4x4' => '4×4 Vehicle',
        'rescue_truck' => 'Rescue Truck',
        'boat' => 'Rescue Boat',
        'walk' => 'On Foot',
        'rickshaw' => 'Rickshaw',
        _ => mode,
      };

  @override
  Widget build(BuildContext context) {
    final demo = context.watch<RescuerDemoController>();
    _scheduleRouteFetch(demo);

    final targetLat = demo.targetLat ?? 25.0752;
    final targetLng = demo.targetLng ?? 91.4112;
    final targetLabel =
        demo.targetLabel ?? 'Sunamganj Sadar — Surma Ward 4';
    final isLeastRisk = _strategy == RouteStrategy.leastRisk;
    final primaryColor =
        isLeastRisk ? const Color(0xFF27966B) : const Color(0xFFD49A36);

    final victimMarkers = demo.markers
        .where((m) =>
            m.kind == OpsMarkerKind.sos || m.kind == OpsMarkerKind.victimGroup)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 108),
      children: [
        // 1. Best Distance vs Least Risk Level (matching Victim Best Route UI)
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE7E4DA)),
          ),
          child: Row(
            children: [
              Expanded(
                child: _StrategyTabButton(
                  icon: Icons.straighten_rounded,
                  label: 'Best Distance',
                  selected: _strategy == RouteStrategy.shortestDistance,
                  onTap: () {
                    setState(() {
                      _strategy = RouteStrategy.shortestDistance;
                      _lastQueryKey = null;
                    });
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StrategyTabButton(
                  icon: Icons.verified_user_outlined,
                  label: 'Least Risk Level',
                  selected: _strategy == RouteStrategy.leastRisk,
                  onTap: () {
                    setState(() {
                      _strategy = RouteStrategy.leastRisk;
                      _lastQueryKey = null;
                    });
                  },
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 10),

        // 2. Interactive Google-style Map Card showing Rescuer -> Victim Group paths
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Container(
            height: 320,
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFE7E4DA)),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCameraFit: CameraFit.bounds(
                      bounds: LatLngBounds.fromPoints([
                        LatLng(demo.teamLat, demo.teamLng),
                        LatLng(targetLat, targetLng),
                      ]),
                      padding: const EdgeInsets.all(36),
                      maxZoom: 15.5,
                    ),
                    minZoom: 5.0,
                    maxZoom: 18.0,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://mt1.google.com/vt/lyrs=m&hl=en&x={x}&y={y}&z={z}',
                      userAgentPackageName: 'com.rokkha.rokkha_mobile',
                    ),
                    // Up to 6 mixed paths between Rescuer and Victim Group
                    PolylineLayer(
                      polylines: [
                        for (int i = 0; i < _routes.length; i++)
                          if (i != _selectedRouteIdx)
                            Polyline(
                              points: _routes[i]
                                  .polylinePoints
                                  .map((p) => LatLng(p.lat, p.lng))
                                  .toList(),
                              color: const Color(0xFF78958A).withAlpha(115),
                              strokeWidth: 3.0,
                            ),
                        if (_routes.isNotEmpty &&
                            _selectedRouteIdx < _routes.length)
                          Polyline(
                            points: _routes[_selectedRouteIdx]
                                .polylinePoints
                                .map((p) => LatLng(p.lat, p.lng))
                                .toList(),
                            color: primaryColor,
                            strokeWidth: 5.0,
                          ),
                      ],
                    ),
                    MarkerLayer(
                      markers: [
                        for (final vm in victimMarkers)
                          Marker(
                            point: LatLng(vm.lat, vm.lng),
                            width: 34,
                            height: 34,
                            child: GestureDetector(
                              onTap: () => demo.openMapForTarget(
                                lat: vm.lat,
                                lng: vm.lng,
                                label: vm.location,
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: const Color(0xFF263B32),
                                    width: 1.5,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.groups_rounded,
                                  size: 18,
                                  color: Color(0xFF263B32),
                                ),
                              ),
                            ),
                          ),
                        // Active Victim Group Target Marker (Red pin like Victim shelter pin)
                        Marker(
                          point: LatLng(targetLat, targetLng),
                          width: 38,
                          height: 38,
                          child: Container(
                            decoration: BoxDecoration(
                              color: RokkhaColors.dangerAccent,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: const Icon(
                              Icons.sos_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                        // Rescuer Team Marker (Dark green target pin)
                        Marker(
                          point: LatLng(demo.teamLat, demo.teamLng),
                          width: 36,
                          height: 36,
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF263B32),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: const Icon(
                              Icons.my_location_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                // Top destination label pill inside map (matching Victim map)
                Positioned(
                  top: 8,
                  left: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(240),
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x18000000),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.sos_rounded,
                          size: 15,
                          color: RokkhaColors.dangerAccent,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            targetLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF263B32),
                            ),
                          ),
                        ),
                        if (_loadingRoutes)
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // 3. Modify Paths by Water & Road Situation (exact Victim Best Route panel)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE7E4DA)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Modify Paths by Water & Road Situation',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF263B32),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _ConditionChip(
                      icon: Icons.water_drop_outlined,
                      label: 'Normal',
                      selected: _extraWaterDepthM == 0.0,
                      onTap: () => setState(() {
                        _extraWaterDepthM = 0.0;
                        _lastQueryKey = null;
                      }),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _ConditionChip(
                      icon: Icons.waves_rounded,
                      label: 'Knee (0.3m)',
                      selected: _extraWaterDepthM == 0.3,
                      onTap: () => setState(() {
                        _extraWaterDepthM = 0.3;
                        _lastQueryKey = null;
                      }),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _ConditionChip(
                      icon: Icons.house_siding_rounded,
                      label: 'Deep (0.7m)',
                      selected: _extraWaterDepthM == 0.7,
                      onTap: () => setState(() {
                        _extraWaterDepthM = 0.7;
                        _lastQueryKey = null;
                      }),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _ConditionChip(
                      icon: Icons.block_rounded,
                      label: 'No Flooded',
                      selected: _blockFloodedRoads,
                      onTap: () => setState(() {
                        _blockFloodedRoads = !_blockFloodedRoads;
                        _lastQueryKey = null;
                      }),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _ConditionChip(
                      icon: Icons.warning_amber_rounded,
                      label: 'No High Risk',
                      selected: _blockHighRisk,
                      onTap: () => setState(() {
                        _blockHighRisk = !_blockHighRisk;
                        _lastQueryKey = null;
                      }),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _ConditionChip(
                      icon: Icons.directions_boat_outlined,
                      label: _allowBoats ? 'Boats On' : 'Boats Off',
                      selected: _allowBoats,
                      onTap: () => setState(() {
                        _allowBoats = !_allowBoats;
                        _lastQueryKey = null;
                      }),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // 4. Up to 6 Mixed Path Suggestions
        Text(
          'Suggested Paths (${_routes.length} of 6 max)',
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: Color(0xFF263B32),
          ),
        ),
        const SizedBox(height: 8),
        if (_routes.isEmpty && !_loadingRoutes)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFAF2E4),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE5CEAA)),
            ),
            child: const Text(
              'No routes match the current road/water filters. Try turning off "No Flooded" or enabling "Boats On".',
              style: TextStyle(fontSize: 12.5, color: Color(0xFF56645D)),
            ),
          )
        else
          for (int i = 0; i < _routes.length; i++)
            GestureDetector(
              onTap: () => setState(() => _selectedRouteIdx = i),
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: i == _selectedRouteIdx
                        ? primaryColor
                        : const Color(0xFFE7E4DA),
                    width: i == _selectedRouteIdx ? 1.8 : 1.0,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      i == _selectedRouteIdx
                          ? Icons.verified_user_rounded
                          : Icons.alt_route_rounded,
                      color: i == _selectedRouteIdx
                          ? primaryColor
                          : const Color(0xFF78958A),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$targetLabel (${_routes[i].totalKm.toStringAsFixed(2)} km • ${_routes[i].totalMinutes} min)',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF263B32),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_routes[i].riskLabel} (score ${_routes[i].totalRisk.toStringAsFixed(1)}) • ${_routes[i].edges.map((e) => _modeLabel(e.mode)).join(' → ')}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF56645D),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _StrategyTabButton extends StatelessWidget {
  const _StrategyTabButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF263B32) : const Color(0xFFF6F4EE),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : const Color(0xFF263B32),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : const Color(0xFF263B32),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConditionChip extends StatelessWidget {
  const _ConditionChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFEAF4EF) : const Color(0xFFF6F4EE),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? const Color(0xFF27966B)
                : const Color(0xFFE0DDD2),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 13.5,
              color: selected
                  ? const Color(0xFF263B32)
                  : const Color(0xFF56645D),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? const Color(0xFF263B32)
                      : const Color(0xFF56645D),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
