import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/alert.dart';
import '../../state/app_state.dart';
import '../widgets/common_widgets.dart';
import '../widgets/district_detail_sheet.dart';

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  String _selectedPcode = '';
  String _levelFilter = 'all'; // all | alert | watch

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isBn = state.isBn;

    final filtered = state.alerts.where((a) {
      if (_selectedPcode.isNotEmpty && a.pcode != _selectedPcode) return false;
      if (_levelFilter != 'all' && a.level != _levelFilter) return false;
      return true;
    }).toList();

    return RefreshIndicator(
      color: RokkhaColors.forest,
      onRefresh: state.refreshDailyData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          DateStepperBar(
            targetDate: state.targetDate,
            isBn: isBn,
            onChangeDate: state.setTargetDate,
          ),
          const SizedBox(height: 12),

          // Filters Row
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedPcode,
                  isExpanded: true,
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    labelText: isBn ? 'জেলা ফিল্টার' : 'Filter District',
                  ),
                  items: [
                    DropdownMenuItem(
                      value: '',
                      child: Text(isBn ? 'সব ৬৪ জেলা' : 'All 64 Districts'),
                    ),
                    ...state.districts.map((d) => DropdownMenuItem(
                          value: d.pcode,
                          child: Text(isBn ? d.nameBn : d.name),
                        )),
                  ],
                  onChanged: (v) => setState(() => _selectedPcode = v ?? ''),
                ),
              ),
              const SizedBox(width: 10),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(
                    value: 'all',
                    label: Text(isBn ? 'সব' : 'All'),
                  ),
                  ButtonSegment(
                    value: 'alert',
                    label: Text(isBn ? 'সতর্ক' : 'Alert'),
                  ),
                  ButtonSegment(
                    value: 'watch',
                    label: Text(isBn ? 'নজর' : 'Watch'),
                  ),
                ],
                selected: {_levelFilter},
                onSelectionChanged: (s) =>
                    setState(() => _levelFilter = s.first),
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (state.isLoadingForecast)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (state.forecastError != null)
            ErrorRetryBox(
              message: state.s.backendOffline,
              retryLabel: state.s.retry,
              onRetry: state.refreshDailyData,
            )
          else if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: RokkhaColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: RokkhaColors.border),
              ),
              child: Column(
                children: [
                  const Icon(Icons.check_circle_outline,
                      color: RokkhaColors.sage, size: 36),
                  const SizedBox(height: 10),
                  Text(
                    isBn
                        ? 'এই তারিখে কোনো জেলায় সতর্কতা জারি হয়নি।'
                        : 'No districts reached Watch or Alert level on this date.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: RokkhaColors.ink,
                    ),
                  ),
                ],
              ),
            )
          else
            ...filtered.map((alert) => _AlertCard(alert: alert, isBn: isBn)),
        ],
      ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.alert, required this.isBn});
  final AlertItem alert;
  final bool isBn;

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final name = state.geo.districtName(alert.pcode, alert.districtName, isBn);
    final aar = alert.assetsAtRisk;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        title: Row(
          children: [
            Expanded(
              child: Text(
                name,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: RokkhaColors.forest,
                ),
              ),
            ),
            RiskBadge(
              level: alert.level,
              probability: alert.probability,
              isBn: isBn,
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '${alert.division} · ${Formatters.formatDisplayDate(alert.targetDate, isBn)}',
            style: const TextStyle(fontSize: 12, color: RokkhaColors.muted),
          ),
        ),
        children: [
          Text(
            alert.message,
            style: const TextStyle(fontSize: 13, color: RokkhaColors.ink),
          ),
          if (aar != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: RokkhaColors.warmWhite,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: RokkhaColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isBn ? 'ঝুঁকিতে থাকা সম্পদ' : 'Assets at Risk',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: RokkhaColors.forest,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isBn
                        ? 'মোট স্থাপনা: ${Formatters.toBnNum(aar.total.assets)} · ১০-বছর ঝুঁকি: ${Formatters.toBnNum(aar.withModelledHazard10yr.assets)} · আনুমানিক মূল্য: ${Formatters.formatBdt(aar.total.replacementValueBdt, isBn)}'
                        : 'Total facilities: ${aar.total.assets} · 10-yr hazard: ${aar.withModelledHazard10yr.assets} · Est. value: ${Formatters.formatBdt(aar.total.replacementValueBdt, isBn)}',
                    style: const TextStyle(fontSize: 12, color: RokkhaColors.ink),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    DistrictDetailSheet.show(
                      context,
                      pcode: alert.pcode,
                      districtName: alert.districtName,
                      division: alert.division,
                    );
                  },
                  icon: const Icon(Icons.analytics_outlined, size: 17),
                  label: Text(isBn ? 'বিস্তারিত তথ্য' : 'District Details'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => state.openDistrictOnMap(alert.pcode),
                  icon: const Icon(Icons.map_outlined, size: 17),
                  label: Text(isBn ? 'মানচিত্রে দেখুন' : 'View on Map'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
