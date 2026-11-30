import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/geospatial.dart';
import '../../data/models/ingestion.dart';
import '../../data/services/geo_data_service.dart';
import '../../state/app_state.dart';
import '../widgets/common_widgets.dart';
import '../widgets/district_detail_sheet.dart';
import '../widgets/point_check_sheet.dart';

enum MapLayerId { forecast, observed, history, rain, rainfc, river, hazard }

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();

  MapLayerId _activeLayer = MapLayerId.forecast;
  bool _pickAPlaceMode = false;
  bool _locating = false;
  LatLng? _pinnedPoint;

  List<List<LatLng>> _rivers = const [];
  Map<String, DistrictLatestObservation> _satelliteLatest = {};
  Map<String, DistrictHistoryRow> _historyMap = {};
  Map<String, RainForecastRow> _rainFcMap = {};
  List<RiverSite> _riverSites = const [];
  bool _loadingLayerData = false;

  @override
  void initState() {
    super.initState();
    _loadInitialLayers();
  }

  Future<void> _loadInitialLayers() async {
    final state = context.read<AppState>();
    try {
      final rivers = await state.geo.loadRivers();
      if (mounted) setState(() => _rivers = rivers);
    } catch (_) {}
  }

  Future<void> _ensureLayerData(MapLayerId layer) async {
    final state = context.read<AppState>();
    if (layer == MapLayerId.observed && _satelliteLatest.isEmpty) {
      setState(() => _loadingLayerData = true);
      try {
        final rows = await state.api.getLatestSatelliteObservations();
        if (mounted) {
          setState(() {
            _satelliteLatest = {for (final r in rows) r.pcode: r};
          });
        }
      } catch (_) {}
      if (mounted) setState(() => _loadingLayerData = false);
    } else if ((layer == MapLayerId.history || layer == MapLayerId.hazard) &&
        _historyMap.isEmpty) {
      setState(() => _loadingLayerData = true);
      try {
        final rows = await state.api.getFloodDistricts();
        if (mounted) {
          setState(() {
            _historyMap = {for (final r in rows) r.pcode: r};
          });
        }
      } catch (_) {}
      if (mounted) setState(() => _loadingLayerData = false);
    } else if (layer == MapLayerId.rainfc && _rainFcMap.isEmpty) {
      setState(() => _loadingLayerData = true);
      try {
        final rows = await state.api.getRainForecastSummary();
        if (mounted) {
          setState(() {
            _rainFcMap = {for (final r in rows) r.districtPcode: r};
          });
        }
      } catch (_) {}
      if (mounted) setState(() => _loadingLayerData = false);
    } else if (layer == MapLayerId.river && _riverSites.isEmpty) {
      setState(() => _loadingLayerData = true);
      try {
        final sites = await state.api.getRiverSitesWithSeries(state.targetDate);
        if (mounted) setState(() => _riverSites = sites);
      } catch (_) {}
      if (mounted) setState(() => _loadingLayerData = false);
    }
  }

  Color _colorForDistrict(DistrictGeo d, AppState state) {
    switch (_activeLayer) {
      case MapLayerId.forecast:
        final pred = state.predictionByPcode[d.pcode];
        return switch (pred?.alertLevel) {
          'alert' => RokkhaColors.riskAlert,
          'watch' => RokkhaColors.riskWatch,
          'none' => RokkhaColors.riskLow,
          _ => RokkhaColors.riskUnknown,
        };

      case MapLayerId.observed:
        final sat = _satelliteLatest[d.pcode];
        if (sat == null || !sat.observable || sat.observation == null) {
          return RokkhaColors.riskUnknown;
        }
        final share = sat.observation!.floodedShare;
        if (share >= 0.10) return RokkhaColors.riskAlert;
        if (share >= 0.02) return RokkhaColors.riskWatch;
        return RokkhaColors.riskLow;

      case MapLayerId.history:
        final hist = _historyMap[d.pcode];
        if (hist == null || hist.eventsObserved == 0) {
          return RokkhaColors.riskUnknown;
        }
        final freq = hist.eventsFlooded / hist.eventsObserved;
        if (freq >= 0.5) return RokkhaColors.riskAlert;
        if (freq >= 0.2) return RokkhaColors.riskWatch;
        return RokkhaColors.riskLow;

      case MapLayerId.rain:
        final r3 = state.predictionByPcode[d.pcode]?.rain3d;
        if (r3 == null) return RokkhaColors.riskUnknown;
        if (r3 >= 100) return RokkhaColors.flowHigh2;
        if (r3 >= 40) return RokkhaColors.flowHigh;
        return RokkhaColors.riskLow;

      case MapLayerId.rainfc:
        final mm = _rainFcMap[d.pcode]?.totalMm;
        if (mm == null) return RokkhaColors.riskUnknown;
        if (mm >= 100) return RokkhaColors.flowHigh2;
        if (mm >= 40) return RokkhaColors.flowHigh;
        return RokkhaColors.riskLow;

      case MapLayerId.river:
        return RokkhaColors.limestone;

      case MapLayerId.hazard:
        final h10 = _historyMap[d.pcode]?.hazardShare10yr;
        if (h10 == null) return RokkhaColors.riskUnknown;
        if (h10 >= 0.30) return RokkhaColors.riskAlert;
        if (h10 >= 0.10) return RokkhaColors.riskWatch;
        return RokkhaColors.riskLow;
    }
  }

  Color _stationColor(FlowStatus status) {
    return switch (status) {
      FlowStatus.high2 => RokkhaColors.flowHigh2,
      FlowStatus.high => RokkhaColors.flowHigh,
      FlowStatus.usual => RokkhaColors.flowUsual,
      FlowStatus.low => RokkhaColors.flowLow,
      FlowStatus.unknown => RokkhaColors.riskUnknown,
    };
  }

  void _handleMapTap(TapPosition tapPos, LatLng latlng) {
    final state = context.read<AppState>();
    if (_pickAPlaceMode) {
      setState(() => _pinnedPoint = latlng);
      PointCheckSheet.show(
        context,
        lng: latlng.longitude,
        lat: latlng.latitude,
      );
      return;
    }

    final district = state.geo.findByPoint(latlng);
    if (district != null) {
      DistrictDetailSheet.show(
        context,
        pcode: district.pcode,
        districtName: district.name,
        division: district.division,
        prediction: state.predictionByPcode[district.pcode],
      );
    }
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
      _mapController.move(pt, 10.5);
      await PointCheckSheet.show(context, lng: loc.lng, lat: loc.lat);
    } catch (e) {
      if (!mounted) return;
      setState(() => _locating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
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
                            _mapController.move(d.center, 9.2);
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

  void _showHydrograph(RiverSite site, bool isBn) {
    final points = site.series.where((p) => p.value != null).toList();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: RokkhaColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              site.name,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: RokkhaColors.forest,
              ),
            ),
            Text(
              '${site.river ?? 'River'} · GloFAS ${isBn ? 'নদীর প্রবাহ (m³/s)' : 'River Discharge (m³/s)'}',
              style: const TextStyle(fontSize: 12, color: RokkhaColors.muted),
            ),
            const SizedBox(height: 12),
            if (site.latest?.value != null)
              Text(
                isBn
                    ? 'সর্বশেষ প্রবাহ: ${Formatters.toBnNum(site.latest!.value!.round())} m³/s'
                    : 'Latest flow: ${site.latest!.value!.round()} m³/s',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: RokkhaColors.forest,
                ),
              ),
            const SizedBox(height: 12),
            if (points.isEmpty)
              Text(
                isBn
                    ? 'এই স্টেশনের সাম্প্রতিক প্রবাহের তথ্য নেই।'
                    : 'No discharge series available for this station.',
                style: const TextStyle(color: RokkhaColors.muted),
              )
            else
              SizedBox(
                height: 160,
                child: LineChart(
                  LineChartData(
                    gridData: const FlGridData(show: true),
                    borderData: FlBorderData(show: false),
                    titlesData: const FlTitlesData(
                      topTitles:
                          AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      rightTitles:
                          AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      bottomTitles:
                          AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    ),
                    lineBarsData: [
                      LineChartBarData(
                        isCurved: true,
                        dotData: const FlDotData(show: false),
                        color: RokkhaColors.riverText,
                        barWidth: 2.5,
                        spots: points
                            .asMap()
                            .entries
                            .map((e) => FlSpot(
                                e.key.toDouble(), e.value.value ?? 0))
                            .toList(),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isBn = state.isBn;

    // Handle pending district jump from Alerts screen
    final pendingPcode = state.pendingMapDistrictPcode;
    if (pendingPcode != null && state.districts.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        state.clearPendingMapDistrict();
        final match =
            state.districts.where((d) => d.pcode == pendingPcode).firstOrNull;
        if (match != null) {
          _mapController.move(match.center, 9.2);
          DistrictDetailSheet.show(
            context,
            pcode: match.pcode,
            districtName: match.name,
            division: match.division,
            prediction: state.predictionByPcode[match.pcode],
          );
        }
      });
    }

    final layerMeta = [
      (MapLayerId.forecast, isBn ? 'পূর্বাভাস' : 'Forecast'),
      (MapLayerId.observed, isBn ? 'স্যাটেলাইট' : 'Satellite'),
      (MapLayerId.history, isBn ? 'অতীত বন্যা' : 'History'),
      (MapLayerId.rain, isBn ? 'বৃষ্টিপাত' : 'Rainfall'),
      (MapLayerId.rainfc, isBn ? 'বৃষ্টির পূর্বাভাস' : 'Rain Forecast'),
      (MapLayerId.river, isBn ? 'নদী ও স্টেশন' : 'Rivers'),
      (MapLayerId.hazard, isBn ? 'ঝুঁকিপূর্ণ অঞ্চল' : 'Hazard Zones'),
    ];

    return Column(
      children: [
        // Top Controls: Date + Layer Selector
        Container(
          color: RokkhaColors.surface,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          child: Column(
            children: [
              DateStepperBar(
                targetDate: state.targetDate,
                isBn: isBn,
                onChangeDate: state.setTargetDate,
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: layerMeta.map((item) {
                    final selected = _activeLayer == item.$1;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(
                          item.$2,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? Colors.white
                                : RokkhaColors.forest,
                          ),
                        ),
                        selected: selected,
                        selectedColor: RokkhaColors.forest,
                        backgroundColor: RokkhaColors.limestone,
                        side: BorderSide.none,
                        onSelected: (_) {
                          setState(() => _activeLayer = item.$1);
                          _ensureLayerData(item.$1);
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),

        // Map Canvas
        Expanded(
          child: Stack(
            children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: const LatLng(23.75, 90.35),
                  initialZoom: 6.7,
                  minZoom: 5.8,
                  maxZoom: 15.0,
                  onTap: _handleMapTap,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://basemaps.cartocdn.com/light_all/{z}/{x}/{y}{r}.png',
                    userAgentPackageName: 'com.rokkha.rokkha_mobile',
                    maxZoom: 18,
                  ),
                  PolygonLayer(
                    polygons: [
                      for (final d in state.districts)
                        for (final ring in d.polygons)
                          Polygon(
                            points: ring,
                            color: _colorForDistrict(d, state).withAlpha(155),
                            borderColor: RokkhaColors.forest.withAlpha(140),
                            borderStrokeWidth: 1.0,
                          ),
                    ],
                  ),
                  if (_rivers.isNotEmpty)
                    PolylineLayer(
                      polylines: _rivers
                          .map((line) => Polyline(
                                points: line,
                                color: RokkhaColors.river.withAlpha(
                                    _activeLayer == MapLayerId.river
                                        ? 230
                                        : 130),
                                strokeWidth:
                                    _activeLayer == MapLayerId.river ? 2.4 : 1.2,
                              ))
                          .toList(),
                    ),
                  if (_activeLayer == MapLayerId.river &&
                      _riverSites.isNotEmpty)
                    MarkerLayer(
                      markers: _riverSites
                          .map((site) => Marker(
                                point: LatLng(site.lat, site.lng),
                                width: 32,
                                height: 32,
                                child: GestureDetector(
                                  onTap: () => _showHydrograph(site, isBn),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: _stationColor(site.status),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: RokkhaColors.forest, width: 2),
                                    ),
                                    child: const Icon(Icons.waves,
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

              // Loading indicator for layer fetch
              if (_loadingLayerData)
                const Positioned(
                  top: 12,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Card(
                      child: Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            SizedBox(width: 8),
                            Text('Loading layer...',
                                style: TextStyle(fontSize: 12)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

              // Top-right Map Action Buttons (Search, Pick-a-Place, GPS)
              Positioned(
                top: 12,
                right: 12,
                child: Column(
                  children: [
                    _MapActionBtn(
                      icon: Icons.search,
                      tooltip: isBn ? 'জেলা খুঁজুন' : 'Search district',
                      onTap: () => _openDistrictSearch(state),
                    ),
                    const SizedBox(height: 8),
                    _MapActionBtn(
                      icon: Icons.touch_app,
                      tooltip: isBn ? 'যেকোনো স্থান পরীক্ষা' : 'Pick-a-place',
                      active: _pickAPlaceMode,
                      onTap: () {
                        setState(() => _pickAPlaceMode = !_pickAPlaceMode);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            duration: const Duration(seconds: 2),
                            content: Text(
                              _pickAPlaceMode
                                  ? (isBn
                                      ? 'মানচিত্রের যেকোনো স্থানে ট্যাপ করে ৯০মি ঝুঁকি দেখুন'
                                      : 'Tap anywhere on the map to check 90m flood risk')
                                  : (isBn
                                      ? 'জেলা নির্বাচন মোডে ফিরে এসেছে'
                                      : 'Switched back to district mode'),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    _MapActionBtn(
                      icon: _locating ? Icons.hourglass_top : Icons.my_location,
                      tooltip: isBn ? 'আমার অবস্থান' : 'My GPS location',
                      onTap: _locating ? null : _useGpsCheck,
                    ),
                  ],
                ),
              ),

              // Bottom-left Legend
              Positioned(
                bottom: 12,
                left: 12,
                child: _MapLegend(layer: _activeLayer, isBn: isBn),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MapActionBtn extends StatelessWidget {
  const _MapActionBtn({
    required this.icon,
    required this.tooltip,
    this.active = false,
    this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? RokkhaColors.forest : RokkhaColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: RokkhaColors.border),
          ),
          child: Tooltip(
            message: tooltip,
            child: Icon(
              icon,
              color: active ? Colors.white : RokkhaColors.forest,
              size: 20,
            ),
          ),
        ),
      ),
    );
  }
}

class _MapLegend extends StatelessWidget {
  const _MapLegend({required this.layer, required this.isBn});
  final MapLayerId layer;
  final bool isBn;

  @override
  Widget build(BuildContext context) {
    final items = switch (layer) {
      MapLayerId.rain || MapLayerId.rainfc => [
          (RokkhaColors.flowHigh2, isBn ? 'ভারী (≥১০০ মিমি)' : 'Heavy (≥100mm)'),
          (RokkhaColors.flowHigh, isBn ? 'মাঝারি (≥৪০ মিমি)' : 'Moderate (≥40mm)'),
          (RokkhaColors.riskLow, isBn ? 'কম' : 'Low'),
          (RokkhaColors.riskUnknown, isBn ? 'তথ্য নেই' : 'No data'),
        ],
      MapLayerId.river => [
          (RokkhaColors.flowHigh2, isBn ? 'স্বাভাবিকের ২×+' : '2×+ usual'),
          (RokkhaColors.flowHigh, isBn ? 'স্বাভাবিকের বেশি' : 'Higher'),
          (RokkhaColors.flowUsual, isBn ? 'স্বাভাবিক' : 'Usual'),
          (RokkhaColors.flowLow, isBn ? 'কম' : 'Lower'),
        ],
      _ => [
          (RokkhaColors.riskAlert, isBn ? 'সতর্কবার্তা / উচ্চ' : 'Alert / High'),
          (RokkhaColors.riskWatch, isBn ? 'সতর্কাবস্থা' : 'Watch / Moderate'),
          (RokkhaColors.riskLow, isBn ? 'কম সম্ভাবনা' : 'Low chance'),
          (RokkhaColors.riskUnknown, isBn ? 'তথ্য নেই' : 'No data'),
        ],
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: RokkhaColors.surface.withAlpha(240),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: RokkhaColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: items
            .map((it) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          color: it.$1,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        it.$2,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: RokkhaColors.ink,
                        ),
                      ),
                    ],
                  ),
                ))
            .toList(),
      ),
    );
  }
}
