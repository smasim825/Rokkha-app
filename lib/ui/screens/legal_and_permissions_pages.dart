import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../state/app_state.dart';

class TermsConditionsPage extends StatelessWidget {
  const TermsConditionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isBn = context.watch<AppState>().isBn;
    return Scaffold(
      backgroundColor: RokkhaColors.page,
      appBar: AppBar(
        backgroundColor: RokkhaColors.forestDeep,
        foregroundColor: Colors.white,
        title: Text(isBn ? 'শর্তাবলী' : 'Terms & Conditions'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: const [
          _PolicySection(
            title: '1. Purpose of Rokkha',
            body:
                'Rokkha ("Climate Shield") provides district-level flood forecasts, interactive flood-risk maps, emergency shelter lookup, family coordination chat, and SOS alerting to help communities prepare for and respond to floods in Bangladesh.',
          ),
          _PolicySection(
            title: '2. User Responsibilities',
            body:
                'You are responsible for keeping your account credentials secure, providing accurate contact and emergency information, and verifying local conditions before making evacuation decisions.',
          ),
          _PolicySection(
            title: '3. Community Reporting Rules',
            body:
                'Any flood reports, photos, or location descriptions submitted through Rokkha must be truthful and relevant to public safety. False, misleading, abusive, or spam submissions are prohibited and may result in account suspension.',
          ),
          _PolicySection(
            title: '4. SOS Usage & Misuse',
            body:
                'The SOS feature is intended solely for genuine emergencies. Repeated false or prank SOS activations waste responder and family attention and may lead to restriction or suspension of your account.',
          ),
          _PolicySection(
            title: '5. Family & Emergency Communication',
            body:
                'Family chat and SOS notifications depend on active internet connectivity and third-party messaging services. Always keep backup communication methods (such as calling 999) available during severe weather.',
          ),
          _PolicySection(
            title: '6. Limitations of Flood Predictions & Automated Alerts',
            body:
                'AI flood forecasts are probabilistic estimates at the district level based on available hydrological and weather data. They cannot guarantee exact water levels at a specific building, street, or household.',
          ),
          _PolicySection(
            title: '7. No Guarantee of Rescue or Emergency Response',
            body:
                'Rokkha is a coordination and information tool, not a government dispatch center. Activating SOS or submitting a help request does not guarantee immediate rescue or response from authorities or volunteers.',
          ),
          _PolicySection(
            title: '8. Liability & Safety Disclaimer',
            body:
                'To the fullest extent permitted by law, Rokkha and its contributors are not liable for damages, delays, or losses arising from reliance on forecasts, map layers, or network-dependent alerts. Always follow official instructions from FFWC, local administration, and emergency services (999).',
          ),
        ],
      ),
    );
  }
}

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isBn = context.watch<AppState>().isBn;
    return Scaffold(
      backgroundColor: RokkhaColors.page,
      appBar: AppBar(
        backgroundColor: RokkhaColors.forestDeep,
        foregroundColor: Colors.white,
        title: Text(isBn ? 'গোপনীয়তা নীতি' : 'Privacy Policy'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: const [
          _PolicySection(
            title: '1. Personal Data Collected',
            body:
                'Rokkha collects the information you provide when creating or updating an account: full name, email address, phone number, optional profile photo, optional saved home location, optional emergency contacts, and optional emergency medical profile.',
          ),
          _PolicySection(
            title: '2. Why Data Is Collected',
            body:
                'Your data is used strictly to authenticate your account, show localized flood risk for your saved area, coordinate family groups and emergency chat, and share your last known location with your family or responders when you trigger SOS.',
          ),
          _PolicySection(
            title: '3. Location & Emergency Information',
            body:
                'Rokkha reads your GPS location only in the foreground when you check flood risk, save your home location, share location in chat, or activate SOS. Rokkha does not continuously track your location in the background.',
          ),
          _PolicySection(
            title: '4. Community Reports & Uploaded Media',
            body:
                'Photos you share in family chat or emergency requests are uploaded to the messaging/media service (Stream Chat) so group members can view them. Do not upload sensitive third-party documents without consent.',
          ),
          _PolicySection(
            title: '5. Data Storage & Sharing',
            body:
                'Account profiles, family memberships, and SOS records are stored in our MongoDB backend. Authentication may also use Supabase Auth, and real-time chat uses Stream Chat. We do not sell your personal data to advertisers. [Owner confirmation needed for final production data-hosting region and retention schedule.]',
          ),
          _PolicySection(
            title: '6. Retention & Deletion',
            body:
                'Your account data is retained while your account remains active. When you use "Delete Account" in Account & Security, your user profile and active login sessions are deleted from the backend. [Owner confirmation needed on archival retention window for historical SOS audit logs.]',
          ),
          _PolicySection(
            title: '7. Your Rights',
            body:
                'You can view, update, or remove your profile details, emergency contacts, medical profile, and saved location at any time, or permanently delete your account from Account & Security.',
          ),
        ],
      ),
    );
  }
}

