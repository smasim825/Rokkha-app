import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/flood_contacts.dart';
import '../../core/theme/rokkha_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/asset.dart';
import '../../data/services/optimal_route_engine.dart';
import '../../state/app_state.dart';
import '../widgets/common_widgets.dart';

class AidScreen extends StatefulWidget {
  const AidScreen({super.key});

  @override
  State<AidScreen> createState() => _AidScreenState();
}

class _AidScreenState extends State<AidScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // Shelters state
  double _lat = 23.8103; // Dhaka default
  double _lng = 90.4125;
  String _originLabel = 'Dhaka';
  int _radiusKm = 25;
  String _assetType = '';
  bool _loadingShelters = true;
  bool _locating = false;
  String? _shelterError;
  List<AssetNearResult> _assets = const [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _fetchShelters();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchShelters() async {
    setState(() {
      _loadingShelters = true;
      _shelterError = null;
    });
    try {
      final res = await context.read<AppState>().api.findNearestAssets(
            _lng,
            _lat,
            radiusMeters: _radiusKm * 1000,
            assetType: _assetType.isEmpty ? null : _assetType,
            limit: 30,
          );
      if (mounted) {
        setState(() {
          _assets = res;
          _loadingShelters = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _shelterError = e.toString();
          _loadingShelters = false;
        });
      }
    }
  }

  Future<void> _useGps() async {
    setState(() => _locating = true);
    try {
      final loc = await context.read<AppState>().location.getCurrentLocation();
      if (!mounted) return;
      setState(() {
        _lat = loc.lat;
        _lng = loc.lng;
        _originLabel = context.read<AppState>().isBn
            ? 'আপনার জিপিএস অবস্থান'
            : 'Your GPS Location';
        _locating = false;
      });
      await _fetchShelters();
    } catch (e) {
      if (!mounted) return;
      setState(() => _locating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Future<void> _dial(String tel) async {
    final uri = Uri(scheme: 'tel', path: tel);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isBn = state.isBn;

    return Column(
      children: [
        Container(
          color: RokkhaColors.surface,
          child: TabBar(
            controller: _tabController,
            labelColor: RokkhaColors.forest,
            unselectedLabelColor: RokkhaColors.muted,
            indicatorColor: RokkhaColors.forest,
            labelPadding: const EdgeInsets.symmetric(horizontal: 4),
            labelStyle:
                const TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5),
            tabs: [
              Tab(
                icon: const Icon(Icons.home_work_outlined, size: 18),
                text: isBn ? 'আশ্রয়কেন্দ্র' : 'Nearest Shelters',
              ),
              Tab(
                icon: const Icon(Icons.phone_in_talk_outlined, size: 18),
                text: isBn ? 'হেল্পলাইন' : 'Emergency',
              ),
              Tab(
                icon: const Icon(Icons.alt_route_rounded, size: 18),
                text: isBn ? 'সেরা পথ খুঁজুন' : 'Best Route Find',
              ),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildSheltersTab(state, isBn),
              _buildContactsTab(isBn),
              _BestRouteTab(
                originLat: _lat,
                originLng: _lng,
                originLabel: _originLabel,
                assets: _assets,
                isBn: isBn,
                locating: _locating,
                onUseGps: _useGps,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSheltersTab(AppState state, bool isBn) {
    final types = [
      ('', isBn ? 'সব' : 'All'),
      ('flood_shelter', isBn ? 'আশ্রয়কেন্দ্র' : 'Shelter'),
      ('hospital', isBn ? 'হাসপাতাল' : 'Hospital'),
      ('clinic', isBn ? 'ক্লিনিক' : 'Clinic'),
      ('school', isBn ? 'স্কুল' : 'School'),
    ];

    return RefreshIndicator(
      color: RokkhaColors.forest,
      onRefresh: _fetchShelters,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
        children: [
          // Location & GPS Controls
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.my_location,
                          size: 18, color: RokkhaColors.forest),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${isBn ? "অবস্থান" : "Origin"}: $_originLabel',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: RokkhaColors.forest,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _locating ? null : _useGps,
                        icon: _locating
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.gps_fixed, size: 16),
                        label: Text(isBn ? 'জিপিএস' : 'Use GPS'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText:
                                isBn ? 'জেলা নির্বাচন' : 'Or pick district',
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                          ),
                          items: state.districts
                              .map((d) => DropdownMenuItem(
                                    value: d.pcode,
                                    child: Text(isBn ? d.nameBn : d.name),
                                  ))
                              .toList(),
                          onChanged: (pcode) {
                            if (pcode == null) return;
                            final d = state.districts
                                .firstWhere((x) => x.pcode == pcode);
                            setState(() {
                              _lat = d.center.latitude;
                              _lng = d.center.longitude;
                              _originLabel = isBn ? d.nameBn : d.name;
                            });
                            _fetchShelters();
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 105,
                        child: DropdownButtonFormField<int>(
                          initialValue: _radiusKm,
                          decoration: InputDecoration(
                            labelText: isBn ? 'ব্যাসার্ধ' : 'Radius',
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 10),
                          ),
                          items: [5, 10, 25, 50]
                              .map((km) => DropdownMenuItem(
                                    value: km,
                                    child: Text(
                                        '${Formatters.numStr(km, isBn)} km'),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v == null) return;
                            setState(() => _radiusKm = v);
                            _fetchShelters();
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: types.map((t) {
                        final selected = _assetType == t.$1;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(
                              t.$2,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: selected
                                    ? Colors.white
                                    : RokkhaColors.forest,
                              ),
                            ),
                            selected: selected,
                            selectedColor: RokkhaColors.forest,
                            backgroundColor: RokkhaColors.surface,
                            checkmarkColor: Colors.white,
                            side: const BorderSide(color: RokkhaColors.border),
                            onSelected: (_) {
                              setState(() => _assetType = t.$1);
                              _fetchShelters();
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          if (_loadingShelters)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_shelterError != null)
            ErrorRetryBox(
              message: _shelterError!,
              retryLabel: state.s.retry,
              onRetry: _fetchShelters,
            )
          else if (_assets.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: RokkhaColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: RokkhaColors.border),
              ),
              child: Text(
                isBn
                    ? 'এই ব্যাসার্ধের মধ্যে কোনো আশ্রয়কেন্দ্র বা ক্লিনিক পাওয়া যায়নি। ব্যাসার্ধ বাড়িয়ে দেখুন।'
                    : 'No facilities found within $_radiusKm km. Try increasing the radius.',
                textAlign: TextAlign.center,
              ),
            )
          else
            ..._assets.map((item) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: const CircleAvatar(
                      backgroundColor: RokkhaColors.brandSoft,
                      child: Icon(Icons.local_hospital_outlined,
                          color: RokkhaColors.forest),
                    ),
                    title: Text(
                      item.asset.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: RokkhaColors.forest,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 3),
                        Text(
                          '${item.asset.assetType.replaceAll('_', ' ')} · ${Formatters.formatDistanceKm(item.distanceKilometers, isBn)}',
                          style: const TextStyle(
                              fontSize: 12, color: RokkhaColors.muted),
                        ),
                        if (item.asset.occupancy != null)
                          Text(
                            isBn
                                ? 'ধারণক্ষমতা: ${Formatters.toBnNum(item.asset.occupancy!)}'
                                : 'Capacity: ${item.asset.occupancy}',
                            style: const TextStyle(
                                fontSize: 12, color: RokkhaColors.ink),
                          ),
                      ],
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.directions,
                          color: RokkhaColors.brand),
                      tooltip: isBn ? 'দিকনির্দেশনা' : 'Directions',
                      onPressed: () => _openUrl(
                        'https://www.google.com/maps/search/?api=1&query=${item.asset.lat},${item.asset.lng}',
                      ),
                    ),
                  ),
                )),
        ],
      ),
    );
  }

  Widget _buildContactsTab(bool isBn) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
      children: [
        Text(
          isBn ? 'যাচাইকৃত জরুরি যোগাযোগ নম্বর' : 'Verified Flood Helplines',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: RokkhaColors.forest,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          isBn
              ? 'সরকারি ও দুর্যোগ ব্যবস্থাপনা দপ্তর থেকে যাচাইকৃত নম্বর।'
              : 'Official numbers verified from government and disaster agencies.',
          style: const TextStyle(fontSize: 13, color: RokkhaColors.muted),
        ),
        const SizedBox(height: 14),
        ...verifiedFloodContacts.map((c) {
          final title = (isBn && c.nameBn != null) ? c.nameBn! : c.nameEn;
          final desc = isBn ? c.providesBn : c.providesEn;
          final coverage = isBn ? c.coverageBn : c.coverageEn;
          final hours = isBn ? c.hoursBn : c.hoursEn;
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: RokkhaColors.forest,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    desc,
                    style:
                        const TextStyle(fontSize: 13, color: RokkhaColors.ink),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    hours != null ? '$coverage · $hours' : coverage,
                    style: const TextStyle(
                        fontSize: 12, color: RokkhaColors.muted),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: c.emergencyLine
                                ? RokkhaColors.danger
                                : RokkhaColors.brand,
                          ),
                          onPressed: () => _dial(c.tel),
                          icon: const Icon(Icons.call, size: 18),
                          label: Text(
                            Formatters.numStr(c.number, isBn),
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: isBn ? 'উৎস দেখুন' : 'View source',
                        icon: const Icon(Icons.open_in_new,
                            color: RokkhaColors.muted),
                        onPressed: () => _openUrl(c.source),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _ShelterPin {
  const _ShelterPin({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
    this.subtitle = 'Flood Shelter',
  });

  final String id;
  final String name;
  final double lat;
  final double lng;
  final String subtitle;
}

class _BestRouteTab extends StatefulWidget {
  const _BestRouteTab({
    required this.originLat,
    required this.originLng,
    required this.originLabel,
    required this.assets,
    required this.isBn,
    required this.locating,
    required this.onUseGps,
  });

  final double originLat;
  final double originLng;
  final String originLabel;
  final List<AssetNearResult> assets;
  final bool isBn;
  final bool locating;
  final VoidCallback onUseGps;

  @override
  State<_BestRouteTab> createState() => _BestRouteTabState();
}

class _BestRouteTabState extends State<_BestRouteTab> {
  final MapController _mapController = MapController();

  RouteStrategy _strategy = RouteStrategy.leastRisk;
  double _extraWaterDepthM = 0.0;
  bool _blockFloodedRoads = false;
  bool _blockHighRiskSegments = false;
  bool _allowBoats = true;

  String? _selectedShelterId;
  int _selectedRouteIdx = 0;
  bool _loadingRoutes = false;
  bool _simulatingRural = false;
  List<RouteOption> _routes = const [];

  static const double _ruralFloodLat = 25.0658; // Sunamganj Haor flood basin
  static const double _ruralFloodLng = 91.3950;

  double get _activeLat => _simulatingRural ? _ruralFloodLat : widget.originLat;
  double get _activeLng => _simulatingRural ? _ruralFloodLng : widget.originLng;
  String get _activeOriginLabel => _simulatingRural
      ? (widget.isBn
          ? 'সিমুলেশন: ১৯ জুন ২০২২ • সুনামগঞ্জ'
          : 'SIMULATION • June 19, 2022 Sunamganj')
      : widget.originLabel;

  List<_ShelterPin> get _shelters {
    if (!_simulatingRural && widget.assets.isNotEmpty) {
      return widget.assets
          .map(
            (r) => _ShelterPin(
              id: r.asset.id,
              name: r.asset.name,
              lat: r.asset.lat,
              lng: r.asset.lng,
              subtitle: r.asset.assetType.replaceAll('_', ' '),
            ),
          )
          .toList();
    }
    // In 2022 Sunamganj Simulation, use real road-connected town shelters
    // on the main Sunamganj Town road network so OSRM routes follow real roads
    // cleanly without crossing unbridged river points.
    final bn = widget.isBn;
    if (_simulatingRural) {
      return [
        _ShelterPin(
          id: 'sim_1',
          name: bn ? 'সুনামগঞ্জ সরকারি কলেজ আশ্রয়' : 'Sunamganj Govt. College Shelter',
          lat: 25.0666,
          lng: 91.4046,
        ),
        _ShelterPin(
          id: 'sim_2',
          name: bn ? 'সুনামগঞ্জ স্টেডিয়াম আশ্রয়কেন্দ্র' : 'Sunamganj Stadium Shelter',
          lat: 25.0616,
          lng: 91.4018,
        ),
        _ShelterPin(
          id: 'sim_3',
          name: bn ? 'মল্লিকপুর উচ্চ বিদ্যালয় আশ্রয়' : 'Mallikpur High School Shelter',
          lat: 25.0592,
          lng: 91.3878,
        ),
        _ShelterPin(
          id: 'sim_4',
          name: bn ? 'সুনামগঞ্জ সদর হাসপাতাল আশ্রয়' : 'Sadar Hospital Relief Hub',
          lat: 25.0694,
          lng: 91.3992,
        ),
        _ShelterPin(
          id: 'sim_5',
          name: bn ? 'কাজির পয়েন্ট কমিউনিটি কেন্দ্র' : 'Kazir Point Community Hall',
          lat: 25.0686,
          lng: 91.4024,
        ),
      ];
    }

    // 8 nearby shelters around current origin
    final lat = _activeLat;
    final lng = _activeLng;
    return [
      _ShelterPin(
        id: 'local_1',
        name: bn ? 'প্রাথমিক বিদ্যালয় আশ্রয়কেন্দ্র' : 'Primary School Shelter',
        lat: lat + 0.014,
        lng: lng + 0.012,
      ),
      _ShelterPin(
        id: 'local_2',
        name: bn ? 'কমিউনিটি সেন্টার আশ্রয়কেন্দ্র' : 'Community Center Shelter',
        lat: lat - 0.011,
        lng: lng + 0.018,
      ),
      _ShelterPin(
        id: 'local_3',
        name: bn ? 'ইউনিয়ন পরিষদ ত্রাণ কেন্দ্র' : 'Union Relief & Medical Hub',
        lat: lat + 0.019,
        lng: lng - 0.015,
      ),
      _ShelterPin(
        id: 'local_4',
        name: bn ? 'উচ্চভূমি কলেজ আশ্রয়কেন্দ্র' : 'High-Ground College Shelter',
        lat: lat - 0.017,
        lng: lng - 0.013,
      ),
      _ShelterPin(
        id: 'local_5',
        name: bn ? 'বাঁধ ঘাট আশ্রয়কেন্দ্র' : 'Embankment Ghat Shelter',
        lat: lat + 0.008,
        lng: lng + 0.024,
      ),
      _ShelterPin(
        id: 'local_6',
        name: bn ? 'মাদ্রাসা উঁচু মাঠ আশ্রয়' : 'Madrasah High-Ground Shelter',
        lat: lat - 0.022,
        lng: lng + 0.006,
      ),
      _ShelterPin(
        id: 'local_7',
        name: bn ? 'উপজেলা স্বাস্থ্য কমপ্লেক্স' : 'Upazila Health Complex',
        lat: lat + 0.025,
        lng: lng + 0.004,
      ),
      _ShelterPin(
        id: 'local_8',
        name: bn ? 'নদী ঘাট নিরাপদ আশ্রয়' : 'River Ghat Safe Point',
        lat: lat - 0.007,
        lng: lng - 0.022,
      ),
    ];
  }

  _ShelterPin? get _selectedShelter {
    if (_selectedShelterId == null) return null;
    for (final s in _shelters) {
      if (s.id == _selectedShelterId) return s;
    }
    return null;
  }

  Future<void> _recomputeRoutes() async {
    final shelter = _selectedShelter;
    if (shelter == null) {
      setState(() {
        _routes = const [];
        _selectedRouteIdx = 0;
        _loadingRoutes = false;
      });
      return;
    }

    setState(() => _loadingRoutes = true);
    final targetId = shelter.id;
    final found = await OptimalRouteEngine.fetchRealRoadRoutes(
      originLat: _activeLat,
      originLng: _activeLng,
      shelterLat: shelter.lat,
      shelterLng: shelter.lng,
      shelterName: shelter.name,
      strategy: _strategy,
      conditions: RouteConditions(
        extraWaterDepthM: _extraWaterDepthM,
        blockFloodedRoads: _blockFloodedRoads,
        blockHighRiskSegments: _blockHighRiskSegments,
        allowBoats: _allowBoats,
      ),
    );

    if (!mounted || _selectedShelterId != targetId) return;
    setState(() {
      _routes = found;
      _selectedRouteIdx = 0;
      _loadingRoutes = false;
    });
  }

  void _selectShelter(_ShelterPin s) {
    _selectedShelterId = s.id;
    _recomputeRoutes();
    final midLat = (_activeLat + s.lat) / 2;
    final midLng = (_activeLng + s.lng) / 2;
    _mapController.move(LatLng(midLat, midLng), 13.4);
  }

  @override
  Widget build(BuildContext context) {
    final isBn = widget.isBn;
    final shelters = _shelters;
    final selected = _selectedShelter;
    final activeRoute = (_routes.isNotEmpty && _selectedRouteIdx < _routes.length)
        ? _routes[_selectedRouteIdx]
        : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 96),
      children: [
        // Strategy Selector (ONLY 2 options: Best Distance & Least Risk Level)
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
                  const Icon(Icons.my_location,
                      size: 16, color: RokkhaColors.forestDeep),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${isBn ? "অবস্থান" : "Origin"}: $_activeOriginLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                        color: RokkhaColors.forestDeep,
                      ),
                    ),
                  ),
                ],
              ),
              if (_simulatingRural) ...[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: RokkhaColors.warningSoft,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: RokkhaColors.amber),
                  ),
                  child: Text(
                    isBn
                        ? 'সিমুলেশন মোড: ১৯ জুন ২০২২ সুনামগঞ্জ বন্যা পরিস্থিতি'
                        : 'SIMULATION: June 19, 2022 Sunamganj Flood Scenario',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: RokkhaColors.warning,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 6),
                        minimumSize: const Size(0, 34),
                        side: const BorderSide(color: RokkhaColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: widget.locating
                          ? null
                          : () {
                              if (_simulatingRural) {
                                setState(() {
                                  _simulatingRural = false;
                                  _selectedShelterId = null;
                                  _routes = const [];
                                });
                              }
                              widget.onUseGps();
                            },
                      icon: const Icon(Icons.gps_fixed, size: 14),
                      label: Text(
                        isBn ? 'জিপিএস অবস্থান' : 'Use GPS',
                        style: const TextStyle(
                            fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: _simulatingRural
                            ? RokkhaColors.warningSoft
                            : RokkhaColors.page,
                        foregroundColor: _simulatingRural
                            ? RokkhaColors.warning
                            : RokkhaColors.forestDeep,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 6),
                        minimumSize: const Size(0, 34),
                        side: BorderSide(
                          color: _simulatingRural
                              ? RokkhaColors.amber
                              : RokkhaColors.border,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () {
                        setState(() {
                          _simulatingRural = !_simulatingRural;
                          _selectedShelterId = null;
                          _selectedRouteIdx = 0;
                          _routes = const [];
                        });
                        _mapController.move(
                          LatLng(_activeLat, _activeLng),
                          13.0,
                        );
                      },
                      icon: const Icon(Icons.flood_outlined, size: 14),
                      label: Text(
                        _simulatingRural
                            ? (isBn ? 'সিমুলেশন বন্ধ' : 'Exit Simulation')
                            : (isBn
                                ? '২০২২ বন্যা সিমুলেশন'
                                : '2022 Flood Simulation'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                isBn
                    ? 'পথ নির্বাচনের ধরন (২টি বিকল্প):'
                    : 'Route Priority (2 Options):',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: RokkhaColors.muted,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _StrategyChip(
                      selected: _strategy == RouteStrategy.shortestDistance,
                      icon: Icons.straighten_rounded,
                      label: isBn ? 'সবচেয়ে কম দূরত্ব' : 'Best Distance',
                      onTap: () {
                        _strategy = RouteStrategy.shortestDistance;
                        _recomputeRoutes();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StrategyChip(
                      selected: _strategy == RouteStrategy.leastRisk,
                      icon: Icons.verified_user_outlined,
                      label: isBn ? 'সবচেয়ে কম ঝুঁকি' : 'Least Risk Level',
                      onTap: () {
                        _strategy = RouteStrategy.leastRisk;
                        _recomputeRoutes();
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Interactive Map with Home-Symbol Shelters & Optimal Routes
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Container(
            height: 410,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: RokkhaColors.border),
            ),
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: LatLng(_activeLat, _activeLng),
                    initialZoom: 13.0,
                    minZoom: 6.0,
                    maxZoom: 17.0,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://mt1.google.com/vt/lyrs=m&hl=${isBn ? "bn" : "en"}&x={x}&y={y}&z={z}',
                      userAgentPackageName: 'com.rokkha.rokkha_mobile',
                      maxZoom: 18,
                    ),
                    // Candidate alternative routes (muted) + active best route (bold)
                    if (_routes.isNotEmpty)
                      PolylineLayer(
                        polylines: [
                          for (int i = 0; i < _routes.length; i++)
                            if (i != _selectedRouteIdx)
                              Polyline(
                                points: _routes[i]
                                    .polylinePoints
                                    .map((p) => LatLng(p.lat, p.lng))
                                    .toList(),
                                color: RokkhaColors.muted.withAlpha(130),
                                strokeWidth: 3.2,
                              ),
                          if (activeRoute != null)
                            Polyline(
                              points: activeRoute.polylinePoints
                                  .map((p) => LatLng(p.lat, p.lng))
                                  .toList(),
                              color: _strategy == RouteStrategy.leastRisk
                                  ? const Color(0xFF27966B)
                                  : const Color(0xFFD49A36),
                              strokeWidth: 5.5,
                            ),
                        ],
                      ),
                    MarkerLayer(
                      markers: [
                        // User Origin Marker
                        Marker(
                          point: LatLng(_activeLat, _activeLng),
                          width: 26,
                          height: 26,
                          child: Container(
                            decoration: BoxDecoration(
                              color: RokkhaColors.forestDeep,
                              shape: BoxShape.circle,
                              border:
                                  Border.all(color: Colors.white, width: 1.8),
                            ),
                            child: const Icon(Icons.my_location,
                                size: 14, color: Colors.white),
                          ),
                        ),
                        // Shelter Home-Symbol Markers (compact)
                        for (final s in shelters)
                          Marker(
                            point: LatLng(s.lat, s.lng),
                            width: 28,
                            height: 28,
                            child: GestureDetector(
                              onTap: () => _selectShelter(s),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: selected?.id == s.id
                                      ? RokkhaColors.dangerAccent
                                      : RokkhaColors.surface,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: selected?.id == s.id
                                        ? Colors.white
                                        : RokkhaColors.forestDeep,
                                    width: 1.5,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Colors.black26,
                                      blurRadius: 3,
                                      offset: Offset(0, 1.5),
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  Icons.home_rounded,
                                  size: 14,
                                  color: selected?.id == s.id
                                      ? Colors.white
                                      : RokkhaColors.forestDeep,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                Positioned(
                  left: 10,
                  top: 10,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: RokkhaColors.surface.withAlpha(240),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: RokkhaColors.border),
                    ),
                    child: Text(
                      selected == null
                          ? (isBn
                              ? 'মানচিত্রে যেকোনো 🏠 আশ্রয়কেন্দ্রে ট্যাপ করুন'
                              : 'Tap any 🏠 shelter on the map')
                          : _loadingRoutes
                              ? '${selected.name} • ${isBn ? "পথ খোঁজা হচ্ছে…" : "Finding real routes…"}'
                              : '${selected.name} • ${_routes.length}/6 ${isBn ? "টি পথ" : "routes"}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: RokkhaColors.forestDeep,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Water & Road Situation Modifiers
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
                    ? 'রাস্তা ও পানির অবস্থা অনুযায়ী পথ পরিবর্তন করুন'
                    : 'Modify Paths by Water & Road Situation',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: RokkhaColors.forestDeep,
                ),
              ),
              const SizedBox(height: 8),
              // Row 1 (1x3): Water Depth with icons
              Row(
                children: [
                  Expanded(
                    child: _OptionGridBtn(
                      selected: _extraWaterDepthM == 0.0,
                      icon: Icons.water_drop_outlined,
                      label: isBn ? 'স্বাভাবিক' : 'Normal',
                      onTap: () {
                        _extraWaterDepthM = 0.0;
                        _recomputeRoutes();
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _OptionGridBtn(
                      selected: _extraWaterDepthM == 0.3,
                      icon: Icons.waves_rounded,
                      label: isBn ? 'হাঁটু (0.3m)' : 'Knee (0.3m)',
                      onTap: () {
                        _extraWaterDepthM = 0.3;
                        _recomputeRoutes();
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _OptionGridBtn(
                      selected: _extraWaterDepthM == 0.7,
                      icon: Icons.flood_rounded,
                      label: isBn ? 'গভীর (0.7m)' : 'Deep (0.7m)',
                      onTap: () {
                        _extraWaterDepthM = 0.7;
                        _recomputeRoutes();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // Row 2 (1x3): Road & Boat Filters with icons
              Row(
                children: [
                  Expanded(
                    child: _OptionGridBtn(
                      selected: _blockFloodedRoads,
                      icon: Icons.block_rounded,
                      label: isBn ? 'প্লাবিত বাদ' : 'No Flooded',
                      onTap: () {
                        _blockFloodedRoads = !_blockFloodedRoads;
                        _recomputeRoutes();
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _OptionGridBtn(
                      selected: _blockHighRiskSegments,
                      icon: Icons.warning_amber_rounded,
                      label: isBn ? 'ঝুঁকি বাদ' : 'No High Risk',
                      onTap: () {
                        _blockHighRiskSegments = !_blockHighRiskSegments;
                        _recomputeRoutes();
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _OptionGridBtn(
                      selected: _allowBoats,
                      icon: Icons.directions_boat_outlined,
                      label: isBn ? 'নৌকা চালু' : 'Boats On',
                      onTap: () {
                        _allowBoats = !_allowBoats;
                        _recomputeRoutes();
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Route Results (0..4 routes)
        if (selected != null && !_loadingRoutes && _routes.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: RokkhaColors.dangerSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: RokkhaColors.dangerAccent),
            ),
            child: Text(
              isBn
                  ? 'বর্তমান পানি ও রাস্তার অবস্থায় কোনো নিরাপদ পথ পাওয়া যায়নি (০টি পথ)। অনুগ্রহ করে পানির স্তর বা বিকল্প পরিবর্তন করুন।'
                  : 'No safe route possible (0 routes) under current water & road conditions. Try adjusting road filters or enabling boats.',
              style: const TextStyle(
                color: RokkhaColors.dangerAccent,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          )
        else if (activeRoute != null) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: RokkhaColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _strategy == RouteStrategy.leastRisk
                    ? const Color(0xFF27966B)
                    : const Color(0xFFD49A36),
                width: 1.5,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      _strategy == RouteStrategy.leastRisk
                          ? Icons.verified_user_rounded
                          : Icons.directions_rounded,
                      color: _strategy == RouteStrategy.leastRisk
                          ? const Color(0xFF27966B)
                          : const Color(0xFFD49A36),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${selected!.name} (${activeRoute.totalKm} km • ${activeRoute.totalMinutes} min)',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: RokkhaColors.forestDeep,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${activeRoute.riskLabel} (score ${activeRoute.totalRisk}) • ${activeRoute.modes.join(" → ")}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: RokkhaColors.muted,
                  ),
                ),
                if (_routes.length > 1) ...[
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _routes.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 6,
                      mainAxisSpacing: 6,
                      mainAxisExtent: 38,
                    ),
                    itemBuilder: (ctx, i) {
                      final r = _routes[i];
                      final isBoat = r.modes.contains('boat');
                      return _OptionGridBtn(
                        selected: _selectedRouteIdx == i,
                        icon: isBoat
                            ? Icons.directions_boat_outlined
                            : Icons.alt_route_rounded,
                        label: 'Path ${i + 1}: ${r.totalKm}km • R${r.totalRisk}',
                        onTap: () => setState(() => _selectedRouteIdx = i),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _StrategyChip extends StatelessWidget {
  const _StrategyChip({
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? RokkhaColors.forestDeep : RokkhaColors.page,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? RokkhaColors.forestDeep : RokkhaColors.border,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : RokkhaColors.forestDeep,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : RokkhaColors.forestDeep,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionGridBtn extends StatelessWidget {
  const _OptionGridBtn({
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? RokkhaColors.brandSoft : RokkhaColors.page,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? RokkhaColors.brand : RokkhaColors.border,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected
                  ? RokkhaColors.brandStrong
                  : RokkhaColors.forestDeep,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? RokkhaColors.brandStrong
                      : RokkhaColors.forestDeep,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
