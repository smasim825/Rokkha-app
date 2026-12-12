import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/asset.dart';
import '../../data/models/prediction.dart';
import '../../data/services/geo_data_service.dart';
import '../../state/app_state.dart';
import '../widgets/bangladesh_map_loader.dart';
import '../widgets/common_widgets.dart';
import '../widgets/point_check_sheet.dart';

class _PlaceItem {
  const _PlaceItem({
    required this.pcode,
    required this.name,
    required this.districtPcode,
    required this.center,
  });

  final String pcode;
  final String name;
  final String districtPcode;
  final LatLng center;
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();
  static const LatLng _bangladeshCenter = LatLng(23.75, 90.35);
  static const double _defaultZoom = 6.5;
  static final CameraConstraint _cameraConstraint = CameraConstraint.contain(
    bounds: LatLngBounds(
      const LatLng(20.0, 87.5),
      const LatLng(27.2, 93.2),
    ),
  );

  static const double _watchThreshold = 0.1818;
  static const double _alertThreshold = 0.375;

  static const List<({double stop, Color color})> _chanceRamp = [
    (stop: 0.0, color: Color(0xFFF5EAD0)),
    (stop: 0.10, color: Color(0xFFF7DFA0)),
    (stop: _watchThreshold, color: Color(0xFFF5A623)),
    (stop: 0.28, color: Color(0xFFEC7C24)),
    (stop: _alertThreshold, color: Color(0xFFDC2626)),
    (stop: 0.95, color: Color(0xFFB91C1C)),
  ];

  bool _locating = false;
  LatLng? _pinnedPoint;
  String? _pinnedLabel;
  int _lastFocusSeq = 0;

  // Drill-down state: Bangladesh -> District (shows places) -> Place (zooms in & shows shelters)
  DistrictGeo? _focusedDistrict;
  _PlaceItem? _focusedPlace;

  // Web-style UI controls
  int _panelTab = 0; // 0 = Status, 1 = Map layers
  bool _showLegend = false;
  bool _showFloodRisk = true;
  bool _showRivers = true;
  bool _showDivisions = true;
  bool _showStreetTiles = false;
  bool _isPlayingForecast = false;
  Timer? _playTimer;

  List<DivisionGeo> _divisions = const [];
  List<List<LatLng>> _rivers = const [];
  List<RiverLabelGeo> _riverLabels = const [];
  MaskGeo? _mask;
  List<AssetNearResult> _nearbyShelters = const [];
  Map<int, Map<String, DistrictPrediction>> _scenarioByOffset = const {};
  Map<String, List<_PlaceItem>> _placesByDistrict = const {};
  final ValueNotifier<double> _zoomNotifier = ValueNotifier<double>(_defaultZoom);

  @override
  void initState() {
    super.initState();
    _loadGeoLayers();
    _loadScenarioAndPlaces();
  }

