import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/services/api_client.dart';
import '../../state/app_state.dart';
import '../widgets/common_widgets.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _isRegister = false;
  bool _needsPhoneCompletion = false;
  bool _submitting = false;
  bool _savingLocation = false;
  bool _obscure = true;
  String? _error;

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _labelCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passCtrl.dispose();
    _labelCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitAuth() async {
    final isBn = context.read<AppState>().isBn;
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
        setState(() => _submitting = false);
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
      setState(() {
        _submitting = false;
        _needsPhoneCompletion = phone.trim().isEmpty;
      });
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

  Future<void> _saveRequiredPhone() async {
    final isBn = context.read<AppState>().isBn;
    final phone = _phoneCtrl.text.trim();
    if (phone.length < 6) {
      setState(() {
        _error = isBn
            ? 'অনুগ্রহ করে সঠিক ফোন নম্বর দিন।'
            : 'Please enter a valid phone number.';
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

  Future<void> _saveGpsLocation() async {
    setState(() {
      _savingLocation = true;
      _error = null;
    });
    final state = context.read<AppState>();
    try {
      final loc = await state.location.getCurrentLocation();
      await state.saveHomeLocation(
        lng: loc.lng,
        lat: loc.lat,
        label: _labelCtrl.text.trim().isEmpty
            ? (state.isBn ? 'আমার বাড়ি' : 'My Home')
            : _labelCtrl.text.trim(),
      );
      if (mounted) {
        setState(() => _savingLocation = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(state.isBn
                ? 'অবস্থান সংরক্ষণ করা হয়েছে'
                : 'Home location saved'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _savingLocation = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isBn = state.isBn;
    final user = state.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          user != null
              ? (isBn ? 'অ্যাকাউন্ট ও অবস্থান' : 'Account & Location')
              : (isBn ? 'সাইন ইন / নিবন্ধন' : 'Sign In / Register'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          if (_error != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: RokkhaColors.dangerSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: RokkhaColors.dangerAccent),
              ),
              child: Text(
                _error!,
                style: const TextStyle(
                  color: RokkhaColors.danger,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (user == null)
            _buildAuthForm(isBn)
          else if (_needsPhoneCompletion || (user.phone ?? '').trim().isEmpty)
            _buildPhoneCompletionCard(isBn)
          else
            _buildProfileView(state, isBn),
          const SizedBox(height: 14),
          _buildSafetySettingsCard(state, isBn),
        ],
      ),
    );
  }

  Widget _buildSafetySettingsCard(AppState state, bool isBn) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
              child: Text(
                isBn ? 'নিরাপত্তা সেটিংস' : 'Safety Settings',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: RokkhaColors.forest,
                ),
              ),
            ),
            SwitchListTile(
              activeThumbColor: RokkhaColors.brand,
              secondary: const CircleAvatar(
                backgroundColor: RokkhaColors.dangerSoft,
                child: Icon(
                  Icons.vibration_rounded,
                  color: RokkhaColors.dangerAccent,
                ),
              ),
              title: Text(
                isBn ? 'ফোন ঝাঁকিয়ে SOS (Shake-to-SOS)' : 'Shake-to-SOS',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: RokkhaColors.forestDeep,
                ),
              ),
              subtitle: Text(
                isBn
                    ? 'অ্যাপ খোলা অবস্থায় দ্রুত ৩ বার ঝাঁকালে ৫ সেকেন্ডের SOS কাউন্টডাউন শুরু হবে।'
                    : 'Shake phone 3 times quickly while app is open to start a 5-second SOS countdown.',
                style: const TextStyle(fontSize: 12, color: RokkhaColors.muted),
              ),
              value: state.isShakeEnabled,
              onChanged: (value) => state.updateShakeSetting(value),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAuthForm(bool isBn) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(isBn ? 'সাইন ইন' : 'Sign In'),
                ),
                ButtonSegment(
                  value: true,
                  label: Text(isBn ? 'নিবন্ধন' : 'Register'),
                ),
              ],
              selected: {_isRegister},
              onSelectionChanged: (s) => setState(() {
                _isRegister = s.first;
                _error = null;
              }),
            ),
            const SizedBox(height: 18),
            if (_isRegister) ...[
              TextField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: isBn ? 'পূর্ণ নাম' : 'Full Name',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: isBn ? 'ফোন নম্বর *' : 'Phone Number *',
                  hintText: '+8801XXXXXXXXX',
                ),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _emailCtrl,
              keyboardType: _isRegister
                  ? TextInputType.emailAddress
                  : TextInputType.text,
              decoration: InputDecoration(
                labelText: _isRegister
                    ? (isBn ? 'ইমেইল' : 'Email')
                    : (isBn ? 'ইমেইল বা ফোন নম্বর' : 'Email or Phone Number'),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _passCtrl,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: isBn ? 'পাসওয়ার্ড' : 'Password',
                suffixIcon: IconButton(
                  icon: Icon(
                      _obscure ? Icons.visibility_off : Icons.visibility),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: _submitting ? null : _submitAuth,
              child: _submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : Text(
                      _isRegister
                          ? (isBn ? 'অ্যাকাউন্ট তৈরি করুন' : 'Create Account')
                          : (isBn ? 'সাইন ইন করুন' : 'Sign In'),
                    ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _submitting ? null : _signInWithGoogle,
              icon: const Icon(Icons.g_mobiledata_rounded, size: 24),
              label: Text(
                isBn ? 'Google দিয়ে চালিয়ে যান' : 'Continue with Google',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhoneCompletionCard(bool isBn) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isBn ? 'ফোন নম্বর যোগ করুন' : 'Add Your Phone Number',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: RokkhaColors.forestDeep,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isBn
                  ? 'জরুরি SOS ও পরিবারের সাথে যোগাযোগের জন্য ফোন নম্বর বাধ্যতামূলক।'
                  : 'Phone number is required to complete your Rokkha account.',
              style: const TextStyle(fontSize: 13, color: RokkhaColors.muted),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: isBn ? 'ফোন নম্বর *' : 'Phone Number *',
                hintText: '+8801XXXXXXXXX',
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: _submitting ? null : _saveRequiredPhone,
              child: _submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : Text(isBn ? 'সংরক্ষণ করুন' : 'Save & Continue'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileView(AppState state, bool isBn) {
    final user = state.currentUser!;
    final report = state.locationReport;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: RokkhaColors.forest,
                  child: Text(
                    user.name.isNotEmpty ? user.name[0].toUpperCase() : 'U',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: RokkhaColors.forest,
                        ),
                      ),
                      Text(
                        '${user.email} · ${user.role}',
                        style: const TextStyle(
                            fontSize: 12, color: RokkhaColors.muted),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: state.logout,
                  child: Text(
                    isBn ? 'লগআউট' : 'Log out',
                    style: const TextStyle(color: RokkhaColors.danger),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isBn ? 'বাড়ির অবস্থান সংরক্ষণ' : 'Save Home Location',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: RokkhaColors.forest,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _labelCtrl,
                  decoration: InputDecoration(
                    labelText: isBn
                        ? 'স্থানের নাম (যেমন: আমার বাড়ি)'
                        : 'Place Label (e.g. My Home)',
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: _savingLocation ? null : _saveGpsLocation,
                  icon: _savingLocation
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.my_location, size: 18),
                  label: Text(isBn
                      ? 'বর্তমান জিপিএস অবস্থান সংরক্ষণ করুন'
                      : 'Save Current GPS Location'),
                ),
              ],
            ),
          ),
        ),
        if (report != null) ...[
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          report.locationLabel ?? report.districtName,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: RokkhaColors.forest,
                          ),
                        ),
                      ),
                      RiskBadge(
                        level: report.forecast?.alertLevel,
                        probability: report.forecast?.probability,
                        isBn: isBn,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${report.districtName}, ${report.division} (${Formatters.formatDisplayDate(report.targetDate, isBn)})',
                    style: const TextStyle(
                        fontSize: 12, color: RokkhaColors.muted),
                  ),
                  if (report.nearestAssets.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      isBn ? 'নিকটস্থ আশ্রয়কেন্দ্র' : 'Nearest Shelters',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: RokkhaColors.forest,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ...report.nearestAssets.take(3).map((a) => Text(
                          '• ${a.asset.name} (${Formatters.formatDistanceKm(a.distanceKilometers, isBn)})',
                          style: const TextStyle(fontSize: 12),
                        )),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
