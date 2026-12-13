import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/services/shake_sos_service.dart';
import '../../state/app_state.dart';
import '../../features/rescuer/screens/rescuer_shell.dart';
import '../screens/account_screen.dart';
import '../screens/aid_screen.dart';
import '../screens/animated_login_screen.dart';
import '../screens/family_screen.dart';
import '../screens/home_screen.dart';
import '../screens/map_screen.dart';
import '../widgets/sos_countdown_overlay.dart';
import 'animated_bottom_nav.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, this.showStartupOverlay = true});

  final bool showStartupOverlay;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  final ShakeSosService _shakeService = ShakeSosService();

  bool _isForeground = true;
  bool _isCountdownActive = false;
  int _remainingSeconds = 5;
  Timer? _countdownTimer;
  String _pendingTriggerSource = 'in_app_button';
  bool _bridgeBound = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = context.read<AppState>();
    _syncShakeListener(state);
    if (!_bridgeBound) {
      _bridgeBound = true;
      state.sosBridge.init(
        onExternalSos: (source, clientId) {
          if (!mounted) return;
          if (clientId != null) {
            _executeExistingSos(triggerSource: source, clientId: clientId);
          } else {
            _startSosCountdown(triggerSource: source);
          }
        },
        onAndroidServiceStopped: () {
          if (mounted) {
            context.read<AppState>().setAndroidBgShakeEnabled(false);
          }
        },
      );
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final pending = await state.sosBridge.consumePendingIosTrigger();
        if (pending != null && mounted) {
          _startSosCountdown(triggerSource: pending);
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (_isForeground != foreground) {
      _isForeground = foreground;
      if (mounted) {
        _syncShakeListener(context.read<AppState>());
      }
    }
  }

  void _syncShakeListener(AppState state) {
    _shakeService.threshold = state.shakeThreshold;
    final shouldListen = _isForeground &&
        state.isShakeEnabled &&
        state.currentUser?.isRescuer != true &&
        state.myActiveSos == null &&
        !_isCountdownActive;

    if (shouldListen) {
      _shakeService.startListening(() {
        if (mounted) {
          _startSosCountdown(triggerSource: 'in_app_shake');
        }
      });
    } else {
      _shakeService.stopListening();
    }
  }

  Future<void> _vibratePulse(int durationMs) async {
    if (kIsWeb) return;
    try {
      await HapticFeedback.heavyImpact();
    } catch (_) {}
  }

  Future<void> _stopVibration() async {
    // HapticFeedback.heavyImpact() is a single discrete pulse; nothing to cancel.
  }

  void _startSosCountdown({String triggerSource = 'in_app_button'}) {
    final state = context.read<AppState>();
    if (_isCountdownActive || state.isSosBusy || state.myActiveSos != null) {
      return;
    }

    _countdownTimer?.cancel();
    setState(() {
      _pendingTriggerSource = triggerSource;
      _isCountdownActive = true;
      _remainingSeconds = state.sosCountdownSeconds;
    });
    _syncShakeListener(state);
    _vibratePulse(500);

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds > 1) {
        setState(() => _remainingSeconds--);
        _vibratePulse(300);
      } else {
        timer.cancel();
        _finishCountdownAndActivateSos();
      }
    });
  }

  void _cancelSosCountdown() {
    _countdownTimer?.cancel();
    _stopVibration();
    _shakeService.reset();
    final state = context.read<AppState>();
    setState(() {
      _isCountdownActive = false;
      _remainingSeconds = state.sosCountdownSeconds;
    });
    _syncShakeListener(state);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            state.isBn ? 'SOS বাতিল করা হয়েছে।' : 'SOS cancelled.',
          ),
        ),
      );
    }
  }

  Future<void> _finishCountdownAndActivateSos() async {
    if (!mounted) return;
    final src = _pendingTriggerSource;
    setState(() {
      _isCountdownActive = false;
      _remainingSeconds = 5;
    });
    unawaited(_stopVibration());
    await _executeExistingSos(triggerSource: src);
  }

  Future<void> _executeExistingSos({
    String triggerSource = 'in_app_button',
    String? clientId,
  }) async {
    final state = context.read<AppState>();
    final isBn = state.isBn;
    try {
      await state.activateSos(
        clientId: clientId,
        triggerSource: triggerSource,
      );
      if (mounted) {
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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: RokkhaColors.dangerAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        _syncShakeListener(state);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    _stopVibration();
    _shakeService.stopListening();
    super.dispose();
  }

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
                onPressed: state.isSosBusy || state.myActiveSos != null
                    ? null
                    : () {
                        Navigator.pop(ctx);
                        _startSosCountdown();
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

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncShakeListener(state);
    });

    final isRescuer = state.currentUser?.isRescuer == true;
    if (isRescuer) {
      return Stack(
        children: [
          const RescuerShell(),
          if (widget.showStartupOverlay)
            const Positioned.fill(
              child: StartupSplashAndLoginOverlay(),
            ),
        ],
      );
    }

    final screens = [
      HomeScreen(onOpenAccount: () => _openAccount(context)),
      const MapScreen(),
      const FamilyScreen(),
      const AidScreen(),
    ];
    final safeIndex = state.navIndex.clamp(0, screens.length - 1);

    return Stack(
      children: [
        Scaffold(
      extendBody: true,
      appBar: AppBar(
        toolbarHeight: 60,
        backgroundColor: RokkhaColors.page,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 14,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: RokkhaColors.brand,
          ),
        ),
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
              message: isBn ? 'প্রোফাইল ও সেটিংস' : 'Profile & Settings',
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
                    Icons.person_outline_rounded,
                    size: 20,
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
            icon: Icons.chat_bubble_outline_rounded,
            activeIcon: Icons.chat_bubble_rounded,
            label: isBn ? 'চ্যাট' : 'Chat',
          ),
          RokkhaNavItem(
            icon: Icons.night_shelter_outlined,
            activeIcon: Icons.night_shelter,
            label: s.navAid,
          ),
        ],
      ),
    ),
        if (widget.showStartupOverlay)
          const Positioned.fill(
            child: StartupSplashAndLoginOverlay(),
          ),
        if (_isCountdownActive)
          Positioned.fill(
            child: SosCountdownOverlay(
              remainingSeconds: _remainingSeconds,
              onCancel: _cancelSosCountdown,
              isBn: isBn,
            ),
          ),
      ],
    );
  }
}
