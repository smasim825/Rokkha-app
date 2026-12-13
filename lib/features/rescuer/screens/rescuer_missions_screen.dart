import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/rokkha_theme.dart';
import '../../../data/models/emergency_request.dart';
import '../../../data/models/rescue_assignment.dart';
import '../../../state/app_state.dart';
import '../models/rescue_mission.dart';
import '../models/rescue_team.dart';
import '../services/rescuer_demo_controller.dart';

class RescuerMissionsScreen extends StatelessWidget {
  const RescuerMissionsScreen({super.key});

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Future<void> _showRejectDialog(
    BuildContext context,
    RescuerDemoController demo,
    DemoMission mission,
  ) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFFAFAF7),
        title: Text('Reject ${mission.missionId}?'),
        content: TextField(
          controller: ctrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Reason (e.g., team unavailable, blocked route)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: RokkhaColors.dangerAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reject Mission'),
          ),
        ],
      ),
    );
    if (ok == true) {
      demo.rejectMission(mission.missionId, reason: ctrl.text.trim());
    }
  }

  Future<void> _showCompleteDialog(
    BuildContext context,
    RescuerDemoController demo,
    DemoMission mission,
  ) async {
    int rescued = mission.victimCount;
    int stillNeeds = 0;
    final noteCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: const Color(0xFFFAFAF7),
          title: Text('Confirm Rescue — ${mission.missionId}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  mission.locationName,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF78958A),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'People rescued:',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      onPressed:
                          rescued > 0 ? () => setLocal(() => rescued--) : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Text(
                      '$rescued',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    IconButton(
                      onPressed: () => setLocal(() => rescued++),
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Still needing help:',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      onPressed: stillNeeds > 0
                          ? () => setLocal(() => stillNeeds--)
                          : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Text(
                      '$stillNeeds',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    IconButton(
                      onPressed: () => setLocal(() => stillNeeds++),
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: noteCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Additional notes (optional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF263B32),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.check_circle_outline, size: 18),
              label: const Text('Confirm Completion'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      demo.completeMission(
        mission.missionId,
        rescuedCount: rescued,
        stillNeedsHelp: stillNeeds,
        note: noteCtrl.text,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final demo = context.watch<RescuerDemoController>();
    final team = demo.team;
    final active = demo.activeMission;
    final liveActive =
        appState.rescueAssignments.where((a) => a.isActive).toList();
    final activeCount = (active != null && active.status.isActive ? 1 : 0) +
        liveActive.length;

    if (demo.statusMessage != null) {
      final msg = demo.statusMessage!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        demo.clearStatusMessage();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg)),
          );
        }
      });
    }

    return RefreshIndicator(
      onRefresh: () => appState.refreshRescuerData(notifyNew: false),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 108),
        children: [
          // A. Header Card with subtle grid pattern
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF1D4132), Color(0xFF153126)],
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '${_greeting()},',
                            style: const TextStyle(
                              color: Color(0xFFD9E3DD),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: demo.isOffline
                                  ? const Color(0x33E5484D)
                                  : const Color(0x3327966B),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: demo.isOffline
                                    ? const Color(0xFFFF8A8A)
                                    : const Color(0xFF52C798),
                                width: 0.9,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.circle,
                                  size: 7,
                                  color: demo.isOffline
                                      ? const Color(0xFFFF8A8A)
                                      : const Color(0xFF7CE8B5),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  demo.isOffline ? 'Offline' : 'Online',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        team.teamName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF9F7527),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Readiness: ${team.status.label}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withAlpha(28),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              team.teamId,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Shift: 08:00 - 20:00  •  Area: Sector 4  •  Base HQ',
                        style: TextStyle(
                          color: Color(0xFFB9CBC2),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(painter: _GridOverlayPainter()),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // B. Team Status Overview (4 compact cards)
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.9,
            children: [
              _StatMiniCard(
                label: 'Total Rescuers',
                value: '${team.totalRescuers}',
                subtitle: '4 Active • 2 On-call',
                icon: Icons.groups_outlined,
              ),
              _StatMiniCard(
                label: 'Available',
                value: '${team.availableRescuers}',
                icon: Icons.person_outline,
                accentColor: const Color(0xFF263B32),
                showGreenDot: true,
              ),
              _StatMiniCard(
                label: 'Active Missions',
                value: '$activeCount',
                icon: Icons.assignment_outlined,
                accentColor: const Color(0xFFC69A50),
                progress: activeCount > 0 ? 0.35 : 0.0,
              ),
              _StatMiniCard(
                label: 'GPS Sharing',
                value: team.gpsSharingEnabled ? 'Active' : 'Paused',
                subtitle: team.gpsSharingEnabled ? 'Live Tracking' : 'Paused',
                subtitleColor: team.gpsSharingEnabled
                    ? const Color(0xFF27966B)
                    : const Color(0xFF78958A),
                icon: Icons.gps_fixed,
                accentColor: team.gpsSharingEnabled
                    ? const Color(0xFF27966B)
                    : const Color(0xFF78958A),
              ),
            ],
          ),

          // Live Centralized Emergency Requests (Next.js moderator-api)
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Assigned Emergency Requests',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF263B32),
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEDEBE2),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  appState.currentUser?.teamName ?? 'Rescue Team Alpha',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF263B32),
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Refresh assigned requests',
                onPressed: appState.isTeamRequestsLoading
                    ? null
                    : () => appState.fetchTeamEmergencyRequests(),
                icon: appState.isTeamRequestsLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (appState.teamEmergencyRequests.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFFAF2E4),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE5CEAA)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.assignment_late_outlined,
                    color: Color(0xFFC69A50),
                    size: 26,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'No assigned emergency requests for this team yet. Tap Refresh after the moderator assigns one.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF56645D),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: appState.isTeamRequestsLoading
                        ? null
                        : () => appState.fetchTeamEmergencyRequests(),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF263B32),
                      side: const BorderSide(color: Color(0xFFD5D2C7)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 15),
                    label: const Text(
                      'Refresh',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            for (final req in appState.teamEmergencyRequests)
              _CentralEmergencyRequestCard(
                request: req,
                busy: appState.isTeamRequestsLoading,
                onOpenMaps: () async {
                  final uri = Uri.parse(
                    'https://www.google.com/maps/search/?api=1&query=${req.location.latitude},${req.location.longitude}',
                  );
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                },
                onUpdateStatus: (nextStatus) async {
                  try {
                    await appState.updateTeamRequestStatus(req.id, nextStatus);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Updated status to $nextStatus'),
                          backgroundColor: const Color(0xFF263B32),
                        ),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Update failed: $e'),
                          backgroundColor: RokkhaColors.dangerAccent,
                        ),
                      );
                    }
                  }
                },
                onRelease: () async {
                  try {
                    await appState.releaseTeamRequest(req.id);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Request released back to moderator'),
                        ),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Release failed: $e'),
                          backgroundColor: RokkhaColors.dangerAccent,
                        ),
                      );
                    }
                  }
                },
              ),

          // Live Backend Assignments (if moderator assigned one on website)
          if (liveActive.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'Live Dispatch Assignment',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Color(0xFF263B32),
              ),
            ),
            const SizedBox(height: 8),
            for (final live in liveActive)
              _LiveAssignmentCard(
                assignment: live,
                busy: appState.isRescuerBusy,
                onAccept: () => appState.acceptRescueAssignment(live.id),
                onReject: () => appState.rejectRescueAssignment(
                  live.id,
                  reason: 'team_unavailable',
                ),
                onComplete: () => appState.completeRescueAssignment(
                  live.id,
                  peopleHelped: live.group.people,
                ),
              ),
          ],

          const SizedBox(height: 16),

          // C. Active Mission Card
          const Text(
            'Active Mission',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Color(0xFF263B32),
            ),
          ),
          const SizedBox(height: 8),
          if (active == null)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFFFAFAF7),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFEDEBE2), width: 1.4),
              ),
              child: const Row(
                children: [
                  Icon(Icons.verified_outlined,
                      color: Color(0xFF263B32), size: 30),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'No active demo mission right now. Accept an incoming assignment below to start.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Color(0xFF56645D),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            _ActiveDemoMissionCard(
              mission: active,
              onAccept: () => demo.acceptMission(active.missionId),
              onReject: () => _showRejectDialog(context, demo, active),
              onStartNavigation: () => demo.startNavigation(active.missionId),
              onMarkArrived: () => demo.markArrived(active.missionId),
              onComplete: () => _showCompleteDialog(context, demo, active),
            ),

          const SizedBox(height: 18),

          // F. Incoming Assignments
          Row(
            children: [
              const Text(
                'Incoming Assignments',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF263B32),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFEDEBE2),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${demo.incomingMissions.length}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF263B32),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (demo.incomingMissions.isEmpty)
            const Text(
              'No pending incoming requests.',
              style: TextStyle(fontSize: 13, color: Color(0xFF78958A)),
            )
          else
            for (final inc in demo.incomingMissions) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFAFAF7),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFEDEBE2), width: 1.3),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: inc.severity == 'Critical'
                                ? RokkhaColors.dangerSoft
                                : const Color(0xFFFFF3DC),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            inc.severity.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: inc.severity == 'Critical'
                                  ? RokkhaColors.dangerAccent
                                  : const Color(0xFF9A6400),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          inc.missionId,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            color: Color(0xFF78958A),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${inc.distanceKm} km',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                            color: Color(0xFF263B32),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      inc.locationName,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF263B32),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${inc.victimCount} victims (${inc.vulnerableCount} vulnerable) • ${inc.requiredCapabilities.join(', ')}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF56645D),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () =>
                                _showRejectDialog(context, demo, inc),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: RokkhaColors.dangerAccent,
                              side: const BorderSide(
                                color: RokkhaColors.dangerAccent,
                              ),
                            ),
                            child: const Text('Reject'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            onPressed: () => demo.acceptMission(inc.missionId),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF263B32),
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Accept Assignment'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],

          const SizedBox(height: 14),

          // G. Mission History
          const Text(
            'Mission History',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Color(0xFF263B32),
            ),
          ),
          const SizedBox(height: 8),
          for (final h in demo.historyMissions)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: const Color(0xFFFAFAF7),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFEDEBE2)),
              ),
              child: Row(
                children: [
                  Icon(
                    h.status == DemoMissionStatus.rescued
                        ? Icons.check_circle_rounded
                        : Icons.cancel_outlined,
                    color: h.status == DemoMissionStatus.rescued
                        ? const Color(0xFF27966B)
                        : const Color(0xFF78958A),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${h.missionId} • ${h.locationName}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: Color(0xFF263B32),
                          ),
                        ),
                        Text(
                          '${h.rescuedCount ?? h.victimCount} rescued • '
                          '${h.completedAt != null ? DateFormat('HH:mm').format(h.completedAt!.toLocal()) : 'Today'} • '
                          '${h.status.label}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF78958A),
                          ),
                        ),
                      ],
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

