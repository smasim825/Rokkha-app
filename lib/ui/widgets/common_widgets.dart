import 'package:flutter/material.dart';

import '../../core/config/api_config.dart';
import '../../core/constants/past_flood_events.dart';
import '../../core/theme/rokkha_theme.dart';
import '../../core/utils/formatters.dart';

class RiskBadge extends StatelessWidget {
  const RiskBadge({
    super.key,
    required this.level,
    required this.isBn,
    this.probability,
  });

  final String? level; // "alert" | "watch" | "none" | null
  final bool isBn;
  final double? probability;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, String label) = switch (level) {
      'alert' => (
          RokkhaColors.riskAlert,
          Colors.white,
          isBn ? 'সতর্কবার্তা' : 'Alert',
        ),
      'watch' => (
          RokkhaColors.riskWatch,
          RokkhaColors.forestDeep,
          isBn ? 'সতর্কাবস্থা' : 'Watch',
        ),
      'none' => (
          RokkhaColors.riskLow,
          RokkhaColors.forestDeep,
          isBn ? 'কম সম্ভাবনা' : 'Low chance',
        ),
      _ => (
          RokkhaColors.riskUnknown,
          RokkhaColors.forestDeep,
          isBn ? 'পূর্বাভাস নেই' : 'No forecast',
        ),
    };

    final probText = probability != null
        ? ' · ${Formatters.probability(probability, isBn)}'
        : '';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label$probText',
        style: TextStyle(
          color: fg,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class DateStepperBar extends StatelessWidget {
  const DateStepperBar({
    super.key,
    required this.targetDate,
    required this.isBn,
    required this.onChangeDate,
  });

  final String targetDate;
  final bool isBn;
  final ValueChanged<String> onChangeDate;

  Future<void> _pickDate(BuildContext context) async {
    final initial = DateTime.tryParse('${targetDate}T00:00:00') ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2016, 1, 1),
      lastDate: DateTime.now().add(const Duration(days: 14)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: RokkhaColors.forest,
              onPrimary: Colors.white,
              surface: RokkhaColors.surface,
              onSurface: RokkhaColors.ink,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      final iso =
          '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      onChangeDate(iso);
    }
  }

  void _showPastEvents(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: RokkhaColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        isBn
                            ? 'অতীতের বন্যার ঘটনা (২০১৬–২০২৪)'
                            : 'Historical Flood Events (2016–2024)',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: RokkhaColors.forest,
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
              const Divider(),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: pastFloodEvents.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final ev = pastFloodEvents[i];
                    final selected = targetDate == ev.targetDate;
                    return ListTile(
                      selected: selected,
                      selectedTileColor: RokkhaColors.brandSoft,
                      title: Text(
                        isBn ? ev.nameBn : ev.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: RokkhaColors.forest,
                        ),
                      ),
                      subtitle: Text(
                        '${isBn ? ev.labelBn : ev.label} · ${Formatters.numStr(ev.floodedAreaSqkm.round(), isBn)} km²',
                        style: const TextStyle(
                          fontSize: 12,
                          color: RokkhaColors.muted,
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right,
                          color: RokkhaColors.forest),
                      onTap: () {
                        Navigator.pop(ctx);
                        onChangeDate(ev.targetDate);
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
    final today = Formatters.dhakaToday();
    final isToday = targetDate == today;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: RokkhaColors.surface,
        border: Border.all(color: RokkhaColors.border),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D173D32),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.chevron_left, color: RokkhaColors.forest),
            tooltip: isBn ? 'আগের দিন' : 'Previous day',
            onPressed: () => onChangeDate(Formatters.addDays(targetDate, -1)),
          ),
          Expanded(
            child: InkWell(
              onTap: () => _pickDate(context),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.calendar_today_outlined,
                        size: 15, color: RokkhaColors.forest),
                    const SizedBox(width: 6),
                    Text(
                      Formatters.formatDisplayDate(targetDate, isBn),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: RokkhaColors.forest,
                      ),
                    ),
                    if (isToday) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: RokkhaColors.brandSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          isBn ? 'আজ' : 'Today',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: RokkhaColors.forestDeep,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.chevron_right, color: RokkhaColors.forest),
            tooltip: isBn ? 'পরের দিন' : 'Next day',
            onPressed: () => onChangeDate(Formatters.addDays(targetDate, 1)),
          ),
          const SizedBox(width: 4),
          TextButton.icon(
            style: TextButton.styleFrom(
              backgroundColor: RokkhaColors.brandSoft,
              foregroundColor: RokkhaColors.forestDeep,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: Size.zero,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () => _showPastEvents(context),
            icon: const Icon(Icons.history, size: 15),
            label: Text(
              isBn ? 'অতীত' : 'Events',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class ErrorRetryBox extends StatelessWidget {
  const ErrorRetryBox({
    super.key,
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: RokkhaColors.dangerSoft,
        border: Border.all(color: RokkhaColors.dangerAccent.withAlpha(80)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off, color: RokkhaColors.danger, size: 32),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: RokkhaColors.ink,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 18),
            label: Text(retryLabel),
          ),
        ],
      ),
    );
  }
}

class AttributionCard extends StatelessWidget {
  const AttributionCard({super.key, required this.isBn});
  final bool isBn;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: RokkhaColors.limestone,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: RokkhaColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isBn ? 'তথ্যসূত্র ও কৃতজ্ঞতা' : 'Data Sources & Attribution',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13,
              color: RokkhaColors.forest,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            ApiConfig.attributions.join(' · '),
            style: const TextStyle(
              fontSize: 12,
              color: RokkhaColors.muted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isBn
                ? 'সরকারি সতর্কবার্তা নয় (ffwc.gov.bd)। অনুপস্থিত তথ্যকে কখনো নিরাপদ হিসেবে ধরা হয় না।'
                : 'Not an official government warning (ffwc.gov.bd). Missing data is never treated as safe.',
            style: const TextStyle(
              fontSize: 11,
              color: RokkhaColors.muted,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}
