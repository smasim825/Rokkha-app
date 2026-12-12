import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../state/app_state.dart';
import '../models/field_report.dart';
import '../services/rescuer_demo_controller.dart';
import '../widgets/rescuer_bottom_navigation.dart';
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

  @override
  Widget build(BuildContext context) {
    final isBn = context.select<AppState, bool>((s) => s.isBn);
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

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAF7),
      appBar: const RescuerTopBar(),
      body: IndexedStack(
        index: demo.tabIndex.clamp(0, screens.length - 1),
        children: screens,
      ),
      bottomNavigationBar: RescuerBottomNavigation(
        selectedIndex: demo.tabIndex.clamp(0, screens.length - 1),
        onSelect: demo.setTabIndex,
        isBn: isBn,
        pendingSyncCount: pendingSync,
      ),
    );
  }
}
