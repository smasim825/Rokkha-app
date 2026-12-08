import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../data/models/asset.dart';
import '../../data/services/geo_data_service.dart';
import '../../state/app_state.dart';
import '../widgets/common_widgets.dart';
import '../widgets/bangladesh_map_loader.dart';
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
  static final CameraConstraint _cameraConstraint = CameraConstraint.contain(
    bounds: LatLngBounds(
      const LatLng(20.0, 87.5),
      const LatLng(27.2, 93.2),
    ),
  );

  bool _locating = false;
  LatLng? _pinnedPoint;
  String? _pinnedLabel;
  int _lastFocusSeq = 0;

  List<DivisionGeo> _divisions = const [];
  List<List<LatLng>> _rivers = const [];
  List<RiverLabelGeo> _riverLabels = const [];
  MaskGeo? _mask;
  List<AssetNearResult> _nearbyShelters = const [];
  final ValueNotifier<double> _zoomNotifier = ValueNotifier<double>(_defaultZoom);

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
        geo.loadMask(),
      ]);
      if (mounted) {
        final seenRivers = <String>{};
        final dedupedLabels = <RiverLabelGeo>[];
        for (final r in (results[2] as List<RiverLabelGeo>)) {
          if (r.rank == 1 && seenRivers.add(r.en)) {
            dedupedLabels.add(r);
          }
        }
        setState(() {
          _divisions = results[0] as List<DivisionGeo>;
          _rivers = results[1] as List<List<LatLng>>;
          _riverLabels = dedupedLabels;
          _mask = results[3] as MaskGeo?;
        });
      }
    } catch (_) {}
  }

  Color _fillColorForDistrict(DistrictGeo d, AppState state) {
    final pred = state.predictionByPcode[d.pcode];
    return switch (pred?.alertLevel) {
      'alert' => RokkhaColors.riskAlert.withAlpha(115),
      'watch' => RokkhaColors.riskWatch.withAlpha(105),
      'none' => RokkhaColors.riskLow.withAlpha(45),
      _ => RokkhaColors.riskUnknown.withAlpha(20),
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
      final inBangladesh = pt.latitude >= 20.3 &&
          pt.latitude <= 26.8 &&
          pt.longitude >= 88.0 &&
          pt.longitude <= 92.8;
      if (!inBangladesh) {
        setState(() => _locating = false);
        _resetView();
        final isBn = context.read<AppState>().isBn;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isBn
                  ? 'আপনার জিপিএস অবস্থান বাংলাদেশের বাইরে। বাংলাদেশের মানচিত্র দেখানো হচ্ছে।'
                  : 'Your GPS location is outside Bangladesh. Showing Bangladesh map.',
            ),
          ),
        );
        return;
      }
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

  void _onMapPositionChanged(MapCamera pos, bool hasGesture) {
    if (hasGesture && (pos.zoom - _zoomNotifier.value).abs() >= 0.15) {
      _zoomNotifier.value = pos.zoom;
    }
  }

  void _zoomBy(double delta) {
    final cam = _mapController.camera;
    final nextZoom = (cam.zoom + delta).clamp(5.5, 16.0);
    _mapController.move(cam.center, nextZoom);
    _zoomNotifier.value = nextZoom;
  }

  void _resetView() {
    _mapController.move(_bangladeshCenter, _defaultZoom);
    _zoomNotifier.value = _defaultZoom;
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

    if (state.mapFocusSeq != _lastFocusSeq &&
        state.focusedMapLat != null &&
        state.focusedMapLng != null) {
      _lastFocusSeq = state.mapFocusSeq;
      final pt = LatLng(state.focusedMapLat!, state.focusedMapLng!);
      final lbl = state.focusedMapLabel;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _pinnedPoint = pt;
          _pinnedLabel = lbl;
        });
        _mapController.move(pt, 13.0);
        _loadSheltersNear(pt);
      });
    }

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
              cameraConstraint: _cameraConstraint,
              onPositionChanged: _onMapPositionChanged,
              onTap: _handleMapTap,
            ),
            children: [
              // Clean no-labels base layer (ArcGIS World Light Gray Base, no API key required)
              TileLayer(
                urlTemplate:
                    'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Light_Gray_Base/MapServer/tile/{z}/{y}/{x}',
                userAgentPackageName: 'com.rokkha.rokkha_mobile',
                maxZoom: 16,
              ),

              // Mask out everything outside Bangladesh borders
              if (_mask != null)
                PolygonLayer(
                  polygons: [
                    Polygon(
                      points: _mask!.outer,
                      holePointsList: _mask!.holes,
                      color: RokkhaColors.page,
                    ),
                  ],
                ),

              // 64 District Polygons (translucent tints so OSM locations stay clear)
              PolygonLayer(
                polygons: [
                  for (final d in state.districts)
                    for (final ring in d.polygons)
                      Polygon(
                        points: ring,
                        color: _fillColorForDistrict(d, state),
                        borderColor: RokkhaColors.forestDeep.withAlpha(140),
                        borderStrokeWidth: 0.9,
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
                                    shadows: [
                                      Shadow(
                                        color: RokkhaColors.page,
                                        blurRadius: 4,
                                      ),
                                      Shadow(
                                        color: RokkhaColors.page,
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ))
                      .toList(),
                ),

              // Major River Name Labels (shown when zoomed in so labels never overlap)
              if (_riverLabels.isNotEmpty)
                ValueListenableBuilder<double>(
                  valueListenable: _zoomNotifier,
                  builder: (context, zoom, _) {
                    if (zoom < 7.5) return const SizedBox.shrink();
                    return MarkerLayer(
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
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w700,
                                        fontStyle: FontStyle.italic,
                                        color: RokkhaColors.riverText,
                                        shadows: [
                                          Shadow(
                                            color: RokkhaColors.page,
                                            blurRadius: 4,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ))
                          .toList(),
                    );
                  },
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
                      width: _pinnedLabel != null ? 220 : 36,
                      height: _pinnedLabel != null ? 68 : 36,
                      alignment: Alignment.topCenter,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_pinnedLabel != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: RokkhaColors.dangerAccent,
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black26,
                                    blurRadius: 4,
                                  ),
                                ],
                              ),
                              child: Text(
                                _pinnedLabel!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          const Icon(
                            Icons.location_pin,
                            color: RokkhaColors.danger,
                            size: 36,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),

          // Top Search Bar ("Search a place or district")
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Material(
              color: RokkhaColors.surface,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                onTap: () => _openDistrictSearch(state),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: RokkhaColors.border),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x14173D32),
                        blurRadius: 10,
                        offset: Offset(0, 3),
                      ),
                    ],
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

          // Left Floating Circular Map Controls (like reference layout)
          Positioned(
            left: 14,
            bottom: 112,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _CircleControlBtn(
                  icon: _locating ? Icons.hourglass_top : Icons.my_location,
                  tooltip: isBn ? 'আমার অবস্থান' : 'My location',
                  onTap: _locating ? null : _useGpsCheck,
                ),
                const SizedBox(height: 10),
                _CircleControlBtn(
                  icon: Icons.add,
                  tooltip: 'Zoom in',
                  onTap: () => _zoomBy(1.0),
                ),
                const SizedBox(height: 10),
                _CircleControlBtn(
                  icon: Icons.remove,
                  tooltip: 'Zoom out',
                  onTap: () => _zoomBy(-1.0),
                ),
                const SizedBox(height: 10),
                _CircleControlBtn(
                  icon: Icons.home_outlined,
                  tooltip: 'Reset Bangladesh view',
                  onTap: _resetView,
                ),
              ],
            ),
          ),

          // Bottom-right Compact "Check my location" Pill
          Positioned(
            bottom: 112,
            right: 14,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: RokkhaColors.brand,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 42),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              onPressed: _locating ? null : _useGpsCheck,
              icon: const Icon(Icons.shield_outlined, size: 16),
              label: Text(
                isBn ? 'এলাকা যাচাই' : 'Check my area',
                style: const TextStyle(fontSize: 12.5),
              ),
            ),
          ),
          if (state.districts.isEmpty && state.navIndex == 1)
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  color: RokkhaColors.page.withAlpha(220),
                  alignment: Alignment.center,
                  child: BangladeshMapLoader(
                    isBn: isBn,
                    showLogo: false,
                    mapWidth: 150,
                    repeat: false,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CircleControlBtn extends StatelessWidget {
  const _CircleControlBtn({
    required this.icon,
    required this.tooltip,
    this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: RokkhaColors.surface,
      shape: const CircleBorder(),
      elevation: 3,
      shadowColor: const Color(0x28173D32),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Tooltip(
            message: tooltip,
            child: Icon(icon, size: 20, color: RokkhaColors.forestDeep),
          ),
        ),
      ),
    );
  }
}
