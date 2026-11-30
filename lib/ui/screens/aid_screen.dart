import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/flood_contacts.dart';
import '../../core/theme/rokkha_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/asset.dart';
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
    _tabController = TabController(length: 2, vsync: this);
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
            labelStyle:
                const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            tabs: [
              Tab(
                icon: const Icon(Icons.home_work_outlined, size: 18),
                text: isBn ? 'নিকটস্থ আশ্রয়কেন্দ্র' : 'Nearest Shelters',
              ),
              Tab(
                icon: const Icon(Icons.phone_in_talk_outlined, size: 18),
                text: isBn ? 'জরুরি হেল্পলাইন' : 'Emergency Contacts',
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
