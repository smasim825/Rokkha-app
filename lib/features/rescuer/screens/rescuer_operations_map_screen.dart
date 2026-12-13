import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/rokkha_theme.dart';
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
  bool _showStreetTiles = true;

  void _recenterOnMission(RescuerDemoController demo) {
    final m = demo.activeMission;
    if (m != null) {
      _mapController.move(LatLng(m.lat, m.lng), 13.5);
    } else {
      _mapController.move(LatLng(demo.teamLat, demo.teamLng), 13.5);
    }
  }

  Future<void> _openExternalDirections(double lat, double lng) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _openMarkerSheet(
    BuildContext context,
    OpsMapMarker marker,
    RescuerDemoController demo,
  ) {
    final isHazard = marker.kind == OpsMarkerKind.floodedRoad ||
        marker.kind == OpsMarkerKind.blockedRoad;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFFFAFAF7),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    _iconForKind(marker.kind),
                    color: _colorForKind(marker.kind),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      marker.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF263B32),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                marker.location,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF56645D),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  Chip(label: Text('Severity: ${marker.severity}')),
                  Chip(label: Text('Reported: ${marker.reportedTime}')),
                  if (marker.victimCount != null)
                    Chip(label: Text('${marker.victimCount} victims')),
                  if (marker.assignmentStatus != null)
                    Chip(label: Text(marker.assignmentStatus!)),
                  if (isHazard && marker.verificationStatus != null)
                    Chip(label: Text('Status: ${marker.verificationStatus}')),
                  if (marker.capacityLabel != null)
                    Chip(label: Text(marker.capacityLabel!)),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF263B32),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _openExternalDirections(marker.lat, marker.lng);
                  },
                  icon: const Icon(Icons.directions_outlined, size: 18),
                  label: const Text('Navigate to Location'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _colorForKind(OpsMarkerKind kind) => switch (kind) {
        OpsMarkerKind.sos => RokkhaColors.dangerAccent,
        OpsMarkerKind.victimGroup => const Color(0xFFD97706),
        OpsMarkerKind.floodedRoad => const Color(0xFF2563EB),
        OpsMarkerKind.blockedRoad => const Color(0xFFB91C1C),
        OpsMarkerKind.shelter => const Color(0xFF27966B),
        OpsMarkerKind.otherTeam => const Color(0xFF263B32),
      };

  IconData _iconForKind(OpsMarkerKind kind) => switch (kind) {
        OpsMarkerKind.sos => Icons.sos_rounded,
        OpsMarkerKind.victimGroup => Icons.groups_rounded,
        OpsMarkerKind.floodedRoad => Icons.water_rounded,
        OpsMarkerKind.blockedRoad => Icons.block_rounded,
        OpsMarkerKind.shelter => Icons.night_shelter_rounded,
        OpsMarkerKind.otherTeam => Icons.health_and_safety_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final demo = context.watch<RescuerDemoController>();
    final active = demo.activeMission;
    final route = active == null
        ? null
        : (demo.useSafestRoute ? active.safestRoute : active.shortestRoute) ??
            active.safestRoute ??
            active.shortestRoute;
    final visibleMarkers = demo.markers
        .where((m) => demo.enabledFilters.contains(m.kind))
        .toList();

    final filterSpecs = const [
      (kind: OpsMarkerKind.sos, label: 'SOS'),
      (kind: OpsMarkerKind.victimGroup, label: 'Victims'),
      (kind: OpsMarkerKind.floodedRoad, label: 'Flooded Roads'),
      (kind: OpsMarkerKind.blockedRoad, label: 'Blocked Roads'),
      (kind: OpsMarkerKind.shelter, label: 'Shelters'),
      (kind: OpsMarkerKind.otherTeam, label: 'Teams'),
    ];

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: LatLng(demo.teamLat, demo.teamLng),
            initialZoom: 13.0,
            minZoom: 6.0,
            maxZoom: 18.0,
            backgroundColor: const Color(0xFFFAFAF7),
          ),
          children: [
            if (_showStreetTiles)
              TileLayer(
                urlTemplate:
                    'https://mt1.google.com/vt/lyrs=m&hl=en&x={x}&y={y}&z={z}',
                userAgentPackageName: 'com.rokkha.rokkha_mobile',
              ),
            if (active?.safestRoute != null && active?.shortestRoute != null)
              PolylineLayer(
                polylines: [
                  if (active!.shortestRoute != null)
                    Polyline(
                      points: active.shortestRoute!.points,
                      color: const Color(0xFFC69A50)
                          .withAlpha(demo.useSafestRoute ? 130 : 255),
                      strokeWidth: demo.useSafestRoute ? 3.5 : 5.5,
                    ),
                  if (active.safestRoute != null)
                    Polyline(
                      points: active.safestRoute!.points,
                      color: const Color(0xFF27966B)
                          .withAlpha(demo.useSafestRoute ? 255 : 130),
                      strokeWidth: demo.useSafestRoute ? 5.5 : 3.5,
                    ),
                ],
              ),
            MarkerLayer(
              markers: [
                for (final m in visibleMarkers)
                  Marker(
                    point: LatLng(m.lat, m.lng),
                    width: 40,
                    height: 40,
                    child: GestureDetector(
                      onTap: () => _openMarkerSheet(context, m, demo),
                      child: Container(
                        decoration: BoxDecoration(
                          color: _colorForKind(m.kind),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: Icon(
                          _iconForKind(m.kind),
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                // Current Rescue Team Simulated GPS Marker
                Marker(
                  point: LatLng(demo.teamLat, demo.teamLng),
                  width: 48,
                  height: 48,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF263B32),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2.5),
                    ),
                    child: const Icon(
                      Icons.navigation_rounded,
                      color: Color(0xFF7CE8B5),
                      size: 24,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),

        // Top Filter Chips Bar
        Positioned(
          top: 10,
          left: 10,
          right: 10,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in filterSpecs)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(
                        f.label,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: demo.enabledFilters.contains(f.kind)
                              ? Colors.white
                              : const Color(0xFF263B32),
                        ),
                      ),
                      selected: demo.enabledFilters.contains(f.kind),
                      selectedColor: const Color(0xFF263B32),
                      backgroundColor: const Color(0xFFFAFAF7),
                      checkmarkColor: Colors.white,
                      onSelected: (_) => demo.toggleFilter(f.kind),
                    ),
                  ),
              ],
            ),
          ),
        ),

        // Floating Map Controls
        Positioned(
          right: 12,
          bottom: route != null ? 248 : 174,
          child: Column(
            children: [
              _MapRoundButton(
                icon: Icons.my_location_rounded,
                tooltip: 'My Team GPS',
                onTap: () => _mapController.move(
                  LatLng(demo.teamLat, demo.teamLng),
                  14.5,
                ),
              ),
              const SizedBox(height: 8),
              _MapRoundButton(
                icon: Icons.add,
                tooltip: 'Zoom in',
                onTap: () => _mapController.move(
                  _mapController.camera.center,
                  (_mapController.camera.zoom + 1).clamp(6.0, 18.0),
                ),
              ),
              const SizedBox(height: 8),
              _MapRoundButton(
                icon: Icons.remove,
                tooltip: 'Zoom out',
                onTap: () => _mapController.move(
                  _mapController.camera.center,
                  (_mapController.camera.zoom - 1).clamp(6.0, 18.0),
                ),
              ),
              const SizedBox(height: 8),
              _MapRoundButton(
                icon: Icons.layers_outlined,
                tooltip: 'Toggle map tiles',
                onTap: () =>
                    setState(() => _showStreetTiles = !_showStreetTiles),
              ),
              const SizedBox(height: 8),
              _MapRoundButton(
                icon: Icons.center_focus_strong_outlined,
                tooltip: 'Recenter on Mission',
                onTap: () => _recenterOnMission(demo),
              ),
            ],
          ),
        ),

        // Bottom Mission Route & Simulated GPS Panel
        Positioned(
          left: 12,
          right: 12,
          bottom: 98,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFAFAF7),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFEDEBE2), width: 1.5),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.gps_fixed,
                        size: 15, color: Color(0xFF263B32)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Team GPS (±${demo.gpsAccuracyM.toStringAsFixed(1)}m) • '
                        '${DateFormat('HH:mm:ss').format(demo.lastGpsUpdate)}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF263B32),
                        ),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: demo.toggleGpsSimulation,
                      child: Text(
                        demo.gpsSimulationEnabled ? 'Stop GPS Sim' : 'Sim GPS',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF263B32),
                        ),
                      ),
                    ),
                  ],
                ),
                if (route != null) ...[
                  const Divider(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('Safest Route'),
                          selected: demo.useSafestRoute,
                          selectedColor: const Color(0xFF27966B),
                          labelStyle: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: demo.useSafestRoute
                                ? Colors.white
                                : const Color(0xFF263B32),
                          ),
                          onSelected: (_) =>
                              demo.setRoutePreference(safest: true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('Shortest Route'),
                          selected: !demo.useSafestRoute,
                          selectedColor: const Color(0xFFC69A50),
                          labelStyle: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: !demo.useSafestRoute
                                ? Colors.white
                                : const Color(0xFF263B32),
                          ),
                          onSelected: (_) =>
                              demo.setRoutePreference(safest: false),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Demo Route: ${route.distanceKm} km • ${route.etaMinutes} min • Risk: ${route.riskLevel}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF263B32),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MapRoundButton extends StatelessWidget {
  const _MapRoundButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFAFAF7),
      shape: const CircleBorder(),
      elevation: 2,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        icon: Icon(icon, color: const Color(0xFF263B32), size: 20),
      ),
    );
  }
}
