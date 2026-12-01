import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../data/services/api_client.dart';
import '../../state/app_state.dart';
import '../widgets/bangladesh_map_loader.dart';

/// Unified startup sequence:
/// 1) Plays the Rokkha Bangladesh map-tracing loader.
/// 2) If the user is not signed in, smoothly animates the Rokkha logo upward
///    into the curved forest-green header and reveals the Login / Sign Up form.
/// 3) If already signed in (or user skips/logs in), fades cleanly to AppShell.
class StartupSplashAndLoginOverlay extends StatefulWidget {
  const StartupSplashAndLoginOverlay({super.key});

  @override
  State<StartupSplashAndLoginOverlay> createState() =>
      _StartupSplashAndLoginOverlayState();
}

class _StartupSplashAndLoginOverlayState
    extends State<StartupSplashAndLoginOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _splashController;

  bool _showLogin = false;
  bool _dismissed = false;
  bool _isRegister = false;
  bool _submitting = false;
  bool _obscure = true;
  String? _error;

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _splashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          final user = context.read<AppState>().currentUser;
          if (user != null) {
            setState(() => _dismissed = true);
          } else {
            setState(() => _showLogin = true);
          }
        }
      });
    _splashController.forward();
  }

  @override
  void dispose() {
    _splashController.dispose();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    final state = context.read<AppState>();
    try {
      if (_isRegister) {
        await state.register(
          _nameCtrl.text,
          _emailCtrl.text,
          _passCtrl.text,
        );
      } else {
        await state.login(_emailCtrl.text, _passCtrl.text);
      }
      if (mounted) {
        setState(() {
          _submitting = false;
          _dismissed = true;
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

    if (_dismissed || (_showLogin && state.currentUser != null)) {
      return const SizedBox.shrink();
    }

    if (!_showLogin) {
      return IgnorePointer(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
          child: Container(
            color: const Color(0xEBF4F0E6),
            alignment: Alignment.center,
            padding: const EdgeInsets.all(24),
            child: BangladeshMapLoader(isBn: isBn),
          ),
        ),
      );
    }

    return _AnimatedCurvedLoginView(
      isBn: isBn,
      isRegister: _isRegister,
      submitting: _submitting,
      obscure: _obscure,
      error: _error,
      nameCtrl: _nameCtrl,
      emailCtrl: _emailCtrl,
      passCtrl: _passCtrl,
      onToggleMode: () => setState(() {
        _isRegister = !_isRegister;
        _error = null;
      }),
      onToggleObscure: () => setState(() => _obscure = !_obscure),
      onSubmit: _submit,
      onSkip: () => setState(() => _dismissed = true),
    );
  }
}

class _AnimatedCurvedLoginView extends StatefulWidget {
  const _AnimatedCurvedLoginView({
    required this.isBn,
    required this.isRegister,
    required this.submitting,
    required this.obscure,
    required this.error,
    required this.nameCtrl,
    required this.emailCtrl,
    required this.passCtrl,
    required this.onToggleMode,
    required this.onToggleObscure,
    required this.onSubmit,
    required this.onSkip,
  });

  final bool isBn;
  final bool isRegister;
  final bool submitting;
  final bool obscure;
  final String? error;
  final TextEditingController nameCtrl;
  final TextEditingController emailCtrl;
  final TextEditingController passCtrl;
  final VoidCallback onToggleMode;
  final VoidCallback onToggleObscure;
  final VoidCallback onSubmit;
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
    final topPad = MediaQuery.of(context).padding.top;
    final headerHeight = topPad + 200;

    return Material(
      color: RokkhaColors.page,
      child: Stack(
        children: [
          // Main scrollable login form
          Positioned.fill(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(24, headerHeight + 8, 24, 32),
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
                      ],
                      _FieldLabel(isBn ? 'ইমেইল' : 'Email'),
                      const SizedBox(height: 6),
                      TextField(
                        controller: widget.emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          hintText:
                              isBn ? 'আপনার ইমেইল লিখুন' : 'Enter your email',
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
                      const SizedBox(height: 24),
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
                                  widget.isRegister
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

          // Curved top header with Rokkha logo gliding up into place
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
                padding: EdgeInsets.fromLTRB(24, topPad + 28, 24, 48),
                child: AnimatedBuilder(
                  animation: _logoLift,
                  builder: (context, child) {
                    return Transform.translate(
                      offset: Offset(0, 75 * (1.0 - _logoLift.value)),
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
                      Row(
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
                              height: 30,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        isBn
                            ? 'স্বাগতম! চালিয়ে যেতে সাইন ইন করুন।'
                            : 'Welcome back! Sign in to continue.',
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
        ],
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
    path.lineTo(0, size.height * 0.78);
    path.quadraticBezierTo(
      size.width * 0.56,
      size.height * 1.08,
      size.width,
      size.height * 0.30,
    );
    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