class _GridOverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withAlpha(14)
      ..strokeWidth = 0.6;
    const step = 18.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _StatMiniCard extends StatelessWidget {
  const _StatMiniCard({
    required this.label,
    required this.value,
    required this.icon,
    this.subtitle,
    this.subtitleColor = const Color(0xFF78958A),
    this.accentColor = const Color(0xFF263B32),
    this.showGreenDot = false,
    this.progress,
  });

  final String label;
  final String value;
  final IconData icon;
  final String? subtitle;
  final Color subtitleColor;
  final Color accentColor;
  final bool showGreenDot;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE7E4DA)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: accentColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: accentColor,
                  ),
                ),
              ),
              if (showGreenDot)
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Color(0xFF27966B),
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF56645D),
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: subtitleColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (progress != null) ...[
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 4,
                    backgroundColor: const Color(0xFFEDEBE2),
                    valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ActiveDemoMissionCard extends StatelessWidget {
  const _ActiveDemoMissionCard({
    required this.mission,
    required this.onAccept,
    required this.onReject,
    required this.onStartNavigation,
    required this.onMarkArrived,
    required this.onComplete,
  });

  final DemoMission mission;
  final VoidCallback onAccept;
  final VoidCallback onReject;
  final VoidCallback onStartNavigation;
  final VoidCallback onMarkArrived;
  final VoidCallback onComplete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE7E4DA)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1EFE8),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  mission.missionId,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF56645D),
                    fontSize: 11,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCF5E8),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  mission.status.label,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF27966B),
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFDE8E8),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${mission.severity.toUpperCase()} RISK',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: RokkhaColors.dangerAccent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.push_pin_rounded,
                size: 16,
                color: Color(0xFF27966B),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  mission.locationName,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF263B32),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${mission.victimCount} people • ${mission.vulnerableCount} vulnerable • '
            '${mission.distanceKm} km • ETA ${mission.etaMinutes} min',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF56645D),
            ),
          ),
          if (mission.notes != null && mission.notes!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFEDEBE2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                mission.notes!,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFF263B32),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          // Contextual single primary workflow action
          if (mission.status == DemoMissionStatus.assigned)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onReject,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: RokkhaColors.dangerAccent,
                      side: const BorderSide(color: RokkhaColors.dangerAccent),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('Reject'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: onAccept,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF263B32),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Accept Mission'),
                  ),
                ),
              ],
            )
          else if (mission.status == DemoMissionStatus.accepted)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onStartNavigation,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF263B32),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                icon: const Icon(Icons.navigation_outlined, size: 18),
                label: const Text(
                  'Start Navigation',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            )
          else if (mission.status == DemoMissionStatus.enRoute)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onMarkArrived,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFC69A50),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                icon: const Icon(Icons.pin_drop_outlined, size: 18),
                label: const Text(
                  'Mark Arrived',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            )
          else if (mission.status == DemoMissionStatus.onSite)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onComplete,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF27966B),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                icon: const Icon(Icons.verified_rounded, size: 18),
                label: const Text(
                  'Confirm Rescue Completed',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LiveAssignmentCard extends StatelessWidget {
  const _LiveAssignmentCard({
    required this.assignment,
    required this.busy,
    required this.onAccept,
    required this.onReject,
    required this.onComplete,
  });

  final RescueAssignment assignment;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onReject;
  final VoidCallback onComplete;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAF7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFC69A50), width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '#${assignment.reference} • ${assignment.status.toUpperCase()}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  color: Color(0xFF263B32),
                ),
              ),
              const Spacer(),
              Text(
                '${assignment.group.people} people',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: Color(0xFF78958A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            assignment.group.label ?? 'Live SOS Assignment',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14.5,
              color: Color(0xFF263B32),
            ),
          ),
          const SizedBox(height: 10),
          if (assignment.isAssigned)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: busy ? null : onReject,
                    child: const Text('Reject'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: busy ? null : onAccept,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF263B32),
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Accept Live Mission'),
                  ),
                ),
              ],
            )
          else if (assignment.isAccepted)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: busy ? null : onComplete,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF27966B),
                  foregroundColor: Colors.white,
                ),
                child: const Text('Mark Live Mission Rescued'),
              ),
            ),
        ],
      ),
    );
  }
}