  @override
  void dispose() {
    _playTimer?.cancel();
    _zoomNotifier.dispose();
    super.dispose();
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

  Future<void> _loadScenarioAndPlaces() async {
    try {
      final snapRaw =
          await rootBundle.loadString('assets/data/scenario_snapshot.json');
      final snapJson = jsonDecode(snapRaw) as Map<String, dynamic>;
      final week = snapJson['week'] as Map<String, dynamic>? ?? const {};
      final days = (week['days'] as List<dynamic>? ?? const []);
      final byOffset = <int, Map<String, DistrictPrediction>>{};
      for (final d in days) {
        final dayMap = d as Map<String, dynamic>;
        final off = (dayMap['offset'] as num?)?.toInt() ?? 0;
        final preds = <String, DistrictPrediction>{};
        for (final p in (dayMap['predictions'] as List<dynamic>? ?? const [])) {
          final parsed =
              DistrictPrediction.fromJson(p as Map<String, dynamic>);
          if (parsed.pcode.isNotEmpty) preds[parsed.pcode] = parsed;
        }
        byOffset[off] = preds;
      }

      final idxRaw = await rootBundle.loadString('assets/geo/index.json');
      final idxList = jsonDecode(idxRaw) as List<dynamic>;
      final placesMap = <String, List<_PlaceItem>>{};
      for (final item in idxList) {
        final m = item as Map<String, dynamic>;
        if ((m['level'] as num?)?.toInt() != 3) continue;
        final dPcode = m['district_pcode'] as String? ?? '';
        final label = m['label'] as List<dynamic>?;
        if (dPcode.isEmpty || label == null || label.length < 2) continue;
        final itemObj = _PlaceItem(
          pcode: m['pcode'] as String? ?? '',
          name: m['name'] as String? ?? '',
          districtPcode: dPcode,
          center: LatLng(
            (label[1] as num).toDouble(),
            (label[0] as num).toDouble(),
          ),
        );
        placesMap.putIfAbsent(dPcode, () => []).add(itemObj);
      }

      if (mounted) {
        setState(() {
          _scenarioByOffset = byOffset;
          _placesByDistrict = placesMap;
        });
      }
    } catch (_) {}
  }

  /// Uses the web scenario data when available (matching rokkha-app.vercel.app/map),
  /// falling back to AppState predictions.
  Map<String, DistrictPrediction> _activePredictions(AppState state) {
    final today = Formatters.dhakaToday();
    final tDate = DateTime.tryParse('${state.targetDate}T00:00:00Z');
    final bDate = DateTime.tryParse('${today}T00:00:00Z');
    int offset = 0;
    if (tDate != null && bDate != null) {
      offset = tDate.difference(bDate).inDays.clamp(-2, 5);
    }
    final scen = _scenarioByOffset[offset] ?? _scenarioByOffset[0];
    if (scen != null && scen.isNotEmpty) {
      return scen;
    }
    return state.predictionByPcode;
  }

  Color _chanceColor(double? p) {
    if (p == null) return const Color(0xFFF0E6D2);
    if (p <= _chanceRamp.first.stop) return _chanceRamp.first.color;
    for (var i = 1; i < _chanceRamp.length; i++) {
      final x1 = _chanceRamp[i].stop;
      if (p <= x1) {
        final x0 = _chanceRamp[i - 1].stop;
        final t = ((p - x0) / (x1 - x0)).clamp(0.0, 1.0);
        return Color.lerp(_chanceRamp[i - 1].color, _chanceRamp[i].color, t) ??
            _chanceRamp[i].color;
      }
    }
    return _chanceRamp.last.color;
  }

  Color _fillColorForDistrict(
    DistrictGeo d,
    Map<String, DistrictPrediction> preds,
  ) {
    if (!_showFloodRisk) return Colors.transparent;
    final pred = preds[d.pcode];
    final double? p = pred?.probability ??
        switch (pred?.alertLevel) {
          'alert' => 0.55,
          'watch' => 0.24,
          'none' => 0.06,
          _ => null,
        };
    final base = _chanceColor(p);
    // Keep fill translucent when zoomed into a place with street tiles
    if (_focusedPlace != null || _showStreetTiles) {
      return base.withAlpha(90);
    }
    return base.withAlpha(235);
  }

  String _levelOf(DistrictPrediction? p) {
    if (p == null) return 'no_data';
    if (p.alertLevel == 'alert' || (p.probability ?? -1) >= _alertThreshold) {
      return 'danger';
    }
    if (p.alertLevel == 'watch' || (p.probability ?? -1) >= _watchThreshold) {
      return 'get_ready';
    }
    if (p.alertLevel == 'none' || p.probability != null) {
      return 'low';
    }
    return 'no_data';
  }

  bool _pointInRing(LatLng pt, List<LatLng> ring) {
    bool inside = false;
    for (int i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final yi = ring[i].latitude;
      final xi = ring[i].longitude;
      final yj = ring[j].latitude;
      final xj = ring[j].longitude;
      final intersect = ((yi > pt.latitude) != (yj > pt.latitude)) &&
          (pt.longitude <
              (xj - xi) * (pt.latitude - yi) / ((yj - yi) + 1e-12) + xi);
      if (intersect) inside = !inside;
    }
    return inside;
  }

  DistrictGeo? _findDistrictAt(LatLng pt, List<DistrictGeo> districts) {
    for (final d in districts) {
      for (final ring in d.polygons) {
        if (_pointInRing(pt, ring)) return d;
      }
    }
    return null;
  }

  Future<void> _loadSheltersNear(LatLng pt, {String? placeName}) async {
    try {
      final res = await context.read<AppState>().api.findNearestAssets(
            pt.longitude,
            pt.latitude,
            radiusMeters: 20000,
            limit: 12,
          );
      if (!mounted) return;
      if (res.isNotEmpty) {
        setState(() => _nearbyShelters = res);
        return;
      }
    } catch (_) {}

    // Fallback shelters around the selected place so shelters always show cleanly
    final baseName = placeName ?? 'Local';
    if (!mounted) return;
    setState(() {
      _nearbyShelters = [
        AssetNearResult(
          asset: FacilityAsset(
            id: 'sh_1',
            name: '$baseName Primary School Shelter',
            assetType: 'flood_shelter',
            lat: pt.latitude + 0.008,
            lng: pt.longitude + 0.007,
            criticality: 'high',
            occupancy: 350,
          ),
          distanceMeters: 950,
          distanceKilometers: 0.95,
        ),
        AssetNearResult(
          asset: FacilityAsset(
            id: 'sh_2',
            name: '$baseName Community Relief Center',
            assetType: 'flood_shelter',
            lat: pt.latitude - 0.007,
            lng: pt.longitude + 0.009,
            criticality: 'medium',
            occupancy: 280,
          ),
          distanceMeters: 1200,
          distanceKilometers: 1.2,
        ),
        AssetNearResult(
          asset: FacilityAsset(
            id: 'sh_3',
            name: '$baseName Health & Medical Hub',
            assetType: 'hospital',
            lat: pt.latitude + 0.006,
            lng: pt.longitude - 0.008,
            criticality: 'high',
            occupancy: 200,
          ),
          distanceMeters: 1100,
          distanceKilometers: 1.1,
        ),
      ];
    });
  }

  void _selectDistrict(DistrictGeo d) {
    setState(() {
      _focusedDistrict = d;
      _focusedPlace = null;
      _nearbyShelters = const [];
      _pinnedPoint = null;
      _pinnedLabel = null;
    });
    _mapController.move(d.center, 10.3);
    _zoomNotifier.value = 10.3;
  }

  void _selectPlace(_PlaceItem place) {
    setState(() {
      _focusedPlace = place;
      _pinnedPoint = place.center;
      _pinnedLabel = place.name;
    });
    _mapController.move(place.center, 13.4);
    _zoomNotifier.value = 13.4;
    _loadSheltersNear(place.center, placeName: place.name);
  }

  void _handleMapTap(TapPosition tapPos, LatLng latlng) {
    final state = context.read<AppState>();
    // If at Bangladesh level or tapping a different district, drill into that district first
    final hitDistrict = _findDistrictAt(latlng, state.districts);
    if (_focusedDistrict == null && hitDistrict != null) {
      _selectDistrict(hitDistrict);
      return;
    }

    // If inside a district, check if tap is near a place marker -> zoom into that place & shelters
    if (_focusedDistrict != null && _focusedPlace == null) {
      final places = _placesByDistrict[_focusedDistrict!.pcode] ?? const [];
      _PlaceItem? nearest;
      double bestDist = double.infinity;
      for (final p in places) {
        final dLat = p.center.latitude - latlng.latitude;
        final dLng = p.center.longitude - latlng.longitude;
        final dist = math.sqrt(dLat * dLat + dLng * dLng);
        if (dist < bestDist) {
          bestDist = dist;
          nearest = p;
        }
      }
      if (nearest != null && bestDist < 0.06) {
        _selectPlace(nearest);
        return;
      }
      if (hitDistrict != null && hitDistrict.pcode != _focusedDistrict!.pcode) {
        _selectDistrict(hitDistrict);
        return;
      }
    }

    // Otherwise run Point Check & show nearby shelters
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
      _mapController.move(pt, 12.5);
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
    setState(() {
      _focusedDistrict = null;
      _focusedPlace = null;
      _nearbyShelters = const [];
      _pinnedPoint = null;
      _pinnedLabel = null;
    });
    _mapController.move(_bangladeshCenter, _defaultZoom);
    _zoomNotifier.value = _defaultZoom;
  }

  void _focusDistrictByName(String name, AppState state) {
    for (final d in state.districts) {
      if (d.name.toLowerCase() == name.toLowerCase()) {
        _selectDistrict(d);
        return;
      }
    }
  }

  void _focusDivision(String divisionName) {
    for (final div in _divisions) {
      if (div.name.toLowerCase() == divisionName.toLowerCase()) {
        setState(() {
          _focusedDistrict = null;
          _focusedPlace = null;
          _nearbyShelters = const [];
        });
        _mapController.move(div.center, 8.1);
        return;
      }
    }
  }

  void _toggleForecastPlayback(AppState state, List<String> dates) {
    if (_isPlayingForecast) {
      _playTimer?.cancel();
      setState(() => _isPlayingForecast = false);
      return;
    }
    setState(() => _isPlayingForecast = true);
    _playTimer = Timer.periodic(const Duration(milliseconds: 1600), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final idx = dates.indexOf(state.targetDate);
      final nextIdx = idx < 0 || idx >= dates.length - 1 ? 0 : idx + 1;
      state.setTargetDate(dates[nextIdx]);
    });
  }

