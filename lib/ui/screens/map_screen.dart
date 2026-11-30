import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../core/utils/formatters.dart';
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

  bool _showRivers = true;
  bool _pickAPlaceMode = false;
  bool _locating = false;
  LatLng? _pinnedPoint;

  List<List<LatLng>> _rivers = const [];
  List<AssetNearResult> _nearbyShelters = const [];

  @override
  void initState() {
    super.initState();
    _loadRivers();
  }

  Future<void> _loadRivers() async {
    try {
      final rivers = await context.read<AppState>().geo.loadRivers();
      if (mounted) setState(() => _rivers = rivers);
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
    final state = context.read<AppState>();
    if (_pickAPlaceMode) {
      setState(() => _pinnedPoint = latlng);
      _loadSheltersNear(latlng);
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

  void _openActiveWarningsSheet(AppState state) {
    final isBn = state.isBn;
    final alerts = state.alerts;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RokkhaColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.65,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          expand: false,
          builder: (_, scrollCtrl) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded,
                        color: RokkhaColors.riskAlert),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isBn
                            ? 'সক্রিয় বন্যা সতর্কতা (${Formatters.toBnNum(alerts.length)})'
                            : 'Active Flood Warnings (${alerts.length})',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: RokkhaColors.forestDeep,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: alerts.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            isBn
                                ? 'বর্তমানে কোনো জেলায় সতর্কবার্তা জারি নেই।'
                                : 'No districts are currently on Watch or Alert.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: RokkhaColors.muted),
                          ),
                        ),
                      )
                    : ListView.separated(
                        controller: scrollCtrl,
                        itemCount: alerts.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final a = alerts[i];
                          final name = state.geo
                              .districtName(a.pcode, a.districtName, isBn);
                          return ListTile(
                            title: Text(
                              name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              a.division,
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: RiskBadge(
                              level: a.level,
                              probability: a.probability,
                              isBn: isBn,
                            ),
                            onTap: () {
                              Navigator.pop(ctx);
                              final match = state.districts
                                  .where((d) => d.pcode == a.pcode)
                                  .firstOrNull;
                              if (match != null) {
                                _mapController.move(match.center, 9.5);
                              }
                              DistrictDetailSheet.show(
                                context,
                                pcode: a.pcode,
                                districtName: a.districtName,
                                division: a.division,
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
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isBn = state.isBn;
    final alertCount = state.alertCount;

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: const LatLng(23.75, 90.35),
            initialZoom: 6.8,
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
            if (_showRivers && _rivers.isNotEmpty)
              PolylineLayer(
                polylines: _rivers
                    .map((line) => Polyline(
                          points: line,
                          color: RokkhaColors.river.withAlpha(180),
                          strokeWidth: 1.5,
                        ))
                    .toList(),
              ),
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

        // Top Floating Emergency Bar (Active Warnings Pill + Rivers Toggle)
        Positioned(
          top: 12,
          left: 12,
          right: 68,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Material(
                  color: RokkhaColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: () => _openActiveWarningsSheet(state),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: RokkhaColors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            size: 17,
                            color: alertCount > 0
                                ? RokkhaColors.riskAlert
                                : RokkhaColors.brand,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            alertCount > 0
                                ? (isBn
                                    ? '${Formatters.toBnNum(alertCount)}টি জেলায় সতর্কতা'
                                    : '$alertCount Active Warnings')
                                : (isBn
                                    ? 'সক্রিয় সতর্কতা দেখুন'
                                    : 'Active Warnings'),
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
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(
                    isBn ? 'নদী' : 'Rivers',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _showRivers ? Colors.white : RokkhaColors.forest,
                    ),
                  ),
                  selected: _showRivers,
                  selectedColor: RokkhaColors.forest,
                  backgroundColor: RokkhaColors.surface,
                  side: const BorderSide(color: RokkhaColors.border),
                  onSelected: (v) => setState(() => _showRivers = v),
                ),
              ],
            ),
          ),
        ),

        // Top-right Map Action Buttons (Search, Tap-to-Check 90m, GPS)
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
                tooltip: isBn ? '৯০মি স্থান পরীক্ষা' : 'Check 90m spot',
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
                tooltip: isBn ? 'আমার অবস্থান' : 'My GPS safety check',
                onTap: _locating ? null : _useGpsCheck,
              ),
            ],
          ),
        ),

        // Bottom-left Compact Legend (cleared above floating navbar)
        Positioned(
          bottom: 92,
          left: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: RokkhaColors.surface.withAlpha(240),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: RokkhaColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _LegendRow(RokkhaColors.riskAlert,
                    isBn ? 'সতর্কবার্তা' : 'Alert'),
                _LegendRow(RokkhaColors.riskWatch,
                    isBn ? 'সতর্কাবস্থা' : 'Watch'),
                _LegendRow(RokkhaColors.riskLow,
                    isBn ? 'কম ঝুঁকি' : 'Low chance'),
                _LegendRow(RokkhaColors.riskUnknown,
                    isBn ? 'তথ্য নেই' : 'No data'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow(this.color, this.label);
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: RokkhaColors.ink,
            ),
          ),
        ],
      ),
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