class _CentralEmergencyRequestCard extends StatelessWidget {
  const _CentralEmergencyRequestCard({
    required this.request,
    required this.busy,
    required this.onOpenMaps,
    required this.onUpdateStatus,
    required this.onRelease,
  });

  final EmergencyRequestModel request;
  final bool busy;
  final VoidCallback onOpenMaps;
  final ValueChanged<String> onUpdateStatus;
  final VoidCallback onRelease;

  @override
  Widget build(BuildContext context) {
    final status = request.status.toLowerCase();
    final isAssigned = status == 'assigned';
    final isInProgress = status == 'in_progress';
    final isCompleted = status == 'completed';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAF7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isCompleted
              ? const Color(0xFF27966B)
              : isInProgress
                  ? const Color(0xFF2563EB)
                  : const Color(0xFFC69A50),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFEDEBE2),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  status.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF263B32),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'ID: ${request.id}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF78958A),
                  ),
                ),
              ),
              if (request.createdAt != null)
                Text(
                  DateFormat('HH:mm').format(request.createdAt!.toLocal()),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF78958A),
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            request.description,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: Color(0xFF263B32),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${request.location.address} (${request.location.latitude.toStringAsFixed(4)}, ${request.location.longitude.toStringAsFixed(4)})',
            style: const TextStyle(
              fontSize: 12.5,
              color: Color(0xFF56645D),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
              ),
              onPressed: onOpenMaps,
              icon: const Icon(Icons.directions_outlined, size: 17),
              label: const Text('Open in Google Maps'),
            ),
          ),
          if (!isCompleted) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                OutlinedButton(
                  onPressed: busy ? null : onRelease,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: RokkhaColors.dangerAccent,
                    side: const BorderSide(color: RokkhaColors.dangerAccent),
                  ),
                  child: const Text('Facing Issue'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: busy
                        ? null
                        : () => onUpdateStatus(
                              isAssigned ? 'in_progress' : 'completed',
                            ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isInProgress
                          ? const Color(0xFF27966B)
                          : const Color(0xFF263B32),
                      foregroundColor: Colors.white,
                    ),
                    child: Text(
                      isAssigned
                          ? 'Start Rescue (In Progress)'
                          : 'Complete Rescue',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