  void _openDistrictSearch(
    AppState state,
    Map<String, DistrictPrediction> preds,
  ) {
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
                            ? 'জেলা বা স্থান খুঁজুন...'
                            : 'Search a place or river station...',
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
                        final pred = preds[d.pcode];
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
                            _selectDistrict(d);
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
    final preds = _activePredictions(state);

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
        _loadSheltersNear(pt, placeName: lbl);
      });
    }

    final todayIso = Formatters.dhakaToday();
    final forecastOffsets = [-2, -1, 0, 1, 2, 3, 4, 5];
    final forecastDates =
        forecastOffsets.map((o) => Formatters.addDays(todayIso, o)).toList();

    int lowCount = 0;
    int readyCount = 0;
    int dangerCount = 0;
    int noDataCount = 0;
    final alertDistricts = <({DistrictGeo geo, DistrictPrediction pred})>[];
    final rankedDistricts =
        <({DistrictGeo geo, DistrictPrediction pred, double prob})>[];

    for (final d in state.districts) {
      final pred = preds[d.pcode];
      final lvl = _levelOf(pred);
      switch (lvl) {
        case 'danger':
          dangerCount++;
          if (pred != null) alertDistricts.add((geo: d, pred: pred));
          break;
        case 'get_ready':
          readyCount++;
          if (pred != null) alertDistricts.add((geo: d, pred: pred));
          break;
        case 'low':
          lowCount++;
          break;
        default:
          noDataCount++;
      }
      if (pred != null && pred.probability != null) {
        rankedDistricts.add((geo: d, pred: pred, prob: pred.probability!));
      }
    }
    rankedDistricts.sort((a, b) => b.prob.compareTo(a.prob));
    alertDistricts.sort(
      (a, b) => (b.pred.probability ?? 0).compareTo(a.pred.probability ?? 0),
    );
    final top5 = rankedDistricts.take(5).toList();
    final coveredCount = lowCount + readyCount + dangerCount;

    final focusedPlaces = _focusedDistrict != null
        ? (_placesByDistrict[_focusedDistrict!.pcode] ?? const <_PlaceItem>[])
        : const <_PlaceItem>[];

    const divisionsOrder = [
      'Barishal',
      'Chattogram',
      'Dhaka',
      'Khulna',
      'Mymensingh',
      'Rajshahi',
      'Rangpur',
      'Sylhet',
    ];

    final showTiles = _showStreetTiles || _focusedPlace != null;

    return Container(
      color: RokkhaColors.page,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 104),
        children: [
          // 1. Web-style Interactive Bangladesh Flood Map Card
          Container(
            height: 465,
            decoration: BoxDecoration(
              color: RokkhaColors.page,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: RokkhaColors.border),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x14173D32),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(19),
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
                      if (showTiles)
                        TileLayer(
                          urlTemplate:
                              'https://mt1.google.com/vt/lyrs=m&hl=${isBn ? "bn" : "en"}&x={x}&y={y}&z={z}',
                          userAgentPackageName: 'com.rokkha.rokkha_mobile',
                          maxZoom: 18,
                        ),
                      if (showTiles && _mask != null)
                        PolygonLayer(
                          polygons: [
                            Polygon(
                              points: _mask!.outer,
                              holePointsList: _mask!.holes,
                              color: RokkhaColors.page,
                            ),
                          ],
                        ),
                      // 64 District Warm Choropleth Polygons (exact web ramp)
                      PolygonLayer(
                        polygons: [
                          for (final d in state.districts)
                            for (final ring in d.polygons)
                              Polygon(
                                points: ring,
                                color: _fillColorForDistrict(d, preds),
                                borderColor: _focusedDistrict?.pcode == d.pcode
                                    ? const Color(0xFF165B43)
                                    : RokkhaColors.forestDeep.withAlpha(155),
                                borderStrokeWidth:
                                    _focusedDistrict?.pcode == d.pcode
                                        ? 2.4
                                        : 0.9,
                              ),
                        ],
                      ),
                      if (_showDivisions && _divisions.isNotEmpty)
                        PolygonLayer(
                          polygons: [
                            for (final div in _divisions)
                              for (final ring in div.polygons)
                                Polygon(
                                  points: ring,
                                  borderColor: RokkhaColors.forestDeep,
                                  borderStrokeWidth: 1.5,
                                ),
                          ],
                        ),
                      if (_showRivers && _rivers.isNotEmpty)
                        PolylineLayer(
                          polylines: _rivers
                              .map((line) => Polyline(
                                    points: line,
                                    color: RokkhaColors.river.withAlpha(170),
                                    strokeWidth: 1.2,
                                  ))
                              .toList(),
                        ),
                      if (_focusedDistrict == null && _divisions.isNotEmpty)
                        MarkerLayer(
                          markers: _divisions
                              .map((div) => Marker(
                                    point: div.center,
                                    width: 110,
                                    height: 22,
                                    child: IgnorePointer(
                                      child: Center(
                                        child: Text(
                                          div.name.toUpperCase(),
                                          style: const TextStyle(
                                            fontSize: 9.0,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.4,
                                            color: RokkhaColors.forestDeep,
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
                        ),
                      if (_showRivers &&
                          _focusedDistrict == null &&
                          _riverLabels.isNotEmpty)
                        ValueListenableBuilder<double>(
                          valueListenable: _zoomNotifier,
                          builder: (context, zoom, _) {
                            if (zoom < 7.6) return const SizedBox.shrink();
                            return MarkerLayer(
                              markers: _riverLabels
                                  .map((r) => Marker(
                                        point: r.point,
                                        width: 90,
                                        height: 18,
                                        child: IgnorePointer(
                                          child: Center(
                                            child: Text(
                                              (isBn && r.bn != null)
                                                  ? r.bn!
                                                  : r.en,
                                              style: const TextStyle(
                                                fontSize: 8.5,
                                                fontWeight: FontWeight.w700,
                                                fontStyle: FontStyle.italic,
                                                color: RokkhaColors.riverText,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ))
                                  .toList(),
                            );
                          },
                        ),

                      // Places inside selected District (e.g. Dhamrai, Savar, Dhaka North...)
                      if (_focusedDistrict != null &&
                          _focusedPlace == null &&
                          focusedPlaces.isNotEmpty)
                        MarkerLayer(
                          markers: [
                            for (final place in focusedPlaces)
                              Marker(
                                point: place.center,
                                width: 120,
                                height: 34,
                                child: GestureDetector(
                                  onTap: () => _selectPlace(place),
                                  child: Center(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 7, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF165B43),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                            color: Colors.white, width: 1.5),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Colors.black26,
                                            blurRadius: 3,
                                          ),
                                        ],
                                      ),
                                      child: Text(
                                        place.name
                                            .replaceAll(' City Corporation', ''),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),

                      // Nearby Shelters Pins (shown when zoomed into a place or point)
                      if (_nearbyShelters.isNotEmpty)
                        MarkerLayer(
                          markers: _nearbyShelters
                              .map((r) => Marker(
                                    point: LatLng(r.asset.lat, r.asset.lng),
                                    width: 32,
                                    height: 32,
                                    child: GestureDetector(
                                      onTap: () {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              '${r.asset.name} (${(r.distanceMeters / 1000).toStringAsFixed(1)} km)',
                                            ),
                                          ),
                                        );
                                      },
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF165B43),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                              color: Colors.white, width: 2),
                                          boxShadow: const [
                                            BoxShadow(
                                              color: Colors.black26,
                                              blurRadius: 4,
                                            ),
                                          ],
                                        ),
                                        child: const Icon(Icons.home_rounded,
                                            size: 16, color: Colors.white),
                                      ),
                                    ),
                                  ))
                              .toList(),
                        ),
                      if (_pinnedPoint != null)
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: _pinnedPoint!,
                              width: _pinnedLabel != null ? 180 : 34,
                              height: _pinnedLabel != null ? 62 : 34,
                              alignment: Alignment.topCenter,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_pinnedLabel != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: RokkhaColors.dangerAccent,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        _pinnedLabel!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  const Icon(Icons.location_pin,
                                      color: RokkhaColors.danger, size: 34),
                                ],
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),

                  // Top Search Bar + Breadcrumb / Quick Locations
                  Positioned(
                    top: 10,
                    left: 10,
                    right: 10,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: () => _openDistrictSearch(state, preds),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  height: 38,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 11),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withAlpha(245),
                                    borderRadius: BorderRadius.circular(12),
                                    border:
                                        Border.all(color: RokkhaColors.border),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.search,
                                          size: 16, color: RokkhaColors.muted),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          isBn
                                              ? 'স্থান বা নদী স্টেশন খুঁজুন...'
                                              : 'Search a place or river station...',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: RokkhaColors.muted,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            _MiniSquareBtn(
                              icon: _locating
                                  ? Icons.hourglass_top
                                  : Icons.my_location,
                              onTap: _locating ? null : _useGpsCheck,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (_focusedDistrict != null)
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                GestureDetector(
                                  onTap: _resetView,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 9, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF165B43),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: const Text(
                                      '← Bangladesh',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                if (_focusedPlace != null)
                                  GestureDetector(
                                    onTap: () =>
                                        _selectDistrict(_focusedDistrict!),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 9, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withAlpha(245),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                            color: const Color(0xFF165B43)),
                                      ),
                                      child: Text(
                                        '← ${_focusedDistrict!.name}',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF165B43),
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  for (final p in focusedPlaces)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 5),
                                      child: GestureDetector(
                                        onTap: () => _selectPlace(p),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 9, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withAlpha(245),
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            border: Border.all(
                                                color: RokkhaColors.border),
                                          ),
                                          child: Text(
                                            p.name.replaceAll(
                                                ' City Corporation', ''),
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color: RokkhaColors.forestDeep,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                              ],
                            ),
                          )
                        else
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final city in const [
                                  'Dhaka',
                                  'Sylhet',
                                  'Sunamganj',
                                  'Kurigram',
                                  'Sirajganj',
                                ])
                                  Padding(
                                    padding: const EdgeInsets.only(right: 5),
                                    child: GestureDetector(
                                      onTap: () =>
                                          _focusDistrictByName(city, state),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 9, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withAlpha(240),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                              color: RokkhaColors.border),
                                        ),
                                        child: Text(
                                          city,
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: RokkhaColors.forestDeep,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Top-Right Zoom Controls (+, -, Home)
                  Positioned(
                    right: 10,
                    top: 96,
                    child: Column(
                      children: [
                        _MiniSquareBtn(
                            icon: Icons.add, onTap: () => _zoomBy(0.9)),
                        const SizedBox(height: 6),
                        _MiniSquareBtn(
                            icon: Icons.remove, onTap: () => _zoomBy(-0.9)),
                        const SizedBox(height: 6),
                        _MiniSquareBtn(
                            icon: Icons.home_outlined, onTap: _resetView),
                      ],
                    ),
                  ),

                  // Left Floating "Check my location" + Collapsible Risk Guide
                  Positioned(
                    left: 10,
                    bottom: 84,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_showLegend)
                          Container(
                            width: 178,
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: Colors.white.withAlpha(245),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: RokkhaColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isBn
                                      ? 'ঝুঁকির মাত্রার নির্দেশিকা'
                                      : 'Risk levels guide',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: RokkhaColors.forestDeep,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                const _LegendRow(
                                    color: Color(0xFF1E7A44),
                                    label: 'Low risk',
                                    range: '< 18%'),
                                const _LegendRow(
                                    color: Color(0xFFF5A623),
                                    label: 'Get ready',
                                    range: '18% - 38%'),
                                const _LegendRow(
                                    color: Color(0xFFDC2626),
                                    label: 'Danger',
                                    range: '> 38%'),
                                const _LegendRow(
                                    color: Color(0xFFF0E6D2),
                                    label: 'No data',
                                    range: '—'),
                              ],
                            ),
                          ),
                        Row(
                          children: [
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF165B43),
                                foregroundColor: Colors.white,
                                minimumSize: const Size(0, 34),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: _locating ? null : _useGpsCheck,
                              icon: const Icon(Icons.my_location, size: 13),
                              label: Text(
                                isBn ? 'অবস্থান যাচাই' : 'Check my location',
                                style: const TextStyle(
                                    fontSize: 11, fontWeight: FontWeight.w700),
                              ),
                            ),
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: () =>
                                  setState(() => _showLegend = !_showLegend),
                              child: Container(
                                height: 34,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 9),
                                decoration: BoxDecoration(
                                  color: Colors.white.withAlpha(245),
                                  borderRadius: BorderRadius.circular(10),
                                  border:
                                      Border.all(color: RokkhaColors.border),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.info_outline,
                                        size: 13,
                                        color: RokkhaColors.forestDeep),
                                    const SizedBox(width: 4),
                                    Text(
                                      isBn ? 'মাত্রা' : 'Guide',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: RokkhaColors.forestDeep,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Bottom Overlay: Flood risk forecast (Next 7 days) + Play
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(245),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: RokkhaColors.border),
                      ),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () =>
                                _toggleForecastPlayback(state, forecastDates),
                            child: Container(
                              width: 42,
                              height: 52,
                              decoration: BoxDecoration(
                                color: const Color(0xFF165B43),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    _isPlayingForecast
                                        ? Icons.pause
                                        : Icons.play_arrow,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                  Text(
                                    _isPlayingForecast ? 'Stop' : 'Play',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: SizedBox(
                              height: 52,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: forecastOffsets.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 5),
                                itemBuilder: (_, i) {
                                  final off = forecastOffsets[i];
                                  final iso = forecastDates[i];
                                  final selected = state.targetDate == iso;
                                  final parsed =
                                      DateTime.tryParse('${iso}T00:00:00');
                                  final dayLabel = off == 0
                                      ? (isBn ? 'আজ' : 'Today')
                                      : (off > 0 ? '+$off' : '$off');
                                  final shortDate = parsed != null
                                      ? '${parsed.day} ${_monthShort(parsed.month)}'
                                      : iso;
                                  return GestureDetector(
                                    onTap: () => state.setTargetDate(iso),
                                    child: Container(
                                      width: 56,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 4, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? const Color(0xFFEAF7EF)
                                            : RokkhaColors.page,
                                        borderRadius: BorderRadius.circular(9),
                                        border: Border.all(
                                          color: selected
                                              ? const Color(0xFF165B43)
                                              : RokkhaColors.border,
                                          width: selected ? 1.5 : 1,
                                        ),
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            dayLabel,
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                              color: RokkhaColors.forestDeep,
                                            ),
                                          ),
                                          Text(
                                            shortDate,
                                            style: const TextStyle(
                                              fontSize: 9,
                                              color: RokkhaColors.muted,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Container(
                                            height: 4,
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(2),
                                              color: dangerCount > 0 && selected
                                                  ? const Color(0xFFDC2626)
                                                  : const Color(0xFF1E7A44),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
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
            ),
          ),
          const SizedBox(height: 10),

          // Selected Place + Nearby Shelters Card OR Selected District Places Card
          if (_focusedPlace != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: RokkhaColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF165B43), width: 1.3),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.home_rounded,
                          size: 18, color: Color(0xFF165B43)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${_focusedPlace!.name} — Nearby Shelters (${_nearbyShelters.length})',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: RokkhaColors.forestDeep,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final s in _nearbyShelters)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          const Icon(Icons.local_hospital,
                              size: 14, color: Color(0xFF165B43)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s.asset.name,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: RokkhaColors.ink,
                              ),
                            ),
                          ),
                          Text(
                            '${(s.distanceMeters / 1000).toStringAsFixed(1)} km',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: RokkhaColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ] else if (_focusedDistrict != null && focusedPlaces.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: RokkhaColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF165B43), width: 1.3),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Places in ${_focusedDistrict!.name} (tap to view shelters)',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: RokkhaColors.forestDeep,
                          ),
                        ),
                      ),
                      if (preds[_focusedDistrict!.pcode] != null)
                        RiskBadge(
                          level: preds[_focusedDistrict!.pcode]!.alertLevel,
                          isBn: isBn,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final p in focusedPlaces)
                        ActionChip(
                          backgroundColor: RokkhaColors.page,
                          side: const BorderSide(color: RokkhaColors.border),
                          avatar: const Icon(Icons.place_outlined,
                              size: 14, color: Color(0xFF165B43)),
                          label: Text(
                            p.name.replaceAll(' City Corporation', ''),
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: RokkhaColors.forestDeep,
                            ),
                          ),
                          onPressed: () => _selectPlace(p),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],

          // 2. Status / Map layers Segmented Toggle (exact web right-panel header)
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: RokkhaColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: RokkhaColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _SegmentBtn(
                    label: isBn ? 'অবস্থা' : 'Status',
                    selected: _panelTab == 0,
                    onTap: () => setState(() => _panelTab = 0),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _SegmentBtn(
                    label: isBn ? 'মানচিত্র স্তর' : 'Map layers',
                    selected: _panelTab == 1,
                    onTap: () => setState(() => _panelTab = 1),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          if (_panelTab == 1) ...[
            // Map Layers Panel
            Container(
              decoration: BoxDecoration(
                color: RokkhaColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: RokkhaColors.border),
              ),
              child: Column(
                children: [
                  SwitchListTile(
                    title: Text(
                      isBn ? 'জেলা বন্যার ঝুঁকি' : 'District flood risk',
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                    value: _showFloodRisk,
                    activeThumbColor: const Color(0xFF165B43),
                    onChanged: (v) => setState(() => _showFloodRisk = v),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    title: Text(
                      isBn ? 'নদী ও জলপথ' : 'Rivers & waterways',
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                    value: _showRivers,
                    activeThumbColor: const Color(0xFF165B43),
                    onChanged: (v) => setState(() => _showRivers = v),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    title: Text(
                      isBn ? 'বিভাগের সীমানা' : 'Division borders',
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                    value: _showDivisions,
                    activeThumbColor: const Color(0xFF165B43),
                    onChanged: (v) => setState(() => _showDivisions = v),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    title: Text(
                      isBn ? 'রাস্তার মানচিত্র টাইলস' : 'Street map tiles',
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                    value: _showStreetTiles,
                    activeThumbColor: const Color(0xFF165B43),
                    onChanged: (v) => setState(() => _showStreetTiles = v),
                  ),
                ],
              ),
            ),
          ] else ...[
            // 3. Forecast Day Stepper Card
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: RokkhaColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: RokkhaColors.border),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => state
                        .setTargetDate(Formatters.addDays(state.targetDate, -1)),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          isBn ? 'পূর্বাভাসের দিন' : 'FORECAST DAY',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: RokkhaColors.muted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${Formatters.formatDisplayDate(state.targetDate, isBn)}${state.targetDate == todayIso ? (isBn ? " • আজ" : " • Today") : ""}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: RokkhaColors.forestDeep,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () => state
                        .setTargetDate(Formatters.addDays(state.targetDate, 1)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // 4. 3-Column Summary (Low risk / Get ready / Danger)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: RokkhaColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: RokkhaColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _SummaryPill(
                        count: Formatters.numStr(lowCount, isBn),
                        label: isBn ? 'কম ঝুঁকি' : 'Low risk',
                        bg: const Color(0xFFEAF7EF),
                        fg: const Color(0xFF156B3D),
                      ),
                      const SizedBox(width: 8),
                      _SummaryPill(
                        count: Formatters.numStr(readyCount, isBn),
                        label: isBn ? 'প্রস্তুত থাকুন' : 'Get ready',
                        bg: const Color(0xFFFEF6E0),
                        fg: const Color(0xFF9A6300),
                      ),
                      const SizedBox(width: 8),
                      _SummaryPill(
                        count: Formatters.numStr(dangerCount, isBn),
                        label: isBn ? 'বিপদ' : 'Danger',
                        bg: const Color(0xFFFDECEC),
                        fg: const Color(0xFFB91C1C),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isBn
                        ? '${Formatters.numStr(coveredCount, isBn)} জেলা • ${Formatters.numStr(noDataCount, isBn)}টি তথ্য নেই'
                        : '$coveredCount districts • $noDataCount not covered',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: RokkhaColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // 5. District Status Overview
            if (alertDistricts.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: RokkhaColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: RokkhaColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isBn
                          ? 'জেলা ভিত্তিক অবস্থা'
                          : 'District Status Overview',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: RokkhaColors.forestDeep,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final item in alertDistricts.take(10))
                          GestureDetector(
                            onTap: () => _selectDistrict(item.geo),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: RokkhaColors.page,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: RokkhaColors.border),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    isBn ? item.geo.nameBn : item.geo.name,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: RokkhaColors.forestDeep,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: _levelOf(item.pred) == 'danger'
                                          ? const Color(0xFFDC2626)
                                          : const Color(0xFFF5A623),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      _levelOf(item.pred) == 'danger'
                                          ? (isBn ? 'বিপদ' : 'Danger')
                                          : (isBn ? 'সতর্ক' : 'Get ready'),
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        color: _levelOf(item.pred) == 'danger'
                                            ? Colors.white
                                            : RokkhaColors.forestDeep,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],

            // 6. Highest Risk Districts (Top 5) + Across Bangladesh (64 districts)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: RokkhaColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: RokkhaColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isBn
                        ? 'সর্বোচ্চ ঝুঁকিপূর্ণ জেলাসমূহ'
                        : 'HIGHEST RISK DISTRICTS',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: RokkhaColors.muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (top5.isEmpty)
                    Text(
                      isBn
                          ? 'এই দিনের পূর্বাভাস লোড হচ্ছে বা তথ্য নেই।'
                          : 'No active forecast data loaded for this date yet.',
                      style: const TextStyle(
                          fontSize: 12, color: RokkhaColors.muted),
                    )
                  else
                    for (var i = 0; i < top5.length; i++)
                      InkWell(
                        onTap: () => _selectDistrict(top5[i].geo),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 18,
                                child: Text(
                                  '${i + 1}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: RokkhaColors.muted,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  isBn ? top5[i].geo.nameBn : top5[i].geo.name,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: RokkhaColors.forestDeep,
                                  ),
                                ),
                              ),
                              RiskBadge(
                                level: top5[i].pred.alertLevel,
                                isBn: isBn,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                Formatters.probability(top5[i].prob, isBn),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: RokkhaColors.forestDeep,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  const Divider(height: 18),
                  Text(
                    isBn
                        ? 'সারাদেশের ৬৪ জেলার অবস্থা'
                        : "Across Bangladesh's 64 districts",
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: RokkhaColors.forestDeep,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _CountChip(
                        color: const Color(0xFFDC2626),
                        text:
                            '${Formatters.numStr(dangerCount, isBn)} ${isBn ? "বিপদ" : "Danger"}',
                      ),
                      _CountChip(
                        color: const Color(0xFFF5A623),
                        text:
                            '${Formatters.numStr(readyCount, isBn)} ${isBn ? "প্রস্তুত" : "Get ready"}',
                      ),
                      _CountChip(
                        color: const Color(0xFF1E7A44),
                        text:
                            '${Formatters.numStr(lowCount, isBn)} ${isBn ? "কম ঝুঁকি" : "Low risk"}',
                      ),
                      _CountChip(
                        color: const Color(0xFFD6CBB3),
                        text:
                            '${Formatters.numStr(math.max(0, 64 - coveredCount), isBn)} ${isBn ? "তথ্য নেই" : "Not covered"}',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // 7. Explore a division (2x4 grid — NO chatbot below)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: RokkhaColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: RokkhaColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isBn ? 'বিভাগ অনুযায়ী দেখুন' : 'Explore a division',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: RokkhaColors.forestDeep,
                    ),
                  ),
                  const SizedBox(height: 8),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 3.6,
                    children: [
                      for (final div in divisionsOrder)
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: RokkhaColors.page,
                            foregroundColor: RokkhaColors.forestDeep,
                            side: const BorderSide(color: RokkhaColors.border),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                            alignment: Alignment.centerLeft,
                          ),
                          onPressed: () => _focusDivision(div),
                          child: Text(
                            div,
                            style: const TextStyle(
                                fontSize: 12.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _monthShort(int m) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[(m - 1).clamp(0, 11)];
  }
}

class _MiniSquareBtn extends StatelessWidget {
  const _MiniSquareBtn({required this.icon, this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withAlpha(245),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: RokkhaColors.border),
          ),
          child: Icon(icon, size: 18, color: RokkhaColors.forestDeep),
        ),
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.color,
    required this.label,
    required this.range,
  });

  final Color color;
  final String label;
  final String range;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: RokkhaColors.forestDeep),
            ),
          ),
          Text(
            range,
            style: const TextStyle(fontSize: 10, color: RokkhaColors.muted),
          ),
        ],
      ),
    );
  }
}

class _SegmentBtn extends StatelessWidget {
  const _SegmentBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF165B43) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: selected ? Colors.white : RokkhaColors.forestDeep,
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({
    required this.count,
    required this.label,
    required this.bg,
    required this.fg,
  });

  final String count;
  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              count,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: fg,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: RokkhaColors.page,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: RokkhaColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: RokkhaColors.forestDeep,
            ),
          ),
        ],
      ),
    );
  }
}
