import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../data/models/asset.dart';
import '../../data/services/geo_data_service.dart';
import '../../state/app_state.dart';
import '../widgets/common_widgets.dart';
import '../widgets/district_detail_sheet.dart';
import '../widgets/point_check_sheet.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();
  static const LatLng _bangladeshCenter = LatLng(23.75, 90.35);
  static const double _defaultZoom = 6.8;

  bool _locating = false;
  LatLng? _pinnedPoint;

  List<DivisionGeo> _divisions = const [];
  List<List<LatLng>> _rivers = const [];
  List<RiverLabelGeo> _riverLabels = const [];
  List<AssetNearResult> _nearbyShelters = const [];

  @override
  void initState() {
    super.initState();
    _loadGeoLayers();
  }

  Future<void> _loadGeoLayers() async {
    final geo = context.read<AppState>().geo;
    try {
      final results = await Future.wait([
        geo.loadDivisions(),
        geo.loadRivers(),
        geo.loadRiverLabels(),
      ]);
      if (mounted) {
        setState(() {
          _divisions = results[0] as List<DivisionGeo>;
          _rivers = results[1] as List<List<LatLng>>;
          _riverLabels = (results[2] as List<RiverLabelGeo>)
              .where((r) => r.rank == 1)
              .toList();
        });
      }
    } catch (_) {}
  }

  Color _colorForDistrict(DistrictGeo d, AppState state) {
    final pred = state.predictionByPcode[d.pcode];
    return switch (pred?.alertLevel) {
      'alert' => RokkhaColors.riskAlert,
      'watch' => RokkhaColors.riskWatch,
      'none' => RokkhaColors.riskLow,
      _ => RokkhaColors.riskUnknown,
    };
  }

  Future<void> _loadSheltersNear(LatLng pt) async {
    try {
      final res = await context.read<AppState>().api.findNearestAssets(
            pt.longitude,
            pt.latitude,
            radiusMeters: 20000,
            limit: 12,
          );
      if (mounted) setState(() => _nearbyShelters = res);
    } catch (_) {}
  }

  void _handleMapTap(TapPosition tapPos, LatLng latlng) {
    setState(() => _pinnedPoint = latlng);
    _loadSheltersNear(latlng);
    PointCheckSheet.show(
      context,
      lng: latlng.longitude,
      lat: latlng.latitude,
    );
  }

  Future<void> _useGpsCheck() async {
    setState(() => _locating = true);
    try {
      final loc = await context.read<AppState>().location.getCurrentLocation();
      if (!mounted) return;
      final pt = LatLng(loc.lat, loc.lng);
      setState(() {
        _pinnedPoint = pt;
        _locating = false;
      });
      _mapController.move(pt, 11.0);
      _loadSheltersNear(pt);
      await PointCheckSheet.show(context, lng: loc.lng, lat: loc.lat);
    } catch (e) {
      if (!mounted) return;
      setState(() => _locating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  void _zoomBy(double delta) {
    final cam = _mapController.camera;
    final nextZoom = (cam.zoom + delta).clamp(5.5, 16.0);
    _mapController.move(cam.center, nextZoom);
  }

  void _resetView() {
    _mapController.move(_bangladeshCenter, _defaultZoom);
  }

  void _openDistrictSearch(AppState state) {
    final isBn = state.isBn;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RokkhaColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        String query = '';
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final matches = state.districts.where((d) {
              if (query.isEmpty) return true;
              final q = query.toLowerCase();
              return d.name.toLowerCase().contains(q) ||
                  d.nameBn.contains(query) ||
                  d.division.toLowerCase().contains(q);
            }).toList();

            return SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.72,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: TextField(
                      autofocus: true,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: isBn
                            ? 'জেলা বা বিভাগ খুঁজুন...'
                            : 'Search district or division...',
                      ),
                      onChanged: (v) => setModalState(() => query = v),
                    ),
                  ),
                  Expanded(
                    child: ListView.separated(
                      itemCount: matches.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final d = matches[i];
                        final pred = state.predictionByPcode[d.pcode];
                        return ListTile(
                          title: Text(
                            isBn ? d.nameBn : d.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(d.division),
                          trailing: pred != null
                              ? RiskBadge(
                                  level: pred.alertLevel,
                                  isBn: isBn,
                                )
                              : null,
                          onTap: () {
                            Navigator.pop(ctx);
                            _mapController.move(d.center, 9.5);
                            DistrictDetailSheet.show(
                              context,
                              pcode: d.pcode,
                              districtName: d.name,
                              division: d.division,
                              prediction: pred,
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isBn = state.isBn;

    return Container(
      color: RokkhaColors.page,
      child: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _bangladeshCenter,
              initialZoom: _defaultZoom,
              minZoom: 5.5,
              maxZoom: 16.0,
              backgroundColor: RokkhaColors.page,
              onTap: _handleMapTap,
            ),
            children: [
              // Soft muted OpenStreetMap base layer matching website look
              Opacity(
                opacity: 0.42,
                child: TileLayer(
                  urlTemplate:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.rokkha.rokkha_mobile',
                  maxZoom: 18,
                ),
              ),

              // 64 District Polygons
              PolygonLayer(
                polygons: [
                  for (final d in state.districts)
                    for (final ring in d.polygons)
                      Polygon(
                        points: ring,
                        color: _colorForDistrict(d, state).withAlpha(185),
                        borderColor: RokkhaColors.forestDeep.withAlpha(110),
                        borderStrokeWidth: 0.8,
                      ),
                ],
              ),

              // 8 Division Borders (crisp dark forest outline)
              if (_divisions.isNotEmpty)
                PolygonLayer(
                  polygons: [
                    for (final div in _divisions)
                      for (final ring in div.polygons)
                        Polygon(
                          points: ring,
                          color: Colors.transparent,
                          borderColor: RokkhaColors.forestDeep,
                          borderStrokeWidth: 1.6,
                        ),
                  ],
                ),

              // Major Rivers
              if (_rivers.isNotEmpty)
                PolylineLayer(
                  polylines: _rivers
                      .map((line) => Polyline(
                            points: line,
                            color: RokkhaColors.river.withAlpha(210),
                            strokeWidth: 1.4,
                          ))
                      .toList(),
                ),

              // Division Name Labels
              if (_divisions.isNotEmpty)
                MarkerLayer(
                  markers: _divisions
                      .map((div) => Marker(
                            point: div.center,
                            width: 110,
                            height: 22,
                            child: IgnorePointer(
                              child: Center(
                                child: Text(
                                  div.name,
                                  style: const TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                    color: RokkhaColors.forestDeep,
                                  ),
                                ),
                              ),
                            ),
                          ))
                      .toList(),
                ),

              // Major River Name Labels (rank 1)
              if (_riverLabels.isNotEmpty)
                MarkerLayer(
                  markers: _riverLabels
                      .map((r) => Marker(
                            point: r.point,
                            width: 90,
                            height: 18,
                            child: IgnorePointer(
                              child: Center(
                                child: Text(
                                  (isBn && r.bn != null) ? r.bn! : r.en,
                                  style: const TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                    fontStyle: FontStyle.italic,
                                    color: RokkhaColors.riverText,
                                  ),
                                ),
                              ),
                            ),
                          ))
                      .toList(),
                ),

              // Nearby Shelters Pins
              if (_nearbyShelters.isNotEmpty)
                MarkerLayer(
                  markers: _nearbyShelters
                      .map((r) => Marker(
                            point: LatLng(r.asset.lat, r.asset.lng),
                            width: 28,
                            height: 28,
                            child: Container(
                              decoration: BoxDecoration(
                                color: RokkhaColors.brand,
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: Colors.white, width: 1.5),
                              ),
                              child: const Icon(Icons.local_hospital,
                                  size: 14, color: Colors.white),
                            ),
                          ))
                      .toList(),
                ),

              // Pinned Check Point
              if (_pinnedPoint != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _pinnedPoint!,
                      width: 36,
                      height: 36,
                      child: const Icon(
                        Icons.location_pin,
                        color: RokkhaColors.danger,
                        size: 36,
                      ),
                    ),
                  ],
                ),
            ],
          ),

          // Top-left Search Bar ("Search a place or district")
          Positioned(
            top: 12,
            left: 12,
            right: 68,
            child: Material(
              color: RokkhaColors.surface,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: () => _openDistrictSearch(state),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: RokkhaColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.search,
                          size: 18, color: RokkhaColors.muted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isBn
                              ? 'জেলা বা স্থান খুঁজুন...'
                              : 'Search a place or district',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: RokkhaColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Top-right Map Controls (+, -, Reset, GPS) matching website
          Positioned(
            top: 12,
            right: 12,
            child: Container(
              decoration: BoxDecoration(
                color: RokkhaColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: RokkhaColors.border),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ControlBtn(
                    icon: Icons.add,
                    tooltip: 'Zoom in',
                    onTap: () => _zoomBy(1.0),
                  ),
                  const Divider(height: 1),
                  _ControlBtn(
                    icon: Icons.remove,
                    tooltip: 'Zoom out',
                    onTap: () => _zoomBy(-1.0),
                  ),
                  const Divider(height: 1),
                  _ControlBtn(
                    icon: Icons.home_outlined,
                    tooltip: 'Reset Bangladesh view',
                    onTap: _resetView,
                  ),
                  const Divider(height: 1),
                  _ControlBtn(
                    icon: _locating ? Icons.hourglass_top : Icons.my_location,
                    tooltip: isBn ? 'আমার অবস্থান' : 'My location',
                    onTap: _locating ? null : _useGpsCheck,
                  ),
                ],
              ),
            ),
          ),

          // Bottom-left "Is your area safe?" Card matching website
          Positioned(
            bottom: 92,
            left: 12,
            child: Container(
              width: 225,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: RokkhaColors.surface.withAlpha(245),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: RokkhaColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined,
                          size: 16, color: RokkhaColors.forest),
                      const SizedBox(width: 5),
                      Text(
                        isBn
                            ? 'আপনার এলাকা কি নিরাপদ?'
                            : 'Is your area safe?',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: RokkhaColors.forestDeep,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isBn
                        ? 'বন্যা ঝুঁকি দেখতে মানচিত্রের যেকোনো স্থানে ট্যাপ করুন।'
                        : 'Tap any spot on the map to check flood risk.',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: RokkhaColors.muted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: RokkhaColors.brand,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      onPressed: _locating ? null : _useGpsCheck,
                      icon: const Icon(Icons.my_location, size: 15),
                      label: Text(
                        isBn ? 'আমার অবস্থান দেখুন' : 'Check my location',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ControlBtn extends StatelessWidget {
  const _ControlBtn({
    required this.icon,
    required this.tooltip,
    this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        width: 40,
        height: 38,
        child: Tooltip(
          message: tooltip,
          child: Icon(icon, size: 18, color: RokkhaColors.forestDeep),
        ),
      ),
    );
  }
}
