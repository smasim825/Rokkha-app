import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:stream_chat_flutter/stream_chat_flutter.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/services/api_client.dart';
import '../../state/app_state.dart';
import '../widgets/common_widgets.dart';
import 'emergency_safety_settings_pages.dart';
import 'legal_and_permissions_pages.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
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
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passCtrl.dispose();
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

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isBn = state.isBn;
    final user = state.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          user != null
              ? (isBn ? 'প্রোফাইল ও সেটিংস' : 'Profile & Settings')
              : (isBn ? 'সাইন ইন / নিবন্ধন' : 'Sign In / Register'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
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
          _buildPreferencesAndLegalCards(state, isBn, loggedIn: user != null),
        ],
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
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _submitting
                  ? null
                  : () async {
                      setState(() {
                        _submitting = true;
                        _error = null;
                      });
                      try {
                        await context.read<AppState>().loginDemoRescuer();
                        if (mounted) {
                          Navigator.of(context).popUntil((r) => r.isFirst);
                        }
                      } catch (e) {
                        if (mounted) {
                          setState(() {
                            _error = e.toString();
                            _submitting = false;
                          });
                        }
                      }
                    },
              icon: const Icon(Icons.health_and_safety_outlined, size: 18),
              label: Text(isBn ? 'উদ্ধারকর্মী লগইন' : 'Rescue Login'),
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

  Future<void> _pickAvatar(AppState state) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      imageQuality: 85,
    );
    if (picked == null) return;
    try {
      String? url;
      if (state.streamChat.isConnected && state.familyGroups.isNotEmpty) {
        final g = state.familyGroups.first;
        final ch = state.streamChat.channelFor(g.streamChannelType, g.streamChannelId);
        if (ch != null) {
          final bytes = await picked.readAsBytes();
          final res = await ch.sendImage(
            AttachmentFile(
              path: picked.path,
              name: picked.name,
              size: bytes.length,
              bytes: bytes,
            ),
          );
          url = res.file;
        }
      }
      if (url == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Join or create a family group first so media upload CDN is connected.',
              ),
            ),
          );
        }
        return;
      }
      await state.updateProfile(avatarUrl: url);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile picture updated')),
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
    }
  }

  Future<void> _editNameAndEmail(AppState state) async {
    final user = state.currentUser!;
    final nameCtrl = TextEditingController(text: user.name);
    final emailCtrl = TextEditingController(text: user.email);
    String? err;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: RokkhaColors.surface,
          title: const Text('Edit Personal Info'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (err != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    err!,
                    style: const TextStyle(
                        color: RokkhaColors.dangerAccent, fontSize: 12.5),
                  ),
                ),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Full Name *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email Address *'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty ||
                    !emailCtrl.text.contains('@')) {
                  setDialogState(
                      () => err = 'Enter a valid name and email address.');
                  return;
                }
                try {
                  await state.updateProfile(
                    name: nameCtrl.text.trim(),
                    email: emailCtrl.text.trim(),
                  );
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  setDialogState(() => err = e.toString());
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated')),
      );
    }
  }

  Future<void> _changePhoneWithOtp(AppState state) async {
    final phoneCtrl =
        TextEditingController(text: state.currentUser?.phone ?? '+880');
    final otpCtrl = TextEditingController();
    bool otpSent = false;
    String? demoOtp;
    String? err;

    final updated = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: RokkhaColors.surface,
          title: const Text('Change / Verify Mobile Number'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (err != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    err!,
                    style: const TextStyle(
                        color: RokkhaColors.dangerAccent, fontSize: 12.5),
                  ),
                ),
              TextField(
                controller: phoneCtrl,
                enabled: !otpSent,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Mobile Number *',
                  hintText: '+8801XXXXXXXXX',
                ),
              ),
              if (otpSent) ...[
                const SizedBox(height: 10),
                if (demoOtp != null)
                  Container(
                    padding: const EdgeInsets.all(8),
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: RokkhaColors.brandSoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Demo OTP (SMS gateway not configured): $demoOtp',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: RokkhaColors.forestDeep,
                      ),
                    ),
                  ),
                TextField(
                  controller: otpCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Enter 6-digit OTP *',
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            if (!otpSent)
              ElevatedButton(
                onPressed: () async {
                  try {
                    final payload =
                        await state.requestPhoneOtp(phoneCtrl.text.trim());
                    setDialogState(() {
                      otpSent = true;
                      demoOtp = payload.demoOtp;
                      err = null;
                    });
                  } catch (e) {
                    setDialogState(() => err = e.toString());
                  }
                },
                child: const Text('Send OTP'),
              )
            else
              ElevatedButton(
                onPressed: () async {
                  try {
                    await state.verifyPhoneOtp(
                      phoneCtrl.text.trim(),
                      otpCtrl.text.trim(),
                    );
                    if (ctx.mounted) Navigator.pop(ctx, true);
                  } catch (e) {
                    setDialogState(() => err = e.toString());
                  }
                },
                child: const Text('Verify & Save'),
              ),
          ],
        ),
      ),
    );
    if (updated == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mobile number verified & updated')),
      );
    }
  }

  Widget _buildProfileView(AppState state, bool isBn) {
    final user = state.currentUser!;
    final report = state.locationReport;
    final hasAvatar = user.avatarUrl != null && user.avatarUrl!.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Profile Header & Personal Info
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Stack(
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: RokkhaColors.forest,
                          backgroundImage:
                              hasAvatar ? NetworkImage(user.avatarUrl!) : null,
                          child: !hasAvatar
                              ? Text(
                                  user.name.isNotEmpty
                                      ? user.name[0].toUpperCase()
                                      : 'U',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 20,
                                  ),
                                )
                              : null,
                        ),
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Material(
                            color: RokkhaColors.forestDeep,
                            shape: const CircleBorder(),
                            child: InkWell(
                              onTap: () => _pickAvatar(state),
                              customBorder: const CircleBorder(),
                              child: const Padding(
                                padding: EdgeInsets.all(5),
                                child: Icon(Icons.camera_alt,
                                    size: 13, color: Colors.white),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.name,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: RokkhaColors.forestDeep,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user.email,
                            style: const TextStyle(
                                fontSize: 12.5, color: RokkhaColors.muted),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                user.phoneVerified
                                    ? Icons.verified_rounded
                                    : Icons.phone_outlined,
                                size: 14,
                                color: user.phoneVerified
                                    ? RokkhaColors.brand
                                    : RokkhaColors.muted,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                user.phone ?? 'No phone added',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: RokkhaColors.forestDeep,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: OutlinedButton.icon(
                          onPressed: () => _editNameAndEmail(state),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Edit Info', maxLines: 1),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: OutlinedButton.icon(
                          onPressed: () => _changePhoneWithOtp(state),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          icon:
                              const Icon(Icons.verified_user_outlined, size: 16),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              user.phoneVerified
                                  ? 'Change Phone'
                                  : 'Verify Phone',
                              maxLines: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // 2. Emergency & Safety Section
        _SectionHeader(isBn ? 'জরুরি ও নিরাপত্তা' : 'Emergency & Safety'),
        Card(
          child: Column(
            children: [
              _SettingsTile(
                icon: Icons.vibration_rounded,
                iconBg: RokkhaColors.dangerSoft,
                iconColor: RokkhaColors.dangerAccent,
                title: isBn ? 'Shake-to-SOS' : 'Shake-to-SOS',
                subtitle:
                    '${state.isShakeEnabled ? 'On' : 'Off'} • ${state.shakeSensitivity.toUpperCase()} • ${state.sosCountdownSeconds}s countdown',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const ShakeSosSettingsPage()),
                ),
              ),
              const Divider(height: 1),
              _SettingsTile(
                icon: Icons.contact_phone_outlined,
                title: isBn ? 'জরুরি যোগাযোগ' : 'Emergency Contacts',
                subtitle:
                    '${user.emergencyContacts.length} trusted contact(s)',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const EmergencyContactsPage()),
                ),
              ),
              const Divider(height: 1),
              _SettingsTile(
                icon: Icons.groups_outlined,
                title: isBn ? 'পরিবার গ্রুপ' : 'Family Groups',
                subtitle: '${state.familyGroups.length} group(s) connected',
                onTap: () {
                  Navigator.of(context).pop();
                  state.setNavIndex(2);
                },
              ),
              const Divider(height: 1),
              _SettingsTile(
                icon: Icons.location_on_outlined,
                title: isBn ? 'অবস্থান শেয়ারিং' : 'Location Sharing',
                subtitle: state.locationSharingEnabled
                    ? 'Foreground GPS enabled'
                    : 'Paused',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const LocationSharingSettingsPage()),
                ),
              ),
              const Divider(height: 1),
              _SettingsTile(
                icon: Icons.notifications_outlined,
                title: isBn ? 'জরুরি বিজ্ঞপ্তি' : 'Emergency Notifications',
                subtitle: 'Flood warnings, Family SOS & updates',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const NotificationsSettingsPage()),
                ),
              ),
              const Divider(height: 1),
              _SettingsTile(
                icon: Icons.medical_information_outlined,
                title:
                    isBn ? 'জরুরি চিকিৎসা তথ্য' : 'Emergency Medical Profile',
                subtitle: user.medicalProfile?.bloodGroup != null
                    ? 'Blood group: ${user.medicalProfile!.bloodGroup}'
                    : 'Optional blood group & medical notes',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const MedicalProfilePage()),
                ),
              ),
            ],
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
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPreferencesAndLegalCards(
    AppState state,
    bool isBn, {
    required bool loggedIn,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(isBn ? 'অ্যাপ পছন্দসমূহ' : 'App Preferences'),
        Card(
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: RokkhaColors.brandSoft,
              child: Icon(Icons.language, color: RokkhaColors.forestDeep),
            ),
            title: Text(
              isBn ? 'ভাষা (Language)' : 'Language',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(isBn ? 'বাংলা' : 'English'),
            trailing: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('EN')),
                ButtonSegment(value: true, label: Text('বাংলা')),
              ],
              selected: {isBn},
              onSelectionChanged: (s) {
                if (s.first != isBn) state.toggleLanguage();
              },
            ),
          ),
        ),
        const SizedBox(height: 16),
        _SectionHeader(
            isBn ? 'গোপনীয়তা, শর্তাবলী ও নিরাপত্তা' : 'Privacy, Terms & Security'),
        Card(
          child: Column(
            children: [
              _SettingsTile(
                icon: Icons.description_outlined,
                title: isBn ? 'শর্তাবলী' : 'Terms & Conditions',
                subtitle: 'Rules, SOS misuse & safety disclaimers',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const TermsConditionsPage()),
                ),
              ),
              const Divider(height: 1),
              _SettingsTile(
                icon: Icons.privacy_tip_outlined,
                title: isBn ? 'গোপনীয়তা নীতি' : 'Privacy Policy',
                subtitle: 'How Rokkha collects, stores & deletes data',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const PrivacyPolicyPage()),
                ),
              ),
              const Divider(height: 1),
              _SettingsTile(
                icon: Icons.admin_panel_settings_outlined,
                title: isBn
                    ? 'অ্যাপ অনুমতি ও কারণ'
                    : 'App Permissions & Why We Need Them',
                subtitle: 'Location, sensors, camera, media & settings',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const AppPermissionsPage()),
                ),
              ),
            ],
          ),
        ),
        if (loggedIn) ...[
          const SizedBox(height: 16),
          _SectionHeader(isBn ? 'অ্যাকাউন্ট ও নিরাপত্তা' : 'Account & Security'),
          Card(
            child: _SettingsTile(
              icon: Icons.security_outlined,
              title: 'Password, Sessions & Account Deletion',
              subtitle: 'Change password, active devices, log out, delete',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                    builder: (_) => const AccountSecurityPage()),
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        _SectionHeader(isBn ? 'সহায়তা ও তথ্য' : 'Help & Support'),
        Card(
          child: _SettingsTile(
            icon: Icons.help_outline_rounded,
            title: isBn ? 'রক্ষা সম্পর্কে ও সহায়তা' : 'About Rokkha & Support',
            subtitle: 'Contact support, report a problem • v1.0.0+1',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                  builder: (_) => const AboutRokkhaPage()),
            ),
          ),
        ),
        if (loggedIn) ...[
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: RokkhaColors.dangerAccent,
                backgroundColor: RokkhaColors.dangerSoft,
                side: const BorderSide(color: RokkhaColors.dangerAccent),
                shape: const StadiumBorder(),
              ),
              icon: const Icon(Icons.logout_rounded),
              label: Text(
                isBn ? 'লগ আউট' : 'Log Out',
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text(isBn ? 'লগ আউট করবেন?' : 'Log out of Rokkha?'),
                    content: Text(
                      isBn
                          ? 'আপনি যেকোনো সময় পুনরায় সাইন ইন করতে পারবেন।'
                          : 'You can sign back in anytime with your account.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text(isBn ? 'বাতিল' : 'Cancel'),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: RokkhaColors.dangerAccent,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text(isBn ? 'লগ আউট' : 'Log Out'),
                      ),
                    ],
                  ),
                );
                if (confirmed == true && mounted) {
                  final nav = Navigator.of(context);
                  await state.logout();
                  nav.popUntil((route) => route.isFirst);
                }
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w800,
          color: RokkhaColors.forestDeep,
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.iconBg = RokkhaColors.brandSoft,
    this.iconColor = RokkhaColors.forestDeep,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color iconBg;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: iconBg,
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 12, color: RokkhaColors.muted),
      ),
      trailing: const Icon(Icons.chevron_right, color: RokkhaColors.muted),
      onTap: onTap,
    );
  }
}
