import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/rokkha_theme.dart';
import '../../../state/app_state.dart';
import '../../../ui/navigation/animated_bottom_nav.dart';
import '../models/field_report.dart';
import '../services/rescuer_demo_controller.dart';
import '../widgets/rescuer_top_bar.dart';
import 'rescuer_missions_screen.dart';
import 'rescuer_operations_map_screen.dart';
import 'rescuer_reports_screen.dart';
import 'rescuer_team_screen.dart';

class RescuerShell extends StatelessWidget {
  const RescuerShell({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<RescuerDemoController>(
      create: (_) => RescuerDemoController(),
      child: const _RescuerShellBody(),
    );
  }
}

class _RescuerShellBody extends StatelessWidget {
  const _RescuerShellBody();

  Future<void> _onManualRefresh(BuildContext context, AppState appState) async {
    await appState.fetchTeamEmergencyRequests();
    if (!context.mounted) return;
    final err = appState.teamRequestsError;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          err != null
              ? (appState.isBn
                  ? 'এখনো কোনো নতুন অ্যাসাইনমেন্ট নেই'
                  : 'Up to date — no new assignments')
              : appState.isBn
                  ? 'তালিকা রিফ্রেশ করা হয়েছে'
                  : 'Assigned requests refreshed',
        ),
        backgroundColor: RokkhaColors.forestDeep,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final isBn = appState.isBn;
    final demo = context.watch<RescuerDemoController>();
    final pendingSync = demo.reports
        .where((r) => r.status == ReportStatus.pendingSync)
        .length;

    const screens = <Widget>[
      RescuerMissionsScreen(),
      RescuerOperationsMapScreen(),
      RescuerReportsScreen(),
      RescuerTeamScreen(),
    ];

    final idx = demo.tabIndex.clamp(0, screens.length - 1);

    return Scaffold(
      extendBody: true,
      backgroundColor: const Color(0xFFFAFAF7),
      appBar: const RescuerTopBar(),
      body: IndexedStack(
        index: idx,
        children: screens,
      ),
      bottomNavigationBar: RokkhaAnimatedBottomNav(
        selectedIndex: idx,
        onSelect: demo.setTabIndex,
        sosLabel: isBn ? 'রিফ্রেশ' : 'Refresh',
        onSosTap: () {
          if (!appState.isTeamRequestsLoading) {
            _onManualRefresh(context, appState);
          }
        },
        centerColor: RokkhaColors.brand,
        centerChild: appState.isTeamRequestsLoading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: Colors.white,
                ),
              )
            : const Icon(
                Icons.refresh_rounded,
                color: Colors.white,
                size: 28,
              ),
        items: [
          RokkhaNavItem(
            icon: Icons.assignment_outlined,
            activeIcon: Icons.assignment,
            label: isBn ? 'মিশন' : 'Missions',
          ),
          RokkhaNavItem(
            icon: Icons.map_outlined,
            activeIcon: Icons.map,
            label: isBn ? 'মানচিত্র' : 'Map',
          ),
          RokkhaNavItem(
            icon: Icons.cell_tower_outlined,
            activeIcon: Icons.cell_tower,
            label: isBn ? 'রিপোর্ট' : 'Reports',
            badgeText: pendingSync > 0 ? '$pendingSync' : null,
          ),
          RokkhaNavItem(
            icon: Icons.groups_outlined,
            activeIcon: Icons.groups,
            label: isBn ? 'দল' : 'Team',
          ),
        ],
      ),
    );
  }
}
