import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../data/models/auth.dart';
import '../../data/services/shake_sos_service.dart';
import '../../state/app_state.dart';

class ShakeSosSettingsPage extends StatefulWidget {
  const ShakeSosSettingsPage({super.key});

  @override
  State<ShakeSosSettingsPage> createState() => _ShakeSosSettingsPageState();
}

class _ShakeSosSettingsPageState extends State<ShakeSosSettingsPage> {
  ShakeSosService? _testService;
  bool _testing = false;
  bool _testTriggered = false;
  bool _androidServiceRunning = false;
  bool _androidNotifGranted = true;
  bool _batteryUnrestricted = false;

  @override
  void initState() {
    super.initState();
    _refreshAndroidStatus();
  }

  Future<void> _refreshAndroidStatus() async {
    if (kIsWeb || !Platform.isAndroid) return;
    final bridge = context.read<AppState>().sosBridge;
    final running = await bridge.isAndroidServiceRunning();
    final notif = await bridge.hasAndroidNotificationPermission();
    final battery = await bridge.isIgnoringBatteryOptimizations();
    if (mounted) {
      setState(() {
        _androidServiceRunning = running;
        _androidNotifGranted = notif;
        _batteryUnrestricted = battery;
      });
    }
  }

  Future<void> _toggleAndroidBg(AppState state, bool enable) async {
    if (enable) {
      final hasNotif =
          await state.sosBridge.hasAndroidNotificationPermission();
      if (!hasNotif) {
        await state.sosBridge.requestAndroidNotificationPermission();
      }
    }
    await state.setAndroidBgShakeEnabled(enable);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await _refreshAndroidStatus();
  }

  @override
  void dispose() {
    _testService?.stopListening();
    super.dispose();
  }

