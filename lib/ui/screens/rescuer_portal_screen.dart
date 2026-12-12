import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../data/models/rescue_assignment.dart';
import '../../state/app_state.dart';

class RescuerPortalScreen extends StatefulWidget {
  const RescuerPortalScreen({super.key});

  @override
  State<RescuerPortalScreen> createState() => _RescuerPortalScreenState();
}

class _RescuerPortalScreenState extends State<RescuerPortalScreen> {
  RescueAssignment? _demoAssignment;

  void _startDemoMission(AppState state) {
    final user = state.currentUser;
    setState(() {
      _demoAssignment = RescueAssignment(
        id: 'demo_mission_1',
        reference: 'DEMO-402',
        status: 'assigned',
        teamId: user?.teamId ?? 'demo_team',
        teamName: user?.teamName ?? 'Rokkha Rapid Response Team',
        group: const RescueAssignmentGroup(
          id: 'demo_group_1',
          kind: 'sos',
          people: 6,
          priority: 'critical',
          needs: ['evacuation', 'boat', 'first_aid'],
          vulnerable: ['children', 'elderly'],
          lng: 91.3950,
          lat: 25.0658,
          label: 'Tahirpur Road, Sunamganj (Demo)',
        ),
        route: const RescueAssignmentRoute(
          coordinates: [
            [91.4105, 25.0720],
            [91.4040, 25.0695],
            [91.3985, 25.0672],
            [91.3950, 25.0658],
          ],
          distanceM: 2400,
          etaS: 540,
          source: 'demo',
          safety: 'unverified',
        ),
        note: 'Simulated flood rescue mission for demonstration.',
        assignedAt: DateTime.now(),
      );
    });
  }