class AppPermissionsPage extends StatefulWidget {
  const AppPermissionsPage({super.key});

  @override
  State<AppPermissionsPage> createState() => _AppPermissionsPageState();
}

class _AppPermissionsPageState extends State<AppPermissionsPage> {
  LocationPermission? _locPerm;
  bool _locServiceEnabled = true;

  @override
  void initState() {
    super.initState();
    _checkLocationStatus();
  }

  Future<void> _checkLocationStatus() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      final perm = await Geolocator.checkPermission();
      if (mounted) {
        setState(() {
          _locServiceEnabled = enabled;
          _locPerm = perm;
        });
      }
    } catch (_) {}
  }

  Future<void> _requestOrOpenLocation() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      } else if (perm == LocationPermission.deniedForever) {
        await Geolocator.openAppSettings();
      }
      await _checkLocationStatus();
    } catch (_) {}
  }

  String _locStatusText() {
    if (!_locServiceEnabled) return 'Location Services Off';
    return switch (_locPerm) {
      LocationPermission.always => 'Allowed (Always)',
      LocationPermission.whileInUse => 'Allowed (While Using App)',
      LocationPermission.denied => 'Denied (Tap to allow)',
      LocationPermission.deniedForever => 'Permanently Denied (Open Settings)',
      _ => 'Not Checked',
    };
  }

  @override
  Widget build(BuildContext context) {
    final isBn = context.watch<AppState>().isBn;
    return Scaffold(
      backgroundColor: RokkhaColors.page,
      appBar: AppBar(
        backgroundColor: RokkhaColors.forestDeep,
        foregroundColor: Colors.white,
        title: Text(
          isBn ? 'অ্যাপ অনুমতি ও কারণ' : 'App Permissions & Why We Need Them',
        ),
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
            child: Text(
              isBn
                  ? 'রক্ষা কেবল প্রয়োজনীয় ফিচার ব্যবহারের সময়ই অনুমতি চায়। কোনো গোপন ব্যাকগ্রাউন্ড ট্র্যাকিং বা অডিও রেকর্ডিং করা হয় না।'
                  : 'Rokkha requests permissions only when you use the related feature. Rokkha never records audio continuously, never tracks you in the background, and never reads your phone contacts.',
              style: const TextStyle(
                fontSize: 13,
                color: RokkhaColors.forestDeep,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 14),
          _PermissionCard(
            icon: Icons.location_on_outlined,
            title: 'Location (GPS)',
            requirement: 'Required for SOS & local flood check • Foreground only',
            purpose:
                'Used to check flood risk at your spot, find nearby shelters, share your pin in family chat, and attach coordinates to SOS alerts.',
            statusText: _locStatusText(),
            onAction: _requestOrOpenLocation,
            actionLabel: _locPerm == LocationPermission.deniedForever
                ? 'Open Settings'
                : 'Check / Allow',
          ),
          const _PermissionCard(
            icon: Icons.vibration_rounded,
            title: 'Motion Sensors (Accelerometer)',
            requirement: 'Optional (if Shake-to-SOS enabled) • Foreground only',
            purpose:
                'Detects 3 quick shakes while Rokkha is open to start the SOS countdown automatically.',
            statusText: 'Active only while app is open',
          ),
          _PermissionCard(
            icon: Icons.notifications_outlined,
            title: 'Notifications',
            requirement: 'Optional • Alerts & Family SOS',
            purpose:
                'Used for flood warnings, family SOS alerts, and emergency updates.',
            statusText: 'Managed in System Settings',
            onAction: Geolocator.openAppSettings,
            actionLabel: 'System Settings',
          ),
          _PermissionCard(
            icon: Icons.camera_alt_outlined,
            title: 'Camera',
            requirement: 'Optional • Foreground only',
            purpose:
                'Used only when you tap Camera in family chat to capture flood evidence or photos.',
            statusText: 'Requested when taking a photo',
            onAction: Geolocator.openAppSettings,
            actionLabel: 'System Settings',
          ),
          _PermissionCard(
            icon: Icons.photo_library_outlined,
            title: 'Photos & Media',
            requirement: 'Optional • Foreground only',
            purpose:
                'Used only when you choose an image from your gallery for chat, group photo, or profile picture.',
            statusText: 'Requested when picking a photo',
            onAction: Geolocator.openAppSettings,
            actionLabel: 'System Settings',
          ),
          _PermissionCard(
            icon: Icons.mic_none_outlined,
            title: 'Microphone',
            requirement: 'Optional • Foreground only',
            purpose:
                'Declared for optional voice messages in chat; Rokkha never listens or records audio in the background.',
            statusText: 'Requested only if recording voice',
            onAction: Geolocator.openAppSettings,
            actionLabel: 'System Settings',
          ),
          const _PermissionCard(
            icon: Icons.phone_outlined,
            title: 'Phone Dialer',
            requirement: 'Optional • Opens system dialer only',
            purpose:
                'Opens your phone dialer when you tap 999, 1090, or 333. Rokkha cannot place calls silently or read your call logs/contacts.',
            statusText: 'No special runtime permission required',
          ),
        ],
      ),
    );
  }
}

