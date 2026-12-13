import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/rokkha_theme.dart';
import '../models/field_report.dart';
import '../services/rescuer_demo_controller.dart';
import 'create_field_report_screen.dart';

class RescuerReportsScreen extends StatelessWidget {
  const RescuerReportsScreen({super.key});

  Future<void> _openCreateForm(
    BuildContext context,
    ReportCategory category,
  ) async {
    final demo = context.read<RescuerDemoController>();
    final created = await Navigator.of(context).push<FieldReport>(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: demo,
          child: CreateFieldReportScreen(initialCategory: category),
        ),
      ),
    );
    if (created != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            created.status == ReportStatus.pendingSync
                ? '${created.id} queued as PENDING_SYNC'
                : '${created.id} submitted for review',
          ),
          backgroundColor: const Color(0xFF263B32),
        ),
      );
    }
  }

  void _openReportDetail(
    BuildContext context,
    RescuerDemoController demo,
    FieldReport report,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFFFAFAF7),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    report.id,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF263B32),
                    ),
                  ),
                  const Spacer(),
                  _StatusChip(status: report.status),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                report.category.label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF263B32),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${report.location} • Severity: ${report.severity.label}',
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFF78958A),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                report.description,
                style: const TextStyle(fontSize: 13.5, color: Color(0xFF263B32)),
              ),
              const SizedBox(height: 10),
              Text(
                'Submitted: ${DateFormat('MMM d, HH:mm').format(report.createdAt.toLocal())}'
                '${report.simulatedPhotoName != null ? ' • Photo: ${report.simulatedPhotoName}' : ''}',
                style: const TextStyle(fontSize: 12, color: Color(0xFF78958A)),
              ),
              const SizedBox(height: 14),
              const Text(
                'Simulate Verification Status (Demo):',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF78958A),
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  ActionChip(
                    label: const Text('Under Review'),
                    onPressed: () {
                      demo.updateReportStatus(
                          report.id, ReportStatus.underReview);
                      Navigator.pop(ctx);
                    },
                  ),
                  ActionChip(
                    label: const Text('Verified'),
                    onPressed: () {
                      demo.updateReportStatus(report.id, ReportStatus.verified);
                      Navigator.pop(ctx);
                    },
                  ),
                  ActionChip(
                    label: const Text('Rejected'),
                    onPressed: () {
                      demo.updateReportStatus(report.id, ReportStatus.rejected);
                      Navigator.pop(ctx);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconForCategory(ReportCategory c) => switch (c) {
        ReportCategory.floodedRoad => Icons.water_rounded,
        ReportCategory.blockedRoad => Icons.block_rounded,
        ReportCategory.newVictimGroup => Icons.groups_rounded,
        ReportCategory.dangerousCurrent => Icons.waves_rounded,
        ReportCategory.medicalEmergency => Icons.medical_services_outlined,
        ReportCategory.damagedInfrastructure => Icons.foundation_rounded,
        ReportCategory.otherHazard => Icons.warning_amber_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final demo = context.watch<RescuerDemoController>();
    final reports = demo.reports;
    final pendingSync =
        reports.where((r) => r.status == ReportStatus.pendingSync).toList();
    final pendingCount = reports
        .where((r) =>
            r.status == ReportStatus.submitted ||
            r.status == ReportStatus.underReview ||
            r.status == ReportStatus.pendingSync)
        .length;
    final verifiedCount =
        reports.where((r) => r.status == ReportStatus.verified).length;
    final rejectedCount =
        reports.where((r) => r.status == ReportStatus.rejected).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 108),
      children: [
        // A. Reports Dashboard
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 2.5,
          children: [
            _CounterBox(label: 'Total Reports', value: '${reports.length}'),
            _CounterBox(
              label: 'Pending',
              value: '$pendingCount',
              color: const Color(0xFFC69A50),
            ),
            _CounterBox(
              label: 'Verified',
              value: '$verifiedCount',
              color: const Color(0xFF27966B),
            ),
            _CounterBox(
              label: 'Rejected',
              value: '$rejectedCount',
              color: RokkhaColors.dangerAccent,
            ),
          ],
        ),

        if (pendingSync.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3DC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFC69A50)),
            ),
            child: Row(
              children: [
                const Icon(Icons.sync_problem_outlined,
                    color: Color(0xFF9A6400)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${pendingSync.length} report(s) queued as PENDING_SYNC',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                      color: Color(0xFF9A6400),
                    ),
                  ),
                ),
                if (!demo.isOffline)
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF263B32),
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: demo.syncPendingReports,
                    child: const Text('Sync Now'),
                  ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 16),

        // B. Quick Report Categories (7 categories)
        const Text(
          'Quick Field Report',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: Color(0xFF263B32),
          ),
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: ReportCategory.values.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.35,
          ),
          itemBuilder: (ctx, i) {
            final cat = ReportCategory.values[i];
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _openCreateForm(context, cat),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFAFAF7),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFEDEBE2), width: 1.3),
                ),
                child: Row(
                  children: [
                    Icon(_iconForCategory(cat),
                        size: 20, color: const Color(0xFF263B32)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        cat.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF263B32),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),

        const SizedBox(height: 18),

        // E. Submitted Reports List
        const Text(
          'Submitted Reports',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: Color(0xFF263B32),
          ),
        ),
        const SizedBox(height: 8),
        for (final r in reports)
          GestureDetector(
            onTap: () => _openReportDetail(context, demo, r),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFAFAF7),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFEDEBE2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '${r.id} • ${r.category.label}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          color: Color(0xFF263B32),
                        ),
                      ),
                      const Spacer(),
                      _StatusChip(status: r.status),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${r.location} • ${r.severity.label}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF56645D),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _CounterBox extends StatelessWidget {
  const _CounterBox({
    required this.label,
    required this.value,
    this.color = const Color(0xFF263B32),
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAF7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFEDEBE2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: Color(0xFF78958A),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final ReportStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      ReportStatus.verified => (const Color(0xFFE6F4ED), const Color(0xFF27966B)),
      ReportStatus.rejected => (RokkhaColors.dangerSoft, RokkhaColors.dangerAccent),
      ReportStatus.pendingSync => (const Color(0xFFFFF3DC), const Color(0xFF9A6400)),
      _ => (const Color(0xFFEDEBE2), const Color(0xFF263B32)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }
}
