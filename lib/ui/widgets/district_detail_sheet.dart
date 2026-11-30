import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/geospatial.dart';
import '../../data/models/ingestion.dart';
import '../../data/models/prediction.dart';
import '../../state/app_state.dart';
import 'common_widgets.dart';

class DistrictDetailSheet extends StatefulWidget {
  const DistrictDetailSheet({
    super.key,
    required this.pcode,
    required this.districtName,
    required this.division,
    this.prediction,
  });

  final String pcode;
  final String districtName;
  final String division;
  final DistrictPrediction? prediction;

  static Future<void> show(
    BuildContext context, {
    required String pcode,
    required String districtName,
    required String division,
    DistrictPrediction? prediction,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RokkhaColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.45,
        maxChildSize: 0.94,
        expand: false,
        builder: (_, controller) => DistrictDetailSheet(
          pcode: pcode,
          districtName: districtName,
          division: division,
          prediction: prediction,
        ),
      ),
    );
  }

  @override
  State<DistrictDetailSheet> createState() => _DistrictDetailSheetState();
}

class _DistrictDetailSheetState extends State<DistrictDetailSheet> {
  String _season = '2024';
  bool _loadingSat = true;
  bool _loadingRain = true;
  List<SatelliteObservation> _satObs = const [];
  List<RainPoint> _rainPts = const [];
  String? _satError;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final api = context.read<AppState>().api;
    final start = _season == '2022' ? '2022-05-01' : '2024-05-01';
    final end = _season == '2022' ? '2022-10-31' : '2024-10-31';

    setState(() {
      _loadingSat = true;
      _loadingRain = true;
      _satError = null;
    });

    try {
      final obs = await api.getDistrictSatelliteObservations(
        widget.pcode,
        startDate: start,
        endDate: end,
      );
      if (mounted) {
        setState(() {
          _satObs = obs;
          _loadingSat = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _satError = e.toString();
          _loadingSat = false;
        });
      }
    }