class AboutRokkhaPage extends StatelessWidget {
  const AboutRokkhaPage({super.key});

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBn = context.watch<AppState>().isBn;
    return Scaffold(
      backgroundColor: RokkhaColors.page,
      appBar: AppBar(
        backgroundColor: RokkhaColors.forestDeep,
        foregroundColor: Colors.white,
        title: Text(isBn ? 'রক্ষা সম্পর্কে' : 'About Rokkha'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: RokkhaColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: RokkhaColors.border),
            ),
            child: Column(
              children: [
                Image.asset('assets/images/logo.png', height: 42),
                const SizedBox(height: 12),
                const Text(
                  'Rokkha — Climate Shield',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: RokkhaColors.forestDeep,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Version 1.0.0+1',
                  style: TextStyle(fontSize: 13, color: RokkhaColors.muted),
                ),
                const SizedBox(height: 12),
                const Text(
                  'AI-powered flood foresight, shelter discovery, family coordination chat, and SOS alerting built for communities across Bangladesh.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: RokkhaColors.ink,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.public, color: RokkhaColors.forest),
                  title: const Text('FFWC Official Portal'),
                  subtitle: const Text('ffwc.gov.bd'),
                  trailing: const Icon(Icons.open_in_new, size: 18),
                  onTap: () => _openUrl('https://www.ffwc.gov.bd/'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading:
                      const Icon(Icons.email_outlined, color: RokkhaColors.forest),
                  title: const Text('Contact Support'),
                  subtitle: const Text('support@rokkha.app'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openUrl('mailto:support@rokkha.app?subject=Rokkha%20Support'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.bug_report_outlined,
                      color: RokkhaColors.forest),
                  title: const Text('Report a Problem'),
                  subtitle: const Text('Send feedback or bug report'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openUrl('mailto:support@rokkha.app?subject=Rokkha%20Problem%20Report'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PolicySection extends StatelessWidget {
  const _PolicySection({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: RokkhaColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: RokkhaColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: RokkhaColors.forestDeep,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: const TextStyle(
              fontSize: 13,
              color: RokkhaColors.ink,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.requirement,
    required this.purpose,
    required this.statusText,
    this.onAction,
    this.actionLabel,
  });

  final IconData icon;
  final String title;
  final String requirement;
  final String purpose;
  final String statusText;
  final VoidCallback? onAction;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: RokkhaColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: RokkhaColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: RokkhaColors.brandSoft,
                child: Icon(icon, size: 19, color: RokkhaColors.forestDeep),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: RokkhaColors.forestDeep,
                      ),
                    ),
                    Text(
                      requirement,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: RokkhaColors.brandStrong,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            purpose,
            style: const TextStyle(
              fontSize: 12.5,
              color: RokkhaColors.ink,
              height: 1.38,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  statusText,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: RokkhaColors.muted,
                  ),
                ),
              ),
              if (onAction != null && actionLabel != null)
                TextButton(
                  onPressed: onAction,
                  child: Text(actionLabel!),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
