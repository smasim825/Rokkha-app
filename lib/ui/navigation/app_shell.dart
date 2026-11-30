import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../core/utils/formatters.dart';
import '../../state/app_state.dart';
import '../screens/account_screen.dart';
import '../screens/aid_screen.dart';
import '../screens/home_screen.dart';
import '../screens/map_screen.dart';
import 'animated_bottom_nav.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key});

  void _openAccount(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AccountScreen()),
    );
  }

  Future<void> _dial(String tel) async {
    final uri = Uri(scheme: 'tel', path: tel);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  void _openSosSheet(BuildContext context, AppState state) {
    final isBn = state.isBn;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: RokkhaColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: RokkhaColors.dangerSoft,
                    child: Icon(Icons.sos_rounded,
                        color: RokkhaColors.dangerAccent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isBn ? 'জরুরি এসওএস সাহায্য' : 'Emergency SOS Access',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: RokkhaColors.forestDeep,
                          ),
                        ),
                        Text(
                          isBn
                              ? 'তাৎক্ষণিক উদ্ধার ও জরুরি সেবা কল করুন'
                              : 'Direct national rescue & flood emergency lines',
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
              const SizedBox(height: 16),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: RokkhaColors.dangerAccent,
                ),
                onPressed: () => _dial('999'),
                icon: const Icon(Icons.call),
                label: Text(isBn
                    ? '৯৯৯ — জাতীয় জরুরি সেবা'
                    : 'Call 999 — National Emergency'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _dial('102'),
                icon: const Icon(Icons.local_fire_department_outlined),
                label: Text(isBn
                    ? '১০২ — ফায়ার সার্ভিস ও উদ্ধার'
                    : 'Call 102 — Fire & Rescue'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  state.setNavIndex(2);
                },
                icon: const Icon(Icons.home_work_outlined),
                label: Text(isBn
                    ? 'নিকটস্থ নিরাপদ আশ্রয়কেন্দ্র খুঁজুন'
                    : 'Find Nearest Safe Shelter'),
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
    final isBn = state.isBn;
    final s = state.s;
    final alertCount = state.alertCount;

    final screens = [
      HomeScreen(onOpenAccount: () => _openAccount(context)),
      const MapScreen(),
      const AidScreen(),
      const AccountScreen(),
    ];
    final safeIndex = state.navIndex.clamp(0, screens.length - 1);

    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        backgroundColor: RokkhaColors.page,
        centerTitle: true,
        leading: IconButton(
          tooltip: isBn ? 'মানচিত্র' : 'Safety Map',
          icon: const Icon(Icons.menu, color: RokkhaColors.forest),
          onPressed: () => state.setNavIndex(1),
        ),
        title: Image.asset(
          'assets/images/logo.png',
          height: 28,
          fit: BoxFit.contain,
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              backgroundColor: RokkhaColors.limestone,
              foregroundColor: RokkhaColors.forest,
              minimumSize: const Size(48, 32),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: state.toggleLanguage,
            child: Text(
              isBn ? 'EN' : 'বাংলা',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ),
          IconButton(
            tooltip: isBn ? 'সেটিংস ও অ্যাকাউন্ট' : 'Settings & Account',
            icon: const Icon(
              Icons.settings_outlined,
              color: RokkhaColors.forest,
            ),
            onPressed: () => _openAccount(context),
          ),
          const SizedBox(width: 2),
        ],
      ),
      body: IndexedStack(
        index: safeIndex,
        children: screens,
      ),
      bottomNavigationBar: RokkhaAnimatedBottomNav(
        selectedIndex: safeIndex,
        onSelect: state.setNavIndex,
        sosLabel: isBn ? 'জরুরি এসওএস' : 'Emergency SOS',
        onSosTap: () => _openSosSheet(context, state),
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
            badgeText:
                alertCount > 0 ? Formatters.numStr(alertCount, isBn) : null,
          ),
          RokkhaNavItem(
            icon: Icons.local_hospital_outlined,
            activeIcon: Icons.local_hospital,
            label: s.navAid,
          ),
          RokkhaNavItem(
            icon: Icons.person_outline,
            activeIcon: Icons.person,
            label: isBn ? 'অ্যাকাউন্ট' : 'Account',
          ),
        ],
      ),
    );
  }
}