    try {
      final rainStart = _season == '2022' ? '2022-06-10' : '2024-08-15';
      final rainEnd = _season == '2022' ? '2022-06-25' : '2024-08-30';
      final rain = await api.getDistrictRain(
        widget.pcode,
        startDate: rainStart,
        endDate: rainEnd,
      );
      if (mounted) {
        setState(() {
          _rainPts = rain;
          _loadingRain = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingRain = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isBn = state.isBn;
    final name = state.geo.districtName(widget.pcode, widget.districtName, isBn);
    final pred = widget.prediction ?? state.predictionByPcode[widget.pcode];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: RokkhaColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: RokkhaColors.forest,
                      ),
                    ),
                    Text(
                      '${widget.division} · ${widget.pcode}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: RokkhaColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              RiskBadge(
                level: pred?.alertLevel,
                probability: pred?.probability,
                isBn: isBn,
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Model Input Features Summary
          if (pred != null) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: RokkhaColors.warmWhite,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: RokkhaColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isBn
                        ? 'পূর্বাভাসের বিবরণ (${Formatters.formatDisplayDate(pred.targetDate, isBn)})'
                        : 'Forecast Signals (${Formatters.formatDisplayDate(pred.targetDate, isBn)})',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: RokkhaColors.forest,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _MetricTile(
                        label: isBn ? '১ দিনের বৃষ্টি' : 'Rain (1d)',
                        value: pred.rain1d != null
                            ? '${Formatters.numStr(pred.rain1d!.toStringAsFixed(1), isBn)} mm'
                            : '—',
                      ),
                      _MetricTile(
                        label: isBn ? '৩ দিনের বৃষ্টি' : 'Rain (3d)',
                        value: pred.rain3d != null
                            ? '${Formatters.numStr(pred.rain3d!.toStringAsFixed(1), isBn)} mm'
                            : '—',
                      ),
                      _MetricTile(
                        label: isBn ? 'সর্বশেষ প্লাবন' : 'Last Flooded',
                        value: pred.lastFloodedShare != null
                            ? '${Formatters.numStr((pred.lastFloodedShare! * 100).toStringAsFixed(1), isBn)}%'
                            : '—',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
          ],

          // Season Toggle for Satellite & Rain Charts
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isBn
                    ? 'স্যাটেলাইট ও বৃষ্টিপাত বিশ্লেষণ'
                    : 'Satellite & Rainfall Timeline',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: RokkhaColors.forest,
                ),
              ),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: '2022', label: Text('2022')),
                  ButtonSegment(value: '2024', label: Text('2024')),
                ],
                selected: {_season},
                onSelectionChanged: (sel) {
                  setState(() => _season = sel.first);
                  _loadData();
                },
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Satellite Bar Chart
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: RokkhaColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: RokkhaColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isBn
                      ? 'সেন্টিনেল-১ রাডার প্লাবন (%)'
                      : 'Sentinel-1 SAR Flooded Area (%)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: RokkhaColors.forest,
                  ),
                ),
                const SizedBox(height: 12),
                if (_loadingSat)
                  const SizedBox(
                    height: 140,
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_satError != null)
                  Text(
                    isBn
                        ? 'স্যাটেলাইট তথ্য লোড করা যায়নি'
                        : 'Could not load satellite observations',
                    style: const TextStyle(color: RokkhaColors.muted),
                  )
                else if (_satObs.isEmpty)
                  Text(
                    isBn
                        ? 'এই মৌসুমের কোনো পর্যবেক্ষণ পাওয়া যায়নি'
                        : 'No satellite passes recorded for this season.',
                    style: const TextStyle(color: RokkhaColors.muted),
                  )
                else
                  SizedBox(
                    height: 150,
                    child: BarChart(
                      BarChartData(
                        gridData: const FlGridData(show: true),
                        borderData: FlBorderData(show: false),
                        titlesData: const FlTitlesData(
                          topTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          rightTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          bottomTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                        ),
                        barGroups: _satObs.take(24).toList().asMap().entries.map((e) {
                          final pct = (e.value.floodedShare * 100).clamp(0.0, 100.0);
                          return BarChartGroupData(
                            x: e.key,
                            barRods: [
                              BarChartRodData(
                                toY: pct,
                                color: e.value.flooded == true
                                    ? RokkhaColors.riskAlert
                                    : RokkhaColors.river,
                                width: 6,
                                borderRadius: BorderRadius.circular(2),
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
          const SizedBox(height: 14),

          // Rainfall Bar Chart
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: RokkhaColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: RokkhaColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isBn
                      ? 'দৈনিক বৃষ্টিপাত (মিমি · ERA5)'
                      : 'Daily Rainfall (mm · ERA5)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: RokkhaColors.forest,
                  ),
                ),
                const SizedBox(height: 12),
                if (_loadingRain)
                  const SizedBox(
                    height: 120,
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_rainPts.isEmpty)
                  Text(
                    isBn
                        ? 'বৃষ্টিপাতের তথ্য পাওয়া যায়নি'
                        : 'No rainfall records available for this window.',
                    style: const TextStyle(color: RokkhaColors.muted),
                  )
                else
                  SizedBox(
                    height: 130,
                    child: BarChart(
                      BarChartData(
                        gridData: const FlGridData(show: true),
                        borderData: FlBorderData(show: false),
                        titlesData: const FlTitlesData(
                          topTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          rightTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          bottomTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                        ),
                        barGroups: _rainPts.asMap().entries.map((e) {
                          return BarChartGroupData(
                            x: e.key,
                            barRods: [
                              BarChartRodData(
                                toY: e.value.mm ?? 0.0,
                                color: RokkhaColors.brand,
                                width: 8,
                                borderRadius: BorderRadius.circular(2),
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
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: RokkhaColors.muted),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: RokkhaColors.forest,
            ),
          ),
        ],
      ),
    );
  }
}