  void _toggleTest(AppState state) {
    if (_testing) {
      _testService?.stopListening();
      setState(() {
        _testing = false;
        _testTriggered = false;
      });
      return;
    }
    final svc = ShakeSosService(threshold: state.shakeThreshold);
    setState(() {
      _testService = svc;
      _testing = true;
      _testTriggered = false;
    });
    svc.startListening(() {
      svc.stopListening();
      if (mounted) {
        setState(() {
          _testing = false;
          _testTriggered = true;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isBn = state.isBn;
    return Scaffold(
      backgroundColor: RokkhaColors.page,
      appBar: AppBar(
        backgroundColor: RokkhaColors.forestDeep,
        foregroundColor: Colors.white,
        title: Text(isBn ? 'ঝাঁকি দিয়ে SOS' : 'Shake-to-SOS'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Card(
            child: SwitchListTile(
              activeThumbColor: RokkhaColors.brand,
              title: Text(
                isBn ? 'Shake-to-SOS চালু করুন' : 'Enable In-App Shake-to-SOS',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                isBn
                    ? 'অ্যাপ খোলা অবস্থায় দ্রুত ৩ বার ঝাঁকালে SOS কাউন্টডাউন শুরু হবে।'
                    : 'Shake your phone 3 times quickly while Rokkha is open to start the SOS countdown.',
              ),
              value: state.isShakeEnabled,
              onChanged: (v) => state.updateShakeSetting(v),
            ),
          ),
          if (!kIsWeb && Platform.isAndroid) ...[
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    activeThumbColor: RokkhaColors.brand,
                    title: const Text(
                      'Background Shake-to-SOS (Android)',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      _androidServiceRunning
                          ? 'Foreground protection service is RUNNING with persistent notification.'
                          : 'Runs a persistent notification service so shake detection works while locked or in background (uses moderate battery; stops if force-stopped).',
                    ),
                    value: state.isBgShakeEnabled,
                    onChanged: (v) => _toggleAndroidBg(state, v),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(
                      _androidNotifGranted
                          ? Icons.notifications_active_outlined
                          : Icons.notifications_off_outlined,
                      color: _androidNotifGranted
                          ? RokkhaColors.brand
                          : RokkhaColors.dangerAccent,
                    ),
                    title: const Text('Notification Permission'),
                    subtitle: Text(_androidNotifGranted
                        ? 'Granted (required for persistent protection & countdown)'
                        : 'Denied — tap to grant'),
                    trailing: _androidNotifGranted
                        ? null
                        : TextButton(
                            onPressed: () async {
                              await state.sosBridge
                                  .requestAndroidNotificationPermission();
                              await _refreshAndroidStatus();
                            },
                            child: const Text('Allow'),
                          ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(
                      _batteryUnrestricted
                          ? Icons.battery_charging_full_rounded
                          : Icons.battery_alert_outlined,
                      color: _batteryUnrestricted
                          ? RokkhaColors.brand
                          : Colors.orange.shade700,
                    ),
                    title: const Text('Battery Optimization'),
                    subtitle: Text(_batteryUnrestricted
                        ? 'Unrestricted (recommended for background SOS)'
                        : 'Restricted — some phones pause background sensors'),
                    trailing: TextButton(
                      onPressed: () async {
                        await state.sosBridge.openBatteryOptimizationSettings();
                        await _refreshAndroidStatus();
                      },
                      child: const Text('Settings'),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (!kIsWeb && Platform.isIOS) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      'Out-of-App SOS on iPhone (iOS)',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: RokkhaColors.forestDeep,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Apple iOS does not allow continuous background shake monitoring while locked or suspended. Use these instant Apple-supported triggers instead:',
                      style: TextStyle(fontSize: 12.5, color: RokkhaColors.muted),
                    ),
                    SizedBox(height: 10),
                    Text(
                      '• Home Screen SOS Widget: Long-press Home Screen → tap + → search "Rokkha" → add Small or Medium SOS widget.',
                      style: TextStyle(fontSize: 12.5, height: 1.4),
                    ),
                    SizedBox(height: 6),
                    Text(
                      '• Lock Screen SOS Widget: Long-press Lock Screen → Customize → Lock Screen → add Rokkha SOS widget.',
                      style: TextStyle(fontSize: 12.5, height: 1.4),
                    ),
                    SizedBox(height: 6),
                    Text(
                      '• Siri SOS: Say "Hey Siri, Trigger Rokkha SOS" or "I need emergency help in Rokkha".',
                      style: TextStyle(fontSize: 12.5, height: 1.4),
                    ),
                    SizedBox(height: 10),
                    Text(
                      'Back Tap SOS Setup (iOS Settings):',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: RokkhaColors.forestDeep,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      '1. Open iPhone Settings\n2. Go to Accessibility\n3. Select Touch\n4. Select Back Tap\n5. Choose Double Tap or Triple Tap\n6. Select "Trigger Rokkha SOS" under Shortcuts',
                      style: TextStyle(fontSize: 12.5, height: 1.4),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isBn ? 'সংবেদনশীলতা (Sensitivity)' : 'Shake Sensitivity',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: RokkhaColors.forestDeep,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'low', label: Text('Low')),
                      ButtonSegment(value: 'medium', label: Text('Medium')),
                      ButtonSegment(value: 'high', label: Text('High')),
                    ],
                    selected: {state.shakeSensitivity},
                    onSelectionChanged: (s) {
                      state.updateShakeSensitivity(s.first);
                      _testService?.threshold = state.shakeThreshold;
                    },
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isBn ? 'SOS কাউন্টডাউন সময়' : 'SOS Countdown Duration',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: RokkhaColors.forestDeep,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 3, label: Text('3s')),
                      ButtonSegment(value: 5, label: Text('5s')),
                      ButtonSegment(value: 10, label: Text('10s')),
                    ],
                    selected: {state.sosCountdownSeconds},
                    onSelectionChanged: (s) =>
                        state.updateSosCountdownSeconds(s.first),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isBn
                        ? 'আসল SOS না পাঠিয়ে পরীক্ষা করুন'
                        : 'Test Shake Detection (Safe Mode)',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: RokkhaColors.forestDeep,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Tests your accelerometer threshold locally without alerting family or rescuers.',
                    style: TextStyle(fontSize: 12.5, color: RokkhaColors.muted),
                  ),
                  const SizedBox(height: 12),
                  if (_testTriggered)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: RokkhaColors.brandSoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: RokkhaColors.brand),
                      ),
                      child: const Text(
                        'Shake detected! No real SOS was sent.',
                        style: TextStyle(
                          color: RokkhaColors.forestDeep,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ElevatedButton.icon(
                    onPressed: () => _toggleTest(state),
                    icon: Icon(
                        _testing ? Icons.stop_rounded : Icons.vibration_rounded),
                    label: Text(_testing
                        ? 'Listening... Shake phone 3 times (Tap to stop)'
                        : 'Test Shake Detection'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: RokkhaColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: RokkhaColors.border),
            ),
            child: const Text(
              'How it works: Rokkha reads foreground accelerometer motion while the app is open. Three qualifying shakes within 3 seconds start the same SOS countdown as the red SOS button, giving you time to cancel before any alert is sent.',
              style: TextStyle(
                fontSize: 12.5,
                color: RokkhaColors.muted,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class EmergencyContactsPage extends StatefulWidget {
  const EmergencyContactsPage({super.key});

  @override
  State<EmergencyContactsPage> createState() => _EmergencyContactsPageState();
}

class _EmergencyContactsPageState extends State<EmergencyContactsPage> {
  bool _saving = false;

  Future<void> _addOrEditContact(
    AppState state, {
    int? editIndex,
    EmergencyContact? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final relCtrl = TextEditingController(text: existing?.relation ?? '');
    String? err;

    final result = await showDialog<EmergencyContact>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: RokkhaColors.surface,
          title: Text(editIndex == null
              ? 'Add Trusted Contact'
              : 'Edit Trusted Contact'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (err != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    err!,
                    style: const TextStyle(
                      color: RokkhaColors.dangerAccent,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Full Name *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone Number *',
                  hintText: '+8801XXXXXXXXX',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: relCtrl,
                decoration: const InputDecoration(
                  labelText: 'Relation (optional)',
                  hintText: 'e.g. Mother, Brother',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final name = nameCtrl.text.trim();
                final phone = phoneCtrl.text
                    .trim()
                    .replaceAll(RegExp(r'[^0-9+]'), '');
                if (name.isEmpty) {
                  setDialogState(() => err = 'Name is required.');
                  return;
                }
                if (phone.length < 6) {
                  setDialogState(() => err = 'Enter a valid phone number.');
                  return;
                }
                Navigator.pop(
                  ctx,
                  EmergencyContact(
                    name: name,
                    phone: phone,
                    relation: relCtrl.text.trim().isEmpty
                        ? null
                        : relCtrl.text.trim(),
                  ),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (result == null) return;

    final list = List<EmergencyContact>.from(
      state.currentUser?.emergencyContacts ?? const [],
    );
    if (editIndex != null) {
      list[editIndex] = result;
    } else {
      list.add(result);
    }

    setState(() => _saving = true);
    try {
      await state.updateProfile(emergencyContacts: list);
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
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _removeContact(AppState state, int index) async {
    final list = List<EmergencyContact>.from(
      state.currentUser?.emergencyContacts ?? const [],
    );
    list.removeAt(index);
    setState(() => _saving = true);
    try {
      await state.updateProfile(emergencyContacts: list);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final contacts = state.currentUser?.emergencyContacts ?? const [];
    return Scaffold(
      backgroundColor: RokkhaColors.page,
      appBar: AppBar(
        backgroundColor: RokkhaColors.forestDeep,
        foregroundColor: Colors.white,
        title: const Text('Emergency Contacts'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: RokkhaColors.forestDeep,
        foregroundColor: Colors.white,
        onPressed: _saving ? null : () => _addOrEditContact(state),
        icon: const Icon(Icons.person_add_alt_1_outlined),
        label: const Text('Add Contact'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: RokkhaColors.brandSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: RokkhaColors.border),
            ),
            child: const Text(
              'Who receives alerts: Active SOS notifications are sent immediately to your Rokkha Family Groups and rescue coordinators. Trusted contacts listed here are stored in your emergency profile for quick reference and responder coordination.',
              style: TextStyle(
                fontSize: 12.5,
                color: RokkhaColors.forestDeep,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (contacts.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'No trusted emergency contacts added yet.',
                  style: TextStyle(color: RokkhaColors.muted),
                ),
              ),
            )
          else
            for (var i = 0; i < contacts.length; i++)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: RokkhaColors.brandSoft,
                    child: Icon(Icons.contact_phone_outlined,
                        color: RokkhaColors.forestDeep),
                  ),
                  title: Text(
                    contacts[i].name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    contacts[i].relation != null
                        ? '${contacts[i].phone} • ${contacts[i].relation}'
                        : contacts[i].phone,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 20),
                        onPressed: _saving
                            ? null
                            : () => _addOrEditContact(
                                  state,
                                  editIndex: i,
                                  existing: contacts[i],
                                ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            size: 20, color: RokkhaColors.dangerAccent),
                        onPressed:
                            _saving ? null : () => _removeContact(state, i),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class MedicalProfilePage extends StatefulWidget {
  const MedicalProfilePage({super.key});

  @override
  State<MedicalProfilePage> createState() => _MedicalProfilePageState();
}

class _MedicalProfilePageState extends State<MedicalProfilePage> {
  static const _bloodGroups = [
    '',
    'A+',
    'A-',
    'B+',
    'B-',
    'O+',
    'O-',
    'AB+',
    'AB-',
  ];

  late String _bloodGroup;
  late TextEditingController _notesCtrl;
  late TextEditingController _assistCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final med = context.read<AppState>().currentUser?.medicalProfile;
    _bloodGroup = med?.bloodGroup ?? '';
    _notesCtrl = TextEditingController(text: med?.medicalNotes ?? '');
    _assistCtrl = TextEditingController(text: med?.assistanceNeeds ?? '');
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    _assistCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await context.read<AppState>().updateProfile(
            medicalProfile: MedicalProfile(
              bloodGroup: _bloodGroup.isEmpty ? null : _bloodGroup,
              medicalNotes:
                  _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
              assistanceNeeds: _assistCtrl.text.trim().isEmpty
                  ? null
                  : _assistCtrl.text.trim(),
            ),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Emergency medical profile saved')),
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
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RokkhaColors.page,
      appBar: AppBar(
        backgroundColor: RokkhaColors.forestDeep,
        foregroundColor: Colors.white,
        title: const Text('Emergency Medical Profile'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: RokkhaColors.dangerSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: RokkhaColors.dangerAccent.withAlpha(100)),
            ),
            child: const Text(
              'Sensitive Information: All fields here are optional. This information is restricted to your account and authorized emergency/SOS workflows.',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: RokkhaColors.dangerAccent,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _bloodGroups.contains(_bloodGroup)
                        ? _bloodGroup
                        : '',
                    decoration: const InputDecoration(labelText: 'Blood Group'),
                    items: _bloodGroups
                        .map((bg) => DropdownMenuItem(
                              value: bg,
                              child: Text(bg.isEmpty ? 'Not specified' : bg),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() => _bloodGroup = v ?? ''),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _notesCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Important Medical Information',
                      hintText: 'Allergies, chronic conditions, medications...',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _assistCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Accessibility / Assistance Requirements',
                      hintText: 'Wheelchair, visual/hearing aid, elderly care...',
                    ),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('Save Medical Profile'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class LocationSharingSettingsPage extends StatefulWidget {
  const LocationSharingSettingsPage({super.key});

  @override
  State<LocationSharingSettingsPage> createState() =>
      _LocationSharingSettingsPageState();
}

class _LocationSharingSettingsPageState
    extends State<LocationSharingSettingsPage> {
  LocationPermission? _perm;
  bool _savingHome = false;

  @override
  void initState() {
    super.initState();
    _checkPerm();
  }

  Future<void> _checkPerm() async {
    try {
      final p = await Geolocator.checkPermission();
      if (mounted) setState(() => _perm = p);
    } catch (_) {}
  }

  Future<void> _saveCurrentAsHome(AppState state) async {
    setState(() => _savingHome = true);
    try {
      final loc = await state.location.getCurrentLocation();
      await state.saveHomeLocation(lng: loc.lng, lat: loc.lat, label: 'My Home');
      await _checkPerm();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Home location saved')),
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
      if (mounted) setState(() => _savingHome = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final user = state.currentUser;
    return Scaffold(
      backgroundColor: RokkhaColors.page,
      appBar: AppBar(
        backgroundColor: RokkhaColors.forestDeep,
        foregroundColor: Colors.white,
        title: const Text('Location Sharing'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Card(
            child: SwitchListTile(
              activeThumbColor: RokkhaColors.brand,
              title: const Text(
                'Share Location During SOS & Flood Checks',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Foreground only. Rokkha never tracks your location in the background.',
              ),
              value: state.locationSharingEnabled,
              onChanged: (v) => state.updateLocationSharingEnabled(v),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'System Permission: ${_perm?.name ?? 'Unknown'}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: RokkhaColors.forestDeep,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (user?.lat != null && user?.lng != null)
                    Text(
                      'Saved Home: ${user?.locationLabel ?? 'Home'} (${user!.lat!.toStringAsFixed(4)}, ${user.lng!.toStringAsFixed(4)})',
                      style: const TextStyle(
                          fontSize: 12.5, color: RokkhaColors.muted),
                    ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _savingHome || !state.locationSharingEnabled
                        ? null
                        : () => _saveCurrentAsHome(state),
                    icon: const Icon(Icons.my_location),
                    label: Text(_savingHome
                        ? 'Getting GPS...'
                        : 'Save Current GPS as Home'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: Geolocator.openAppSettings,
                    icon: const Icon(Icons.settings_outlined),
                    label: const Text('Open System Location Settings'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class NotificationsSettingsPage extends StatelessWidget {
  const NotificationsSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      backgroundColor: RokkhaColors.page,
      appBar: AppBar(
        backgroundColor: RokkhaColors.forestDeep,
        foregroundColor: Colors.white,
        title: const Text('Emergency Notifications'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: RokkhaColors.brandSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: RokkhaColors.border),
            ),
            child: const Text(
              'Critical SOS activation and in-app emergency banners remain active regardless of category preferences. Note: background push delivery requires FCM/APNs setup.',
              style: TextStyle(
                fontSize: 12.5,
                color: RokkhaColors.forestDeep,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  activeThumbColor: RokkhaColors.brand,
                  title: const Text('Flood Warnings'),
                  subtitle: const Text('District Watch & Alert level updates'),
                  value: state.notifFloodWarnings,
                  onChanged: (v) => state.updateNotificationPref('flood', v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  activeThumbColor: RokkhaColors.brand,
                  title: const Text('Family SOS Alerts'),
                  subtitle: const Text('Immediate alerts when family triggers SOS'),
                  value: state.notifFamilySos,
                  onChanged: (v) => state.updateNotificationPref('sos', v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  activeThumbColor: RokkhaColors.brand,
                  title: const Text('Rescue & Emergency Updates'),
                  subtitle: const Text('Help request status & shelter updates'),
                  value: state.notifRescueUpdates,
                  onChanged: (v) => state.updateNotificationPref('rescue', v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  activeThumbColor: RokkhaColors.brand,
                  title: const Text('Community Safety Notifications'),
                  subtitle: const Text('Official advisories and announcements'),
                  value: state.notifCommunitySafety,
                  onChanged: (v) =>
                      state.updateNotificationPref('community', v),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AccountSecurityPage extends StatefulWidget {
  const AccountSecurityPage({super.key});

  @override
  State<AccountSecurityPage> createState() => _AccountSecurityPageState();
}

class _AccountSecurityPageState extends State<AccountSecurityPage> {
  List<UserSessionItem> _sessions = const [];
  bool _loadingSessions = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadSessions();
  }

  Future<void> _loadSessions() async {
    setState(() => _loadingSessions = true);
    try {
      final list = await context.read<AppState>().listSessions();
      if (mounted) setState(() => _sessions = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingSessions = false);
    }
  }

  Future<void> _changePassword() async {
    final curCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    String? err;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: RokkhaColors.surface,
          title: const Text('Change Password'),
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
                controller: curCtrl,
                obscureText: true,
                decoration:
                    const InputDecoration(labelText: 'Current Password'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: newCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                    labelText: 'New Password (min 8 chars)'),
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
                if (newCtrl.text.length < 8) {
                  setDialogState(
                      () => err = 'New password must be at least 8 characters.');
                  return;
                }
                try {
                  await context.read<AppState>().changePassword(
                        currentPassword: curCtrl.text,
                        newPassword: newCtrl.text,
                      );
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  setDialogState(() => err = e.toString());
                }
              },
              child: const Text('Update'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password updated')),
      );
    }
  }

  Future<void> _revokeOthers() async {
    setState(() => _busy = true);
    try {
      final count = await context.read<AppState>().revokeOtherSessions();
      await _loadSessions();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Logged out from $count other session(s)')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: RokkhaColors.surface,
        title: const Text('Delete Account?'),
        content: const Text(
          'This permanently deletes your Rokkha profile, saved location, emergency contacts, medical profile, and active sessions. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: RokkhaColors.dangerAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await context.read<AppState>().deleteAccount();
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: RokkhaColors.dangerAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      backgroundColor: RokkhaColors.page,
      appBar: AppBar(
        backgroundColor: RokkhaColors.forestDeep,
        foregroundColor: Colors.white,
        title: const Text('Account & Security'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  leading:
                      const Icon(Icons.lock_outline, color: RokkhaColors.forest),
                  title: const Text('Change Password'),
                  subtitle: const Text('Update your login password'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _busy ? null : _changePassword,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.devices_other_outlined,
                      color: RokkhaColors.forest),
                  title: const Text('Log Out from Other Devices'),
                  subtitle: const Text('Revoke all sessions except this one'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _busy ? null : _revokeOthers,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Active Sessions',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: RokkhaColors.forestDeep,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: _loadingSessions
                ? const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : _sessions.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No active sessions found.'),
                      )
                    : Column(
                        children: [
                          for (var i = 0; i < _sessions.length; i++) ...[
                            if (i > 0) const Divider(height: 1),
                            ListTile(
                              leading: Icon(
                                _sessions[i].isCurrent
                                    ? Icons.smartphone_rounded
                                    : Icons.devices_outlined,
                                color: _sessions[i].isCurrent
                                    ? RokkhaColors.brand
                                    : RokkhaColors.muted,
                              ),
                              title: Text(
                                _sessions[i].isCurrent
                                    ? 'This Device (Current)'
                                    : 'Session ${_sessions[i].id}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text(
                                'Signed in: ${_formatIso(_sessions[i].createdAt)}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ],
                      ),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: _busy
                ? null
                : () async {
                    await state.logout();
                    if (context.mounted) Navigator.of(context).pop();
                  },
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Log Out'),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: RokkhaColors.dangerAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: _busy ? null : _confirmDeleteAccount,
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text('Delete Account'),
          ),
        ],
      ),
    );
  }

  String _formatIso(String raw) {
    final dt = DateTime.tryParse(raw);
    if (dt == null) return raw;
    return DateFormat('d MMM yyyy, h:mm a').format(dt.toLocal());
  }
}
