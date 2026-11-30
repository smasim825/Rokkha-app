import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../core/utils/formatters.dart';
import '../../state/app_state.dart';
import '../screens/account_screen.dart';
import '../screens/aid_screen.dart';
import '../screens/alerts_screen.dart';
import '../screens/home_screen.dart';
import '../screens/intelligence_screen.dart';
import '../screens/map_screen.dart';
import 'animated_bottom_nav.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key});

  void _openAccount(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AccountScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isBn = state.isBn;
    final s = state.s;
    final alertCount = state.alertCount;

    final screens = [
      HomeScreen(onOpenAccount: () => _openAccount(context)),
      const MapScreen(),
      const AlertsScreen(),
      const AidScreen(),
      IntelligenceScreen(onOpenAccount: () => _openAccount(context)),
    ];

    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        titleSpacing: 14,
        title: Row(
          children: [
            Image.asset(
              'assets/images/logo.png',
              height: 28,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: RokkhaColors.limestone,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                s.appSubtitle,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: RokkhaColors.forest,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              backgroundColor: RokkhaColors.limestone,
              foregroundColor: RokkhaColors.forest,
              minimumSize: const Size(52, 34),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: state.toggleLanguage,
            child: Text(
              isBn ? 'EN' : 'বাংলা',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            ),
          ),
          IconButton(
            tooltip: isBn ? 'অ্যাকাউন্ট' : 'Account',
            icon: Icon(
              state.currentUser != null
                  ? Icons.account_circle
                  : Icons.account_circle_outlined,
              color: RokkhaColors.forest,
            ),
            onPressed: () => _openAccount(context),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: IndexedStack(
        index: state.navIndex,
        children: screens,
      ),
      bottomNavigationBar: RokkhaAnimatedBottomNav(
        selectedIndex: state.navIndex,
        onSelect: state.setNavIndex,
        items: [
          RokkhaNavItem(
            icon: Icons.home_outlined,
            activeIcon: Icons.home,
            label: s.navHome,
          ),
          RokkhaNavItem(
            icon: Icons.map_outlined,
            activeIcon: Icons.map,
            label: s.navMap,
          ),
          RokkhaNavItem(
            icon: Icons.warning_amber_outlined,
            activeIcon: Icons.warning_amber_rounded,
            label: s.navAlerts,
            badgeText:
                alertCount > 0 ? Formatters.numStr(alertCount, isBn) : null,
          ),
          RokkhaNavItem(
            icon: Icons.local_hospital_outlined,
            activeIcon: Icons.local_hospital,
            label: s.navAid,
          ),
          RokkhaNavItem(
            icon: Icons.insights_outlined,
            activeIcon: Icons.insights,
            label: s.navMore,
          ),
        ],
      ),
    );
  }
}