  Future<void> _openDirections(double lat, double lng) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _confirmAccept(
    BuildContext context,
    AppState state,
    RescueAssignment assignment,
  ) async {
    try {
      await state.acceptRescueAssignment(assignment.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            state.isBn
                ? 'মিশন গ্রহণ করা হয়েছে! উদ্ধার স্থানে রওনা দিন।'
                : 'Mission accepted. Moderator panel updated.',
          ),
          backgroundColor: RokkhaColors.brand,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: RokkhaColors.dangerAccent,
        ),
      );
    }
  }

  Future<void> _showRejectDialog(
    BuildContext context,
    AppState state,
    RescueAssignment assignment,
  ) async {
    String reason = 'team_unavailable';
    final noteCtrl = TextEditingController();
    final reasons = const <(String, String)>[
      ('team_unavailable', 'Team unavailable'),
      ('cannot_reach', 'Cannot reach location'),
      ('lacks_equipment', 'Lacks required equipment'),
      ('unsafe_route', 'Unsafe / blocked route'),
      ('other', 'Other reason'),
    ];

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: RokkhaColors.surface,
          title: Text(state.isBn ? 'মিশন প্রত্যাখ্যান করুন' : 'Reject Assignment'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ref #${assignment.reference}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: RokkhaColors.muted,
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: reason,
                  decoration: const InputDecoration(labelText: 'Reason'),
                  items: reasons
                      .map((r) => DropdownMenuItem(
                            value: r.$1,
                            child: Text(r.$2),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setLocal(() => reason = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Optional note for moderator',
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
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: RokkhaColors.dangerAccent,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Reject'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await state.rejectRescueAssignment(
        assignment.id,
        reason: reason,
        note: noteCtrl.text,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Assignment rejected. Moderator notified.')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: RokkhaColors.dangerAccent,
        ),
      );
    }
  }

  Future<void> _showCompleteDialog(
    BuildContext context,
    AppState state,
    RescueAssignment assignment,
  ) async {
    int peopleHelped = assignment.group.people;
    final noteCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: RokkhaColors.surface,
          title: Text(
            state.isBn ? 'উদ্ধার সম্পন্ন নিশ্চিত করুন' : 'Confirm Rescue Completed',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Confirm that victims in Ref #${assignment.reference} have been safely rescued.',
                style: const TextStyle(fontSize: 13, color: RokkhaColors.muted),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'People rescued:',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    onPressed: peopleHelped > 0
                        ? () => setLocal(() => peopleHelped--)
                        : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Text(
                    '$peopleHelped',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: RokkhaColors.forestDeep,
                    ),
                  ),
                  IconButton(
                    onPressed: () => setLocal(() => peopleHelped++),
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: noteCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Completion note (optional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: RokkhaColors.brand,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.check_circle_outline, size: 18),
              label: const Text('Mark Rescued'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await state.completeRescueAssignment(
        assignment.id,
        peopleHelped: peopleHelped,
        note: noteCtrl.text,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Rescue completed! Status updated to RESCUED.'),
          backgroundColor: RokkhaColors.brand,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: RokkhaColors.dangerAccent,
        ),
      );
    }
  }

  void _openNotificationsSheet(BuildContext context, AppState state) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: RokkhaColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.notifications_active_outlined,
                      color: RokkhaColors.forestDeep),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Mission Notifications',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: RokkhaColors.forestDeep,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const Divider(),
              if (state.rescueNotifications.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      'No rescue notifications yet.',
                      style: TextStyle(color: RokkhaColors.muted),
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: state.rescueNotifications.length,
                    separatorBuilder: (context, index) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final n = state.rescueNotifications[i];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: n.read
                              ? RokkhaColors.page
                              : RokkhaColors.brandSoft,
                          child: Icon(
                            n.event == 'assigned'
                                ? Icons.assignment_late_outlined
                                : Icons.info_outline,
                            color: n.read
                                ? RokkhaColors.muted
                                : RokkhaColors.brand,
                          ),
                        ),
                        title: Text(
                          n.title,
                          style: TextStyle(
                            fontWeight:
                                n.read ? FontWeight.w600 : FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                        subtitle: Text(
                          n.body,
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: n.read
                            ? null
                            : TextButton(
                                onPressed: () =>
                                    state.markRescueNotificationRead(n.id),
                                child: const Text('Read'),
                              ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final user = state.currentUser;
    final isBn = state.isBn;

    if (user == null || !user.isRescuer) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            isBn
                ? 'উদ্ধারকর্মী অ্যাকাউন্ট দিয়ে সাইন ইন করুন।'
                : 'Sign in with a Rescue Team account to access missions.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: RokkhaColors.muted),
          ),
        ),
      );
    }

    if (!user.isActiveRescuer) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: RokkhaColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: RokkhaColors.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.hourglass_top_rounded,
                    size: 46, color: RokkhaColors.amber),
                const SizedBox(height: 12),
                Text(
                  isBn
                      ? 'মডারেটর অনুমোদনের অপেক্ষায়'
                      : 'Waiting for Moderator Approval',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: RokkhaColors.forestDeep,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isBn
                      ? 'আপনার উদ্ধারকর্মী অ্যাকাউন্টটি ওয়েব প্যানেল থেকে মডারেটর অনুমোদন ও দল নির্ধারণ করলে মিশন দেখতে পারবেন।'
                      : 'A moderator on the Rokkha web panel needs to approve your rescuer account and assign you to a team before you receive missions.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: RokkhaColors.muted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final activeList = state.rescueAssignments.where((a) => a.isActive).toList();
    final demoActive = _demoAssignment != null && _demoAssignment!.isActive;
    final hasAnyActive = activeList.isNotEmpty || demoActive;
    final firstActive =
        activeList.isNotEmpty ? activeList.first : _demoAssignment;
    final recentList =
        state.rescueAssignments.where((a) => !a.isActive).toList();
    final unreadCount =
        state.rescueNotifications.where((n) => !n.read).length;
    final isDemoAccount = user.email == 'rescue-team@ops.rokkha.app';

    return RefreshIndicator(
      onRefresh: () => state.refreshRescuerData(notifyNew: false),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
        children: [
          // Team Header Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: RokkhaColors.forestDeep,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(28),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.health_and_safety_outlined,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              user.teamName ?? 'Rescue Team',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (isDemoAccount) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0x33FFD580),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: const Color(0xFFFFD580),
                                  width: 0.8,
                                ),
                              ),
                              child: const Text(
                                'DEMO',
                                style: TextStyle(
                                  color: Color(0xFFFFD580),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hasAnyActive
                            ? (firstActive!.isAccepted
                                ? 'ON MISSION • ACCEPTED'
                                : 'NEW ASSIGNMENT PENDING')
                            : 'STANDBY • AVAILABLE',
                        style: TextStyle(
                          color: hasAnyActive
                              ? const Color(0xFFFFD580)
                              : const Color(0xFF9DE2C4),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                Stack(
                  children: [
                    IconButton(
                      onPressed: () => _openNotificationsSheet(context, state),
                      icon: const Icon(
                        Icons.notifications_outlined,
                        color: Colors.white,
                      ),
                    ),
                    if (unreadCount > 0)
                      Positioned(
                        right: 6,
                        top: 6,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: RokkhaColors.dangerAccent,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '$unreadCount',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          if (state.rescuerError != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: RokkhaColors.dangerSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: RokkhaColors.dangerAccent),
              ),
              child: Text(
                state.rescuerError!,
                style: const TextStyle(
                  color: RokkhaColors.dangerAccent,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],

          const SizedBox(height: 16),

          if (state.isRescuerLoading && state.rescueAssignments.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: CircularProgressIndicator(color: RokkhaColors.brand),
              ),
            )
          else if (!hasAnyActive)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: RokkhaColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: RokkhaColors.border),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.verified_user_outlined,
                    size: 40,
                    color: RokkhaColors.brand,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isBn
                        ? 'বর্তমানে কোনো সক্রিয় অ্যাসাইনমেন্ট নেই'
                        : 'No Active Mission Assigned',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: RokkhaColors.forestDeep,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isBn
                        ? 'ওয়েব প্যানেল থেকে মডারেটর মিশন পাঠালে এখানে স্বয়ংক্রিয়ভাবে দেখাবে।'
                        : 'When a moderator assigns your team from the Rokkha web panel, it appears here automatically.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: RokkhaColors.muted,
                    ),
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: () => _startDemoMission(state),
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: Text(
                      isBn ? 'ডেমো মিশন দেখুন' : 'Load Demo Mission',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            )
          else if (activeList.isEmpty && demoActive) ...[
            _ActiveMissionCard(
              assignment: _demoAssignment!,
              busy: false,
              onAccept: () {
                setState(() {
                  _demoAssignment = RescueAssignment(
                    id: _demoAssignment!.id,
                    reference: _demoAssignment!.reference,
                    status: 'accepted',
                    teamId: _demoAssignment!.teamId,
                    teamName: _demoAssignment!.teamName,
                    group: _demoAssignment!.group,
                    route: _demoAssignment!.route,
                    note: _demoAssignment!.note,
                    assignedAt: _demoAssignment!.assignedAt,
                    acceptedAt: DateTime.now(),
                  );
                });
              },
              onReject: () {
                setState(() => _demoAssignment = null);
              },
              onComplete: () {
                setState(() => _demoAssignment = null);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Demo rescue completed!'),
                    backgroundColor: RokkhaColors.brand,
                  ),
                );
              },
              onOpenDirections: (lat, lng) => _openDirections(lat, lng),
            ),
            const SizedBox(height: 14),
          ] else
            for (final assignment in activeList) ...[
              _ActiveMissionCard(
                assignment: assignment,
                busy: state.isRescuerBusy,
                onAccept: () => _confirmAccept(context, state, assignment),
                onReject: () => _showRejectDialog(context, state, assignment),
                onComplete: () =>
                    _showCompleteDialog(context, state, assignment),
                onOpenDirections: (lat, lng) => _openDirections(lat, lng),
              ),
              const SizedBox(height: 14),
            ],

          if (recentList.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              isBn ? 'সাম্প্রতিক মিশন (২৪ ঘণ্টা)' : 'Recent Missions (Last 24h)',
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: RokkhaColors.forestDeep,
              ),
            ),
            const SizedBox(height: 8),
            for (final item in recentList) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: RokkhaColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: RokkhaColors.border),
                ),
                child: Row(
                  children: [
                    Icon(
                      item.status == 'rescued'
                          ? Icons.check_circle_rounded
                          : Icons.cancel_outlined,
                      color: item.status == 'rescued'
                          ? RokkhaColors.brand
                          : RokkhaColors.muted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ref #${item.reference} • ${item.group.label ?? 'Victim Group'}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            '${item.group.people} people • ${item.status.toUpperCase()}'
                            '${item.closedAt != null ? ' • ${DateFormat('HH:mm').format(item.closedAt!.toLocal())}' : ''}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: RokkhaColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _ActiveMissionCard extends StatelessWidget {
  const _ActiveMissionCard({
    required this.assignment,
    required this.busy,
    required this.onAccept,
    required this.onReject,
    required this.onComplete,
    required this.onOpenDirections,
  });

  final RescueAssignment assignment;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onReject;
  final VoidCallback onComplete;
  final void Function(double lat, double lng) onOpenDirections;

  @override
  Widget build(BuildContext context) {
    final g = assignment.group;
    final route = assignment.route;
    final lat = g.lat;
    final lng = g.lng;
    final routePoints = route?.coordinates
            .map((pt) => LatLng(pt[1], pt[0]))
            .toList() ??
        const <LatLng>[];
    final distKm = route?.distanceM != null
        ? (route!.distanceM! / 1000).toStringAsFixed(1)
        : null;
    final etaMin =
        route?.etaS != null ? (route!.etaS! / 60).round() : null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: RokkhaColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: assignment.isAccepted
              ? RokkhaColors.brand
              : RokkhaColors.amber,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: assignment.isAccepted
                      ? RokkhaColors.brandSoft
                      : const Color(0xFFFFF3DC),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  assignment.status.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: assignment.isAccepted
                        ? RokkhaColors.brandStrong
                        : const Color(0xFF9A6400),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: RokkhaColors.dangerSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${g.priority.toUpperCase()} PRIORITY',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: RokkhaColors.dangerAccent,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '#${assignment.reference}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: RokkhaColors.muted,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            g.label ?? 'Victim Group (${g.people} people)',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: RokkhaColors.forestDeep,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Chip(
                avatar: const Icon(Icons.groups_outlined, size: 16),
                label: Text('${g.people} people'),
                visualDensity: VisualDensity.compact,
              ),
              if (distKm != null)
                Chip(
                  avatar: const Icon(Icons.route_outlined, size: 16),
                  label: Text('$distKm km${etaMin != null ? ' • ~$etaMin min' : ''}'),
                  visualDensity: VisualDensity.compact,
                ),
              Chip(
                avatar: const Icon(Icons.warning_amber_rounded, size: 16),
                label: Text(
                  route?.safety == 'verified'
                      ? 'Verified route'
                      : 'Unverified route',
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          if (g.needs.isNotEmpty || g.vulnerable.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              [
                if (g.needs.isNotEmpty) 'Needs: ${g.needs.join(', ')}',
                if (g.vulnerable.isNotEmpty)
                  'Vulnerable: ${g.vulnerable.join(', ')}',
              ].join(' • '),
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: RokkhaColors.ink,
              ),
            ),
          ],
          if (assignment.note != null && assignment.note!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: RokkhaColors.page,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Moderator Note: ${assignment.note!}',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: RokkhaColors.forestDeep,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (lat != null && lng != null) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 185,
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: LatLng(lat, lng),
                    initialZoom: 13.5,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://mt1.google.com/vt/lyrs=m&hl=en&x={x}&y={y}&z={z}',
                      userAgentPackageName: 'com.rokkha.rokkha_mobile',
                    ),
                    if (routePoints.length >= 2)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: routePoints,
                            color: RokkhaColors.brand,
                            strokeWidth: 4.5,
                          ),
                        ],
                      ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: LatLng(lat, lng),
                          width: 40,
                          height: 40,
                          child: const Icon(
                            Icons.location_on_rounded,
                            color: RokkhaColors.dangerAccent,
                            size: 36,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => onOpenDirections(lat, lng),
                icon: const Icon(Icons.directions_outlined, size: 18),
                label: const Text('Open Turn-by-Turn Directions'),
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (assignment.isAssigned)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: busy ? null : onReject,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: RokkhaColors.dangerAccent,
                      side: const BorderSide(color: RokkhaColors.dangerAccent),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text(
                      'Reject',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: busy ? null : onAccept,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: RokkhaColors.brand,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text(
                      'Accept Mission',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            )
          else if (assignment.isAccepted)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: busy ? null : onComplete,
                style: ElevatedButton.styleFrom(
                  backgroundColor: RokkhaColors.forestDeep,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                icon: const Icon(Icons.verified_rounded, size: 19),
                label: const Text(
                  'Confirm Rescue Completed (Mark Rescued)',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
