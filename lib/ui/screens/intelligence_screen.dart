import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/geospatial.dart';
import '../../data/models/prediction.dart';
import '../../state/app_state.dart';
import '../widgets/common_widgets.dart';
import '../widgets/district_detail_sheet.dart';

class IntelligenceScreen extends StatefulWidget {
  const IntelligenceScreen({super.key, required this.onOpenAccount});

  final VoidCallback onOpenAccount;

  @override
  State<IntelligenceScreen> createState() => _IntelligenceScreenState();
}

class _IntelligenceScreenState extends State<IntelligenceScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _loading = true;
  String? _error;
  ModelStatus? _modelStatus;
  List<DistrictHistoryRow> _rankedDistricts = const [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final api = context.read<AppState>().api;
    try {
      final results = await Future.wait([
        api.getModelStatus(),
        api.getFloodDistricts(),
      ]);
      if (mounted) {
        setState(() {
          _modelStatus = results[0] as ModelStatus;
          _rankedDistricts = (results[1] as List<DistrictHistoryRow>)
            ..sort((a, b) => (a.rank ?? 999).compareTo(b.rank ?? 999));
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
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
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: RokkhaColors.forest,
            unselectedLabelColor: RokkhaColors.muted,
            indicatorColor: RokkhaColors.forest,
            labelStyle:
                const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            tabs: [
              Tab(text: isBn ? 'পদ্ধতি ও ফিচার' : 'Methodology'),
              Tab(text: isBn ? 'তথ্য ও জেলা র‍্যাঙ্ক' : 'Data & Districts'),
              Tab(text: isBn ? 'বেঞ্চমার্ক' : 'Benchmarks'),
              Tab(text: isBn ? 'সীমাবদ্ধতা ও অ্যাকাউন্ট' : 'Limits & Account'),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: Center(
                        child: ErrorRetryBox(
                          message: _error!,
                          retryLabel: state.s.retry,
                          onRetry: _load,
                        ),
                      ),
                    )
                  : TabBarView(
                      controller: _tabController,
                      children: [
                        _buildMethodologyTab(isBn),
                        _buildDataTab(state, isBn),
                        _buildBenchmarkTab(isBn),
                        _buildLimitsTab(state, isBn),
                      ],
                    ),
        ),
      ],
    );
  }

  Widget _buildMethodologyTab(bool isBn) {
    final m = _modelStatus;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.memory, color: RokkhaColors.forest),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isBn
                            ? 'সক্রিয় এআই পূর্বাভাস মডেল'
                            : 'Active Predictive Engine',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: RokkhaColors.forest,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: RokkhaColors.brandSoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        m?.status.toUpperCase() ?? 'READY',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: RokkhaColors.brandStrong,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _kv(isBn ? 'সংস্করণ' : 'Version', m?.version ?? '—'),
                _kv(isBn ? 'অ্যালগরিদম' : 'Algorithm',
                    m?.algorithm ?? 'XGBoost binary:logistic'),
                _kv(isBn ? 'প্রশিক্ষণের তারিখ' : 'Trained On',
                    m?.trainedOn ?? '—'),
                _kv(isBn ? 'প্রকাশের সময়' : 'Issue Time',
                    m?.issueTime ?? '00:00 UTC daily'),
                if (m?.whatIsPredicted != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    m!.whatIsPredicted!,
                    style: const TextStyle(
                      fontSize: 13,
                      color: RokkhaColors.ink,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isBn ? 'মডেল ইনপুট ফিচারসমূহ' : 'Model Input Features',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: RokkhaColors.forest,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: (m?.featureNames.isNotEmpty == true
                          ? m!.featureNames
                          : const [
                              'rain_1d',
                              'rain_3d',
                              'rain_7d',
                              'rain_14d',
                              'rain_30d',
                              'river_log_discharge',
                              'last_flooded_share',
                              'days_since_last_observation',
                            ])
                      .map((f) => Chip(
                            backgroundColor: RokkhaColors.limestone,
                            side: BorderSide.none,
                            label: Text(
                              f,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: RokkhaColors.forest,
                              ),
                            ),
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDataTab(AppState state, bool isBn) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isBn
                      ? 'কালানুক্রমিক ডেটাসেট বিভাজন (লিক-মুক্ত)'
                      : 'Chronological Dataset Partitioning',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: RokkhaColors.forest,
                  ),
                ),
                const SizedBox(height: 8),
                _kv('Train (2016–2021)', '13,839 district-days'),
                _kv('Validation (2022)', '3,214 district-days'),
                _kv('Test (2023–2024)', '6,428 district-days'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          isBn
              ? 'ঐতিহাসিক প্লাবন অনুযায়ী জেলার ক্রম (ট্যাপ করে বিস্তারিত দেখুন)'
              : 'Districts Ranked by Historical Flood Frequency',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: RokkhaColors.forest,
          ),
        ),
        const SizedBox(height: 8),
        ..._rankedDistricts.take(20).map((d) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: RokkhaColors.limestone,
                  child: Text(
                    '#${Formatters.numStr(d.rank ?? '-', isBn)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: RokkhaColors.forest,
                    ),
                  ),
                ),
                title: Text(
                  state.geo.districtName(d.pcode, d.name, isBn),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  isBn
                      ? '${d.division} · প্লাবিত: ${Formatters.toBnNum(d.eventsFlooded)}/${Formatters.toBnNum(d.eventsObserved)} ঘটনা'
                      : '${d.division} · Flooded ${d.eventsFlooded}/${d.eventsObserved} events',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => DistrictDetailSheet.show(
                  context,
                  pcode: d.pcode,
                  districtName: d.name,
                  division: d.division,
                  prediction: state.predictionByPcode[d.pcode],
                ),
              ),
            )),
      ],
    );
  }

  Widget _buildBenchmarkTab(bool isBn) {
    final benchmarks = [
      ('Persistence', 0.241, 0.612, 0.089),
      ('Rain Heuristic', 0.315, 0.694, 0.076),
      ('GloFAS Exceed.', 0.442, 0.763, 0.062),
      ('Rokkha XGBoost', 0.684, 0.891, 0.038),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isBn ? 'PR-AUC তুলনা (বেসলাইন বনাম রক্ষা)' : 'PR-AUC Benchmark Comparison',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: RokkhaColors.forest,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 180,
                  child: BarChart(
                    BarChartData(
                      maxY: 1.0,
                      gridData: const FlGridData(show: true),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                        rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (val, _) {
                              final idx = val.toInt();
                              if (idx < 0 || idx >= benchmarks.length) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  benchmarks[idx].$1.split(' ').first,
                                  style: const TextStyle(fontSize: 10),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: benchmarks.asMap().entries.map((e) {
                        final isRokkha = e.key == benchmarks.length - 1;
                        return BarChartGroupData(
                          x: e.key,
                          barRods: [
                            BarChartRodData(
                              toY: e.value.$2,
                              width: 24,
                              color: isRokkha
                                  ? RokkhaColors.brand
                                  : RokkhaColors.sage,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isBn ? 'মূল্যায়ন মেট্রিক্স টেবিল' : 'Evaluation Metrics Table',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: RokkhaColors.forest,
                  ),
                ),
                const SizedBox(height: 10),
                ...benchmarks.map((b) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: Text(
                              b.$1,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                          ),
                          Expanded(
                            child: Text('PR: ${b.$2}',
                                style: const TextStyle(fontSize: 12)),
                          ),
                          Expanded(
                            child: Text('ROC: ${b.$3}',
                                style: const TextStyle(fontSize: 12)),
                          ),
                          Expanded(
                            child: Text('Brier: ${b.$4}',
                                style: const TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                    )),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLimitsTab(AppState state, bool isBn) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Card(
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: RokkhaColors.brandSoft,
              child: Icon(Icons.person_outline, color: RokkhaColors.forest),
            ),
            title: Text(
              state.currentUser != null
                  ? '${state.currentUser!.name} (${state.currentUser!.role})'
                  : (isBn ? 'অ্যাকাউন্ট ও হোম লোকেশন' : 'Account & Home Location'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              state.currentUser != null
                  ? state.currentUser!.email
                  : (isBn
                      ? 'লগইন, নিবন্ধন ও সংরক্ষিত অবস্থান দেখুন'
                      : 'Sign in, register, or manage your saved home location'),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: widget.onOpenAccount,
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isBn ? 'সতর্কতা ও সীমাবদ্ধতা' : 'Warnings & Limitations',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: RokkhaColors.forest,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isBn
                      ? '• রক্ষা একটি গবেষণা ও নাগরিক সচেতনতামূলক প্ল্যাটফর্ম, সরকারি সতর্কবার্তা (ffwc.gov.bd) নয়।\n'
                          '• মডেল ৯৫%-এর বেশি সম্ভাবনা দেখালে "৯৫%-এর বেশি" হিসেবে দেখানো হয়।\n'
                          '• পাহাড়ি ও ঘনবসতিপূর্ণ শহরাঞ্চলে সেন্টিনেল-১ রাডার প্লাবন শনাক্ত করতে পারে না — অনুপস্থিত তথ্যকে কখনো নিরাপদ ধরা হয় না।'
                      : '• Rokkha is a climate intelligence tool, not an official government warning (ffwc.gov.bd).\n'
                          '• Probabilities above 95% are displayed as "more than 95%" to reflect calibration bounds.\n'
                          '• Sentinel-1 SAR cannot reliably map flooding in dense urban cores or steep hills — missing data is never treated as safe.',
                  style: const TextStyle(
                    fontSize: 13,
                    color: RokkhaColors.ink,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        AttributionCard(isBn: isBn),
      ],
    );
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              k,
              style: const TextStyle(
                fontSize: 12,
                color: RokkhaColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: const TextStyle(
                fontSize: 13,
                color: RokkhaColors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
