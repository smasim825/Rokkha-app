import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/rokkha_theme.dart';
import '../../../state/app_state.dart';
import '../services/rescuer_demo_controller.dart';

class RescuerTopBar extends StatelessWidget implements PreferredSizeWidget {
  const RescuerTopBar({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(60);

  void _openProfileSheet(BuildContext context) {
    final appState = context.read<AppState>();
    final demo = context.read<RescuerDemoController>();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFFFAFAF7),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: appState),
          ChangeNotifierProvider.value(value: demo),
        ],
        child: const _RescuerProfileSheet(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final demo = context.watch<RescuerDemoController>();
    return AppBar(
      toolbarHeight: 60,
      backgroundColor: const Color(0xFFFAFAF7),
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 14,
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(
          height: 1,
          thickness: 1,
          color: Color(0xFF263B32),
        ),
      ),
      title: Image.asset(
        'assets/images/logo.png',
        height: 34,
        fit: BoxFit.contain,
      ),
      actions: [
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: demo.isOffline
                  ? const Color(0xFFFDECEC)
                  : const Color(0xFFEDEBE2),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: demo.isOffline
                    ? RokkhaColors.dangerAccent
                    : const Color(0xFFC69A50),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  demo.isOffline ? Icons.cloud_off_rounded : Icons.science_outlined,
                  size: 13,
                  color: demo.isOffline
                      ? RokkhaColors.dangerAccent
                      : const Color(0xFF263B32),
                ),
                const SizedBox(width: 4),
                Text(
                  demo.isOffline ? 'OFFLINE' : 'DEMO',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: demo.isOffline
                        ? RokkhaColors.dangerAccent
                        : const Color(0xFF263B32),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Center(
          child: InkWell(
            onTap: () => _openProfileSheet(context),
            customBorder: const CircleBorder(),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFFEDEBE2),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF78958A)),
              ),
              child: const Icon(
                Icons.person_outline_rounded,
                size: 21,
                color: Color(0xFF263B32),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
      ],
    );
  }
}

class _RescuerProfileSheet extends StatelessWidget {
  const _RescuerProfileSheet();

  void _showSimpleDialog(BuildContext context, String title, String body) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFFAFAF7),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: Color(0xFF263B32),
          ),
        ),
        content: Text(body, style: const TextStyle(fontSize: 13.5)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final demo = context.watch<RescuerDemoController>();
    final user = appState.currentUser;
    final team = demo.team;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFD5D2C7),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const CircleAvatar(
                  radius: 25,
                  backgroundColor: Color(0xFF263B32),
                  child: Icon(
                    Icons.health_and_safety_outlined,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.name ?? team.leaderName,
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF263B32),
                        ),
                      ),
                      Text(
                        '${team.teamName} • ${team.teamId}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF78958A),
                        ),
                      ),
                      Text(
                        'Field Responder • ${demo.isOffline ? 'Offline' : 'Online'}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: demo.isOffline
                              ? RokkhaColors.dangerAccent
                              : RokkhaColors.brand,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFFEDEBE2),
                borderRadius: BorderRadius.circular(14),
              ),
              child: SwitchListTile(
                dense: true,
                secondary: Icon(
                  demo.isOffline ? Icons.cloud_off : Icons.cloud_done_outlined,
                  color: const Color(0xFF263B32),
                ),
                title: const Text(
                  'Simulate Offline Mode',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
                subtitle: Text(
                  demo.isOffline
                      ? 'New reports queue as PENDING_SYNC'
                      : 'Online sync simulation active',
                  style: const TextStyle(fontSize: 11.5),
                ),
                value: demo.isOffline,
                activeThumbColor: const Color(0xFF263B32),
                onChanged: (_) => demo.toggleOfflineMode(),
              ),
            ),
            const SizedBox(height: 10),
            ListTile(
              dense: true,
              leading: const Icon(Icons.badge_outlined, color: Color(0xFF263B32)),
              title: const Text('My Profile & Team Info'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.pop(context);
                demo.setTabIndex(3);
              },
            ),
            ListTile(
              dense: true,
              leading: const Icon(Icons.notifications_outlined,
                  color: Color(0xFF263B32)),
              title: const Text('Notification Preferences'),
              trailing: Switch(
                value: appState.notifRescueUpdates,
                activeThumbColor: const Color(0xFF263B32),
                onChanged: (v) =>
                    appState.updateNotificationPref('rescue', v),
              ),
            ),
            ListTile(
              dense: true,
              leading: const Icon(Icons.language, color: Color(0xFF263B32)),
              title: const Text('Language'),
              trailing: TextButton(
                onPressed: appState.toggleLanguage,
                child: Text(
                  appState.isBn ? 'বাংলা → EN' : 'EN → বাংলা',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF263B32),
                  ),
                ),
              ),
            ),
            ListTile(
              dense: true,
              leading:
                  const Icon(Icons.settings_outlined, color: Color(0xFF263B32)),
              title: const Text('Settings'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showSimpleDialog(
                context,
                'Rescuer App Settings',
                'GPS Simulation: ${demo.gpsSimulationEnabled ? "ON" : "OFF"}\n'
                    'Offline Mode: ${demo.isOffline ? "OFFLINE" : "ONLINE"}\n'
                    'Active Team: ${team.teamName} (${team.teamId})',
              ),
            ),
            ListTile(
              dense: true,
              leading: const Icon(Icons.help_outline, color: Color(0xFF263B32)),
              title: const Text('Help & Support'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showSimpleDialog(
                context,
                'Rokkha Field Support',
                'Emergency Dispatch: 999\nDisaster Warning IVR: 1090\n\n'
                    'This MVP runs in Hybrid Demo Mode with simulated missions, '
                    'GPS tracking, and offline report queuing.',
              ),
            ),
            const Divider(),
            ListTile(
              dense: true,
              leading: const Icon(Icons.logout_rounded,
                  color: RokkhaColors.dangerAccent),
              title: const Text(
                'Logout',
                style: TextStyle(
                  color: RokkhaColors.dangerAccent,
                  fontWeight: FontWeight.w800,
                ),
              ),
              onTap: () async {
                Navigator.pop(context);
                await appState.logout();
              },
            ),
          ],
        ),
      ),
    );
  }
}
