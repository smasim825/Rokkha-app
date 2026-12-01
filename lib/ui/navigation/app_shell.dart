import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../core/utils/formatters.dart';
import '../../state/app_state.dart';
import '../screens/account_screen.dart';
import '../screens/aid_screen.dart';
import '../screens/family_screen.dart';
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
                onPressed: state.isSosBusy
                    ? null
                    : () async {
                        Navigator.pop(ctx);
                        try {
                          await state.activateSos();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(isBn
                                    ? 'জরুরি SOS পাঠানো হয়েছে ও পরিবারকে জানানো হয়েছে।'
                                    : 'SOS activated and family notified.'),
                                backgroundColor: RokkhaColors.dangerAccent,
                              ),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('SOS request failed: $e'),
                                backgroundColor: RokkhaColors.dangerAccent,
                              ),
                            );
                          }
                        }
                      },
                icon: const Icon(Icons.sos_rounded),
                label: Text(isBn
                    ? 'লাইভ SOS পাঠান ও পরিবারকে জানান'
                    : 'Send Live SOS & Alert Family'),
              ),
              const SizedBox(height: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: RokkhaColors.forestDeep,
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
                  state.setNavIndex(3);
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
      const FamilyScreen(),
      const AidScreen(),
    ];
    final safeIndex = state.navIndex.clamp(0, screens.length - 1);

    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        toolbarHeight: 60,
        backgroundColor: RokkhaColors.page,
        centerTitle: false,
        titleSpacing: 14,
        title: Image.asset(
          'assets/images/logo.png',
          height: 36,
          fit: BoxFit.contain,
        ),
        actions: [
          Center(
            child: Material(
              color: RokkhaColors.surface,
              borderRadius: BorderRadius.circular(24),
              child: InkWell(
                onTap: state.toggleLanguage,
                borderRadius: BorderRadius.circular(24),
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: RokkhaColors.border),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0D173D32),
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.language,
                          size: 16, color: RokkhaColors.brand),
                      const SizedBox(width: 6),
                      Text(
                        isBn ? 'EN / বাং' : 'বাং / EN',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: RokkhaColors.forestDeep,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Center(
            child: Tooltip(
              message: isBn ? 'সেটিংস ও অ্যাকাউন্ট' : 'Settings & Account',
              child: InkWell(
                onTap: () => _openAccount(context),
                customBorder: const CircleBorder(),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: RokkhaColors.brandSoft,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: RokkhaColors.brand.withAlpha(45),
                    ),
                  ),
                  child: const Icon(
                    Icons.settings_outlined,
                    size: 18,
                    color: RokkhaColors.brandStrong,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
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
            icon: Icons.groups_outlined,
            activeIcon: Icons.groups,
            label: isBn ? 'পরিবার' : 'Family',
          ),
          RokkhaNavItem(
            icon: Icons.night_shelter_outlined,
            activeIcon: Icons.night_shelter,
            label: s.navAid,
          ),
        ],
      ),
    );
  }
}
