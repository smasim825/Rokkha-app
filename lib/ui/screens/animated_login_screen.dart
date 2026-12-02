import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../data/services/api_client.dart';
import '../../state/app_state.dart';

enum _StartupPhase { splash, onboarding, login, done }

/// Unified startup sequence:
/// 1) Branded animated splash (icon pop-in -> slides beside "Rokkha BANGLADESH" text).
/// 2) First-time Terms & Conditions + Location / Shake-to-SOS permissions.
/// 3) Curved-header Login / Sign Up (with Rokkha logo animating upward into place).
class StartupSplashAndLoginOverlay extends StatefulWidget {
  const StartupSplashAndLoginOverlay({super.key});

  @override
  State<StartupSplashAndLoginOverlay> createState() =>
      _StartupSplashAndLoginOverlayState();
}

class _StartupSplashAndLoginOverlayState
    extends State<StartupSplashAndLoginOverlay>
    with SingleTickerProviderStateMixin {
  static const _onboardingKey = 'rokkha_onboarding_done_v1';

  late final AnimationController _splashController;
  late final Animation<double> _iconScale;
  late final Animation<double> _iconOpacity;
  late final Animation<double> _brandReveal;

  _StartupPhase _phase = _StartupPhase.splash;
  bool _onboardingDone = false;
  bool _acceptedTerms = false;
  String _locationStatus = 'not_checked';

  bool _isRegister = false;
  bool _needsPhoneCompletion = false;
  bool _submitting = false;
  bool _obscure = true;
  String? _error;

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadOnboardingState();

    _splashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          final user = context.read<AppState>().currentUser;
          if (!_onboardingDone) {
            setState(() => _phase = _StartupPhase.onboarding);
          } else if (user != null) {
            setState(() => _phase = _StartupPhase.done);
          } else {
            setState(() => _phase = _StartupPhase.login);
          }
        }
      });

    _iconScale = Tween<double>(begin: 0.65, end: 1.0).animate(
      CurvedAnimation(
        parent: _splashController,
        curve: const Interval(0.0, 0.35, curve: Curves.easeOutBack),
      ),
    );
    _iconOpacity = CurvedAnimation(
      parent: _splashController,
      curve: const Interval(0.0, 0.25, curve: Curves.easeOut),
    );
    _brandReveal = CurvedAnimation(
      parent: _splashController,
      curve: const Interval(0.35, 0.72, curve: Curves.easeOutCubic),
    );

    _splashController.forward();
  }

  Future<void> _loadOnboardingState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final done = prefs.getBool(_onboardingKey) ?? false;
      if (mounted) {
        setState(() => _onboardingDone = done);
      }
    } catch (_) {}
  }

  Future<void> _requestLocationPermission() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (!mounted) return;
      setState(() {
        _locationStatus = (perm == LocationPermission.always ||
                perm == LocationPermission.whileInUse)
            ? 'granted'
            : 'denied';
      });
    } catch (_) {
      if (mounted) setState(() => _locationStatus = 'denied');
    }
  }

  Future<void> _completeOnboarding() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_onboardingKey, true);
    } catch (_) {}
    if (!mounted) return;
    final user = context.read<AppState>().currentUser;
    setState(() {
      _onboardingDone = true;
      _phase = user != null ? _StartupPhase.done : _StartupPhase.login;
    });
  }

  @override
  void dispose() {
    _splashController.dispose();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final isBn = context.read<AppState>().isBn;
    if (_needsPhoneCompletion) {
      final phone = _phoneCtrl.text.trim();
      if (phone.length < 6) {
        setState(() {
          _error = isBn
              ? 'চালিয়ে যেতে একটি সঠিক ফোন নম্বর দিন।'
              : 'Please enter a valid phone number to continue.';
        });
        return;
      }
      setState(() {
        _submitting = true;
        _error = null;
      });
      try {
        await context.read<AppState>().savePhone(phone);
        if (mounted) {
          setState(() {
            _submitting = false;
            _needsPhoneCompletion = false;
            _phase = _StartupPhase.done;
          });
        }
      } on ApiException catch (e) {
        if (mounted) {
          setState(() {
            _error = e.message;
            _submitting = false;
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _error = e.toString();
            _submitting = false;
          });
        }
      }
      return;
    }

    if (_isRegister && _phoneCtrl.text.trim().length < 6) {
      setState(() {
        _error = isBn
            ? 'অ্যাকাউন্ট তৈরি করতে ফোন নম্বর দেওয়া বাধ্যতামূলক।'
            : 'Phone number is required to create an account.';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    final state = context.read<AppState>();
    try {
      if (_isRegister) {
        await state.register(
          name: _nameCtrl.text,
          email: _emailCtrl.text,
          phone: _phoneCtrl.text,
          password: _passCtrl.text,
        );
      } else {
        await state.login(_emailCtrl.text, _passCtrl.text);
      }
      if (mounted) {
        setState(() {
          _submitting = false;
          _phase = _StartupPhase.done;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _submitting = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _submitting = false;
        });
      }
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    final state = context.read<AppState>();
    try {
      await state.signInWithGoogle();
      if (!mounted) return;
      final phone = state.currentUser?.phone ?? '';
      if (phone.trim().isEmpty) {
        setState(() {
          _submitting = false;
          _needsPhoneCompletion = true;
        });
      } else {
        setState(() {
          _submitting = false;
          _phase = _StartupPhase.done;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _submitting = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isBn = state.isBn;

    if (_phase == _StartupPhase.done ||
        (_phase == _StartupPhase.login &&
            state.currentUser != null &&
            !_needsPhoneCompletion)) {
      return const SizedBox.shrink();
    }

    if (_phase == _StartupPhase.splash) {
      return _buildSplash(isBn);
    }

    if (_phase == _StartupPhase.onboarding) {
      return _buildOnboarding(state, isBn);
    }

    return _AnimatedCurvedLoginView(
      isBn: isBn,
      isRegister: _isRegister,
      needsPhoneCompletion: _needsPhoneCompletion,
      submitting: _submitting,
      obscure: _obscure,
      error: _error,
      nameCtrl: _nameCtrl,
      emailCtrl: _emailCtrl,
      phoneCtrl: _phoneCtrl,
      passCtrl: _passCtrl,
      onToggleMode: () => setState(() {
        _isRegister = !_isRegister;
        _error = null;
      }),
      onToggleObscure: () => setState(() => _obscure = !_obscure),
      onSubmit: _submit,
      onGoogleSignIn: _signInWithGoogle,
      onSkip: () => setState(() => _phase = _StartupPhase.done),
    );
  }

  Widget _buildSplash(bool isBn) {
    return IgnorePointer(
      child: Material(
        color: RokkhaColors.forestDeep,
        child: SafeArea(
          child: Center(
            child: AnimatedBuilder(
              animation: _splashController,
              builder: (context, _) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Opacity(
                            opacity: _iconOpacity.value,
                            child: Transform.scale(
                              scale: _iconScale.value,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: Image.asset(
                                  'assets/images/app_icon.png',
                                  width: 74,
                                  height: 74,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                          ),
                          ClipRect(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              widthFactor: _brandReveal.value,
                              child: Opacity(
                                opacity: _brandReveal.value,
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        isBn ? 'রক্ষা' : 'Rokkha',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 30,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 0.4,
                                          height: 1.05,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      const Text(
                                        'BANGLADESH',
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 2.2,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      Opacity(
                        opacity: _brandReveal.value,
                        child: Text(
                          isBn
                              ? 'কৃত্রিম বুদ্ধিমত্তাভিত্তিক বন্যা পূর্বাভাস ও জরুরি সুরক্ষা'
                              : 'AI-Assisted Flood Foresight & Emergency Shield',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOnboarding(AppState state, bool isBn) {
    return Material(
      color: RokkhaColors.page,
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(
                          'assets/images/app_icon.png',
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isBn ? 'রক্ষা-তে স্বাগতম' : 'Welcome to Rokkha',
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: RokkhaColors.forestDeep,
                              ),
                            ),
                            Text(
                              isBn
                                  ? 'শুরু করার আগে অনুমতি ও শর্তাবলী নিশ্চিত করুন'
                                  : 'Review safety permissions & terms before continuing',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: RokkhaColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // Location permission card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: RokkhaColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: RokkhaColors.border),
                    ),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          backgroundColor: RokkhaColors.brandSoft,
                          child: Icon(Icons.location_on_outlined,
                              color: RokkhaColors.brand),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isBn ? 'অবস্থানের অনুমতি' : 'Location Access',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: RokkhaColors.forestDeep,
                                ),
                              ),
                              Text(
                                isBn
                                    ? 'নিকটস্থ আশ্রয়কেন্দ্র ও SOS লোকেশনের জন্য প্রয়োজন'
                                    : 'Used for local flood checks, shelters & SOS coordinates',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: RokkhaColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (_locationStatus == 'granted')
                          const Icon(Icons.check_circle,
                              color: RokkhaColors.brand)
                        else
                          OutlinedButton(
                            onPressed: _requestLocationPermission,
                            child: Text(isBn ? 'অনুমতি দিন' : 'Allow'),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Shake-to-SOS permission/toggle card
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 6),
                    decoration: BoxDecoration(
                      color: RokkhaColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: RokkhaColors.border),
                    ),
                    child: SwitchListTile(
                      activeThumbColor: RokkhaColors.brand,
                      secondary: const CircleAvatar(
                        backgroundColor: RokkhaColors.dangerSoft,
                        child: Icon(Icons.vibration_rounded,
                            color: RokkhaColors.dangerAccent),
                      ),
                      title: Text(
                        isBn ? 'ফোন ঝাঁকিয়ে SOS' : 'Shake-to-SOS',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: RokkhaColors.forestDeep,
                        ),
                      ),
                      subtitle: Text(
                        isBn
                            ? 'অ্যাপ খোলা অবস্থায় দ্রুত ৩ বার ঝাঁকালে ৫ সেকেন্ডের SOS শুরু হবে'
                            : 'Shake 3 times quickly while app is open to trigger 5s SOS countdown',
                        style: const TextStyle(
                            fontSize: 12, color: RokkhaColors.muted),
                      ),
                      value: state.isShakeEnabled,
                      onChanged: (v) => state.updateShakeSetting(v),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Terms & Conditions card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: RokkhaColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: RokkhaColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isBn
                              ? 'শর্তাবলী ও নিরাপত্তা বিজ্ঞপ্তি'
                              : 'Terms & Safety Notice',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: RokkhaColors.forestDeep,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isBn
                              ? 'রক্ষা জেলাভিত্তিক এআই পূর্বাভাস ও জরুরি সমন্বয় সুবিধা দেয়। চরম দুর্যোগে সর্বদা ৯৯৯ ও স্থানীয় প্রশাসনের নির্দেশনা অনুসরণ করুন।'
                              : 'Rokkha provides AI district flood forecasts, family chat, and emergency SOS coordination. Always follow official local authority instructions and call 999 in life-threatening emergencies.',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: RokkhaColors.ink,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 8),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          activeColor: RokkhaColors.brand,
                          value: _acceptedTerms,
                          onChanged: (val) =>
                              setState(() => _acceptedTerms = val ?? false),
                          title: Text(
                            isBn
                                ? 'আমি রক্ষার শর্তাবলী ও নিরাপত্তা নির্দেশিকা মেনে নিচ্ছি'
                                : 'I agree to Rokkha Terms & Emergency Safety Notice',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: RokkhaColors.forestDeep,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 18),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: RokkhaColors.forestDeep,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: _acceptedTerms ? _completeOnboarding : null,
                  child: Text(
                    isBn ? 'চালিয়ে যান →' : 'Continue →',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnimatedCurvedLoginView extends StatefulWidget {
  const _AnimatedCurvedLoginView({
    required this.isBn,
    required this.isRegister,
    required this.needsPhoneCompletion,
    required this.submitting,
    required this.obscure,
    required this.error,
    required this.nameCtrl,
    required this.emailCtrl,
    required this.phoneCtrl,
    required this.passCtrl,
    required this.onToggleMode,
    required this.onToggleObscure,
    required this.onSubmit,
    required this.onGoogleSignIn,
    required this.onSkip,
  });

  final bool isBn;
  final bool isRegister;
  final bool needsPhoneCompletion;
  final bool submitting;
  final bool obscure;
  final String? error;
  final TextEditingController nameCtrl;
  final TextEditingController emailCtrl;
  final TextEditingController phoneCtrl;
  final TextEditingController passCtrl;
  final VoidCallback onToggleMode;
  final VoidCallback onToggleObscure;
  final VoidCallback onSubmit;
  final VoidCallback onGoogleSignIn;
  final VoidCallback onSkip;

  @override
  State<_AnimatedCurvedLoginView> createState() =>
      _AnimatedCurvedLoginViewState();
}

class _AnimatedCurvedLoginViewState extends State<_AnimatedCurvedLoginView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enterCtrl;
  late final Animation<double> _headerSlide;
  late final Animation<double> _logoLift;
  late final Animation<double> _formFade;
  late final Animation<Offset> _formSlide;

  @override
  void initState() {
    super.initState();
    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();

    _headerSlide = CurvedAnimation(
      parent: _enterCtrl,
      curve: const Interval(0.0, 0.75, curve: Curves.easeOutCubic),
    );
    _logoLift = CurvedAnimation(
      parent: _enterCtrl,
      curve: const Interval(0.0, 0.8, curve: Curves.easeOutCubic),
    );
    _formFade = CurvedAnimation(
      parent: _enterCtrl,
      curve: const Interval(0.25, 1.0, curve: Curves.easeOut),
    );
    _formSlide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _enterCtrl,
        curve: const Interval(0.25, 1.0, curve: Curves.easeOutCubic),
      ),
    );
  }

  @override
  void dispose() {
    _enterCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isBn = widget.isBn;
    final mq = MediaQuery.of(context);
    final topPad = mq.padding.top;
    final keyboardInset = mq.viewInsets.bottom;
    final headerHeight = topPad + 205;

    return GestureDetector(
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      behavior: HitTestBehavior.translucent,
      child: Material(
        color: RokkhaColors.page,
        child: Stack(
          children: [
            // Main scrollable login form
            Positioned.fill(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  24,
                  headerHeight + 8,
                  24,
                  keyboardInset + 56,
                ),
              child: FadeTransition(
                opacity: _formFade,
                child: SlideTransition(
                  position: _formSlide,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        widget.isRegister
                            ? (isBn ? 'নিবন্ধন করুন' : 'Sign Up')
                            : (isBn ? 'সাইন ইন' : 'Login'),
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          color: RokkhaColors.forestDeep,
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (widget.error != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: RokkhaColors.dangerSoft,
                            borderRadius: BorderRadius.circular(12),
                            border:
                                Border.all(color: RokkhaColors.dangerAccent),
                          ),
                          child: Text(
                            widget.error!,
                            style: const TextStyle(
                              color: RokkhaColors.dangerAccent,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (widget.needsPhoneCompletion) ...[
                        Text(
                          isBn
                              ? 'অ্যাকাউন্ট সম্পন্ন করতে ফোন নম্বর দিন'
                              : 'One last step: Add your phone number',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: RokkhaColors.forestDeep,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isBn
                              ? 'জরুরি SOS ও পরিবারের সদস্যদের সাথে যোগাযোগের জন্য ফোন নম্বর প্রয়োজন।'
                              : 'A phone number is required for emergency SOS & family coordination.',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: RokkhaColors.muted,
                          ),
                        ),
                        const SizedBox(height: 14),
                        _FieldLabel(isBn ? 'ফোন নম্বর *' : 'Phone Number *'),
                        const SizedBox(height: 6),
                        TextField(
                          controller: widget.phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: InputDecoration(
                            hintText: '+8801XXXXXXXXX',
                          ),
                        ),
                      ] else ...[
                        if (widget.isRegister) ...[
                          _FieldLabel(isBn ? 'পূর্ণ নাম' : 'Full Name'),
                          const SizedBox(height: 6),
                          TextField(
                            controller: widget.nameCtrl,
                            decoration: InputDecoration(
                              hintText: isBn
                                  ? 'আপনার নাম লিখুন'
                                  : 'Enter your full name',
                            ),
                          ),
                          const SizedBox(height: 14),
                          _FieldLabel(isBn ? 'ফোন নম্বর *' : 'Phone Number *'),
                          const SizedBox(height: 6),
                          TextField(
                            controller: widget.phoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              hintText: '+8801XXXXXXXXX',
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        _FieldLabel(
                          widget.isRegister
                              ? (isBn ? 'ইমেইল' : 'Email')
                              : (isBn
                                  ? 'ইমেইল বা ফোন নম্বর'
                                  : 'Email or Phone Number'),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: widget.emailCtrl,
                          keyboardType: widget.isRegister
                              ? TextInputType.emailAddress
                              : TextInputType.text,
                          decoration: InputDecoration(
                            hintText: widget.isRegister
                                ? (isBn
                                    ? 'আপনার ইমেইল লিখুন'
                                    : 'Enter your email')
                                : (isBn
                                    ? 'ইমেইল অথবা +8801... লিখুন'
                                    : 'Email or +8801...'),
                          ),
                        ),
                        const SizedBox(height: 14),
                        _FieldLabel(isBn ? 'পাসওয়ার্ড' : 'Password'),
                        const SizedBox(height: 6),
                        TextField(
                          controller: widget.passCtrl,
                          obscureText: widget.obscure,
                          decoration: InputDecoration(
                            hintText: '••••••••',
                            suffixIcon: IconButton(
                              icon: Icon(
                                widget.obscure
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                              onPressed: widget.onToggleObscure,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 22),
                      SizedBox(
                        height: 54,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: RokkhaColors.forestDeep,
                            foregroundColor: Colors.white,
                            shape: const StadiumBorder(),
                          ),
                          onPressed: widget.submitting ? null : widget.onSubmit,
                          child: widget.submitting
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  widget.needsPhoneCompletion
                                      ? (isBn
                                          ? 'সংরক্ষণ করে চালিয়ে যান'
                                          : 'Save & Continue')
                                      : widget.isRegister
                                          ? (isBn
                                              ? 'অ্যাকাউন্ট তৈরি করুন'
                                              : 'Create Account')
                                          : (isBn ? 'সাইন ইন' : 'Login'),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                      if (!widget.needsPhoneCompletion) ...[
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            const Expanded(child: Divider()),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              child: Text(
                                isBn ? 'অথবা' : 'OR',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: RokkhaColors.muted,
                                ),
                              ),
                            ),
                            const Expanded(child: Divider()),
                          ],
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 50,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: RokkhaColors.forestDeep,
                              side: const BorderSide(color: RokkhaColors.border),
                              shape: const StadiumBorder(),
                            ),
                            onPressed: widget.submitting
                                ? null
                                : widget.onGoogleSignIn,
                            icon: const Icon(Icons.g_mobiledata_rounded,
                                size: 26),
                            label: Text(
                              isBn
                                  ? 'Google দিয়ে চালিয়ে যান'
                                  : 'Continue with Google',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 22),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            widget.isRegister
                                ? (isBn
                                    ? 'ইতিমধ্যে অ্যাকাউন্ট আছে? '
                                    : 'Already have an account? ')
                                : (isBn
                                    ? 'অ্যাকাউন্ট নেই? '
                                    : "Don't have an account? "),
                            style: const TextStyle(
                              color: RokkhaColors.muted,
                              fontSize: 13.5,
                            ),
                          ),
                          GestureDetector(
                            onTap: widget.onToggleMode,
                            child: Text(
                              widget.isRegister
                                  ? (isBn ? 'সাইন ইন' : 'Login')
                                  : (isBn ? 'নিবন্ধন করুন' : 'Sign up'),
                              style: const TextStyle(
                                color: RokkhaColors.forestDeep,
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextButton(
                        onPressed: widget.onSkip,
                        child: Text(
                          isBn
                              ? 'অতিথি হিসেবে চালিয়ে যান (জরুরি অ্যাক্সেস) →'
                              : 'Continue as guest (Emergency Access) →',
                          style: const TextStyle(
                            color: RokkhaColors.brandStrong,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Curved top header with Rokkha logo & welcome text safely inside green
          AnimatedBuilder(
            animation: _enterCtrl,
            builder: (context, child) {
              return Transform.translate(
                offset: Offset(0, -60 * (1.0 - _headerSlide.value)),
                child: child,
              );
            },
            child: ClipPath(
              clipper: _CurvedHeaderClipper(),
              child: Container(
                height: headerHeight,
                width: double.infinity,
                color: RokkhaColors.forestDeep,
                padding: EdgeInsets.fromLTRB(24, topPad + 16, 72, 56),
                child: AnimatedBuilder(
                  animation: _logoLift,
                  builder: (context, child) {
                    return Transform.translate(
                      offset: Offset(0, 70 * (1.0 - _logoLift.value)),
                      child: Opacity(
                        opacity: _logoLift.value,
                        child: child,
                      ),
                    );
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: RokkhaColors.page,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Image.asset(
                          'assets/images/logo.png',
                          height: 28,
                          fit: BoxFit.contain,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        isBn
                            ? 'স্বাগতম! চালিয়ে যেতে সাইন ইন করুন।'
                            : 'Welcome back! Sign in to continue.',
                        maxLines: 2,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (keyboardInset > 0)
            Positioned(
              left: 0,
              right: 0,
              bottom: keyboardInset,
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    top: BorderSide(color: RokkhaColors.border),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () =>
                          FocusManager.instance.primaryFocus?.unfocus(),
                      style: TextButton.styleFrom(
                        foregroundColor: RokkhaColors.forestDeep,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                      ),
                      icon: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 24,
                      ),
                      label: Text(
                        isBn ? 'বন্ধ করুন' : 'Hide',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        color: RokkhaColors.forestDeep,
      ),
    );
  }
}

class _CurvedHeaderClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.lineTo(0, size.height * 0.88);
    path.quadraticBezierTo(
      size.width * 0.58,
      size.height * 1.04,
      size.width,
      size.height * 0.42,
    );
    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
