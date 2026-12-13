import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/emergency_request.dart';
import '../../state/app_state.dart';
import '../widgets/common_widgets.dart';
import '../widgets/request_help_sheet.dart';
import '../widgets/sos_banner.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onOpenAccount});

  final VoidCallback onOpenAccount;

  Future<void> _dial(String tel) async {
    final uri = Uri(scheme: 'tel', path: tel);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _sendOfflineSmsSos() async {
    final uri = Uri(
      scheme: 'sms',
      path: '+8801775987849',
      queryParameters: const {'body': 'SOS Rokkha Help Needed'},
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isBn = state.isBn;
    final predictions = state.predictions;
    final onAlert = predictions.where((p) => p.alertLevel == 'alert').length;
    final onWatch = predictions.where((p) => p.alertLevel == 'watch').length;

    return RefreshIndicator(
      color: RokkhaColors.forest,
      onRefresh: state.refreshDailyData,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          if (state.myActiveSos != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: ActiveSosEmergencyBanner(
                sos: state.myActiveSos!,
                isBusy: state.isSosBusy,
                isBn: isBn,
                onMarkSafe: () async {
                  final ok = await showConfirmSafeDialog(context, isBn: isBn);
                  if (!ok) return;
                  try {
                    await state.resolveMySos(state.myActiveSos!.id);
                    await state.markMyEmergencySafe();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(isBn
                              ? 'আপনাকে নিরাপদ হিসেবে চিহ্নিত করা হয়েছে।'
                              : 'Marked as safe. Emergency resolved.'),
                          backgroundColor: RokkhaColors.brand,
                        ),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Could not resolve SOS (kept active): $e'),
                          backgroundColor: RokkhaColors.dangerAccent,
                        ),
                      );
                    }
                  }
                },
              ),
            ),
          if ((state.myEmergencyRequestId != null ||
                  state.myEmergencyRequest != null) &&
              state.myActiveSos == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: _EmergencyRequestTrackerCard(
                request: state.myEmergencyRequest,
                isLoading: state.isEmergencyReqLoading,
                isBn: isBn,
                onRefresh: state.refreshMyEmergencyRequest,
                onMarkSafe: () async {
                  final ok = await showConfirmSafeDialog(context, isBn: isBn);
                  if (!ok) return;
                  await state.markMyEmergencySafe();
                },
              ),
            ),
          // ── 1. WEBSITE-MATCHED HERO SECTION ──
          Container(
            color: RokkhaColors.page,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Hero Carousel (hero.png + new wave illustration) with indicator dots
                _HeroCarouselCard(isBn: isBn),
                const SizedBox(height: 14),

                // Primary & Secondary CTAs
                Row(
                  children: [
                    Expanded(
                      child: Material(
                        color: RokkhaColors.forestDeep,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          onTap: () => showRequestHelpSheet(context),
                          borderRadius: BorderRadius.circular(16),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 13),
                            child: Row(
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withAlpha(28),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(Icons.shield_outlined,
                                      size: 16, color: Colors.white),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    isBn
                                        ? 'জরুরি প্রোটোকল'
                                        : 'Emergency Protocol',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const Icon(Icons.chevron_right,
                                    size: 18, color: Colors.white70),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Material(
                        color: RokkhaColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          onTap: () => state.setNavIndex(3),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 13),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: RokkhaColors.border),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: RokkhaColors.brandSoft,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                      Icons.apartment_rounded,
                                      size: 16,
                                      color: RokkhaColors.forestDeep),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    isBn ? 'আশ্রয় ও সহায়তা' : 'Shelters & Aid',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: RokkhaColors.forestDeep,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const Icon(Icons.chevron_right,
                                    size: 18, color: RokkhaColors.muted),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Today's Nationwide Situation Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: RokkhaColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: RokkhaColors.border),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0D173D32),
                        blurRadius: 10,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: RokkhaColors.page,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: RokkhaColors.border),
                        ),
                        child: const Icon(Icons.calendar_today_outlined,
                            size: 18, color: RokkhaColors.forestDeep),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${isBn ? "আজকের সার্বিক পরিস্থিতি" : "TODAY'S NATIONWIDE SITUATION"} • ${Formatters.formatDisplayDate(state.targetDate, isBn).toUpperCase()}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.35,
                                      color: RokkhaColors.muted,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: state.isBackendHealthy
                                        ? RokkhaColors.brand
                                        : RokkhaColors.amber,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: state.isLoadingForecast
                                      ? Text(
                                          isBn
                                              ? 'পূর্বাভাস লোড হচ্ছে…'
                                              : 'Loading forecast…',
                                          style: const TextStyle(
                                              fontSize: 12.5,
                                              color: RokkhaColors.muted),
                                        )
                                      : Wrap(
                                          spacing: 12,
                                          runSpacing: 4,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            _DotStat(
                                              color: RokkhaColors.riskAlert,
                                              count: Formatters.numStr(
                                                  onAlert, isBn),
                                              label: isBn ? 'সতর্কতা' : 'Alert',
                                            ),
                                            _DotStat(
                                              color: RokkhaColors.riskWatch,
                                              count: Formatters.numStr(
                                                  onWatch, isBn),
                                              label: isBn ? 'নজরদারি' : 'Watch',
                                            ),
                                          ],
                                        ),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: RokkhaColors.forestDeep,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 8),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: () => state.setNavIndex(1),
                                  child: Text(
                                    isBn
                                        ? 'মানচিত্রে দেখুন →'
                                        : 'View on Map →',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── 2. DATE STEPPER & ANNOUNCEMENTS ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: DateStepperBar(
              targetDate: state.targetDate,
              isBn: isBn,
              onChangeDate: state.setTargetDate,
            ),
          ),

          if (state.announcements.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                children: state.announcements.take(2).map((ann) {
                  return Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: RokkhaColors.warningSoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: RokkhaColors.amber),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ann.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: RokkhaColors.forest,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          ann.body,
                          style: const TextStyle(
                              fontSize: 13, color: RokkhaColors.ink),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),

          // ── 2b. BEFORE THE FLOOD — ESSENTIAL EQUIPMENT CHECKLIST ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: _EquipmentChecklistCard(isBn: isBn),
          ),

          // ── 3. IMMEDIATE EMERGENCY ACCESS (Verified Hotlines) ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: RokkhaColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: RokkhaColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.verified_user_outlined,
                          size: 16, color: RokkhaColors.brand),
                      const SizedBox(width: 6),
                      Text(
                        isBn
                            ? 'জরুরি সরকারি হটলাইন ও সেবা'
                            : 'IMMEDIATE EMERGENCY ACCESS',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          color: RokkhaColors.forestDeep,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _EmergencyHotlinesRow(
                    isBn: isBn,
                    onDial: _dial,
                  ),
                  const Divider(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      InkWell(
                        onTap: () => _openUrl('https://www.ffwc.gov.bd/'),
                        child: Text(
                          isBn
                              ? 'সরকারি: FFWC (ffwc.gov.bd) ↗'
                              : 'Official: FFWC (ffwc.gov.bd) ↗',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: RokkhaColors.forest,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => state.setNavIndex(3),
                        child: Text(
                          isBn ? 'সব হটলাইন →' : 'All Helplines →',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: RokkhaColors.brand,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // ── 4. OFFLINE SMS SOS SUPPORT ──
          Padding(
            padding: EdgeInsets.fromLTRB(
                16, 12, 16, 76 + MediaQuery.of(context).padding.bottom),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: RokkhaColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: RokkhaColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.sms_outlined,
                          size: 16, color: RokkhaColors.dangerAccent),
                      const SizedBox(width: 6),
                      Text(
                        isBn
                            ? 'অফলাইন এসওএস সাপোর্ট (এসএমএস)'
                            : 'OFFLINE SOS SUPPORT (SMS)',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          color: RokkhaColors.forestDeep,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isBn
                        ? 'ইন্টারনেট না থাকলে এই নম্বরে এসএমএস করুন — আমরা আপনার বার্তাটি পেয়ে এসওএস হিসেবে গণনা করব:'
                        : 'No internet? Message this Rokkha support number — we will receive your SMS and count it as an SOS:',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: RokkhaColors.muted,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: RokkhaColors.dangerSoft,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: RokkhaColors.dangerAccent.withAlpha(70)),
                          ),
                          child: const Text(
                            '+880 1775-987849',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: RokkhaColors.dangerAccent,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: RokkhaColors.forestDeep,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: _sendOfflineSmsSos,
                        icon: const Icon(Icons.message_outlined, size: 16),
                        label: Text(
                          isBn ? 'এসএমএস করুন' : 'Send SMS',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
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

class _DotStat extends StatelessWidget {
  const _DotStat({
    required this.color,
    required this.count,
    required this.label,
  });

  final Color color;
  final String count;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          '$count ',
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14,
            color: RokkhaColors.forestDeep,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: RokkhaColors.ink),
        ),
      ],
    );
  }
}

class _EmergencyHotlinesRow extends StatefulWidget {
  const _EmergencyHotlinesRow({
    required this.isBn,
    required this.onDial,
  });

  final bool isBn;
  final Future<void> Function(String tel) onDial;

  @override
  State<_EmergencyHotlinesRow> createState() => _EmergencyHotlinesRowState();
}

class _EmergencyHotlinesRowState extends State<_EmergencyHotlinesRow> {
  String? _selectedNumber;

  @override
  Widget build(BuildContext context) {
    final isBn = widget.isBn;
    final items = [
      (
        number: '999',
        label: isBn ? 'জাতীয় জরুরি সেবা' : 'National Emergency',
      ),
      (
        number: '1090',
        label: isBn ? 'দুর্যোগ আগাম বার্তা' : 'Early Warning',
      ),
      (
        number: '333',
        label: isBn ? 'সরকারি তথ্য সেবা' : 'Citizen Info',
      ),
    ];

    final selected = items.where((e) => e.number == _selectedNumber).firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (int i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _HotlinePill(
                  number: items[i].number,
                  isBn: isBn,
                  selected: items[i].number == _selectedNumber,
                  onTap: () {
                    setState(() {
                      _selectedNumber =
                          _selectedNumber == items[i].number
                              ? null
                              : items[i].number;
                    });
                  },
                ),
              ),
            ],
          ],
        ),
        if (selected != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: RokkhaColors.brandSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: RokkhaColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${Formatters.numStr(selected.number, isBn)} — ${selected.label}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: RokkhaColors.forestDeep,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: RokkhaColors.brand,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => widget.onDial(selected.number),
                  icon: const Icon(Icons.call, size: 14),
                  label: Text(
                    isBn ? 'কল করুন' : 'Call',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _HotlinePill extends StatelessWidget {
  const _HotlinePill({
    required this.number,
    required this.isBn,
    required this.selected,
    required this.onTap,
  });

  final String number;
  final bool isBn;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? RokkhaColors.forestDeep : RokkhaColors.brandSoft,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? RokkhaColors.forestDeep : RokkhaColors.border,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.phone,
              size: 14,
              color: selected ? Colors.white : RokkhaColors.forestDeep,
            ),
            const SizedBox(width: 5),
            Text(
              Formatters.numStr(number, isBn),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
                color: selected ? Colors.white : RokkhaColors.forestDeep,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroCarouselCard extends StatelessWidget {
  const _HeroCarouselCard({required this.isBn});

  final bool isBn;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Container(
        height: 268,
        width: double.infinity,
        decoration: BoxDecoration(
          color: RokkhaColors.page,
          border: Border.all(color: RokkhaColors.border),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              left: 14,
              right: -14,
              top: 0,
              bottom: 0,
              child: Image.asset(
                'assets/images/hero.png',
                fit: BoxFit.cover,
                alignment: Alignment.centerRight,
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    Color(0xFFF4EFE4),
                    Color(0xE6F4EFE4),
                    Color(0x00F4EFE4),
                  ],
                  stops: [0.0, 0.10, 0.36],
                ),
              ),
            ),
            _HeroOverlayText(
              badge: isBn ? 'বন্যা পূর্বাভাস' : 'AI FLOOD FORECAST',
              headline: isBn
                  ? 'পানি বাড়ার আগেই আগাম প্রস্তুতি — বন্যা থেকে জানমাল সুরক্ষায় \'রক্ষা\'।'
                  : 'Intelligent flood foresight to protect lives before waters rise.',
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroOverlayText extends StatelessWidget {
  const _HeroOverlayText({
    required this.badge,
    required this.headline,
  });

  final String badge;
  final String headline;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 24),
      child: FractionallySizedBox(
        alignment: Alignment.topLeft,
        widthFactor: 0.46,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: RokkhaColors.brandSoft.withAlpha(235),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: RokkhaColors.brand.withAlpha(70),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 5,
                    height: 5,
                    decoration: const BoxDecoration(
                      color: RokkhaColors.brand,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      badge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: RokkhaColors.brandStrong,
                        fontSize: 8.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              headline,
              style: const TextStyle(
                color: RokkhaColors.forestDeep,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                height: 1.15,
                letterSpacing: -0.25,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EquipmentChecklistCard extends StatefulWidget {
  const _EquipmentChecklistCard({required this.isBn});

  final bool isBn;

  @override
  State<_EquipmentChecklistCard> createState() =>
      _EquipmentChecklistCardState();
}

class _EquipmentChecklistCardState extends State<_EquipmentChecklistCard> {
  final Set<int> _checked = <int>{};

  List<({IconData icon, String title, String subtitle})> _items(bool isBn) => [
        (
          icon: Icons.water_drop_outlined,
          title: isBn ? 'বিশুদ্ধ পানি ও\nশুকনো খাবার' : 'Clean Water\n& Food',
          subtitle: isBn
              ? '৩ দিনের জন্য পানি, চিড়া, মুড়ি ও খেজুর রাখুন'
              : '3-day supply of bottled water & dry food',
        ),
        (
          icon: Icons.medical_services_outlined,
          title: isBn ? 'প্রাথমিক\nচিকিৎসা বক্স' : 'First Aid\nKit',
          subtitle: isBn
              ? 'ব্যান্ডেজ, স্যালাইন, জরুরি ওষুধ ও অ্যান্টিসেপটিক'
              : 'Bandages, ORS saline, essential medicines',
        ),
        (
          icon: Icons.flashlight_on_outlined,
          title: isBn ? 'টর্চলাইট ও\nব্যাটারি' : 'Flashlight &\nBatteries',
          subtitle: isBn
              ? 'বিদ্যুৎ চলে গেলে ব্যবহারের জন্য অতিরিক্ত ব্যাটারিসহ টর্চ'
              : 'Waterproof torch with spare batteries',
        ),
        (
          icon: Icons.battery_charging_full_outlined,
          title: isBn
              ? 'পাওয়ার ব্যাংক ও\nফোন'
              : 'Device\n(Power Bank)',
          subtitle: isBn
              ? 'ফোন ও পাওয়ার ব্যাংক সবসময় ফুল চার্জে রাখুন'
              : 'Keep phone & power bank fully charged',
        ),
        (
          icon: Icons.description_outlined,
          title: isBn ? 'গুরুত্বপূর্ণ\nকাগজপত্র' : 'Important\nDocuments',
          subtitle: isBn
              ? 'এনআইডি, জন্মসনদ ও দলিল জলনিরোধক ব্যাগে রাখুন'
              : 'NID, medical records & deeds in waterproof bag',
        ),
      ];

  void _openAllSheet(BuildContext context) {
    final isBn = widget.isBn;
    final items = _items(isBn);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: RokkhaColors.page,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isBn
                      ? 'জরুরি সরঞ্জাম চেকলিস্ট'
                      : 'Essential Equipment Checklist',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: RokkhaColors.forestDeep,
                  ),
                ),
                const SizedBox(height: 10),
                for (var i = 0; i < items.length; i++)
                  CheckboxListTile(
                    value: _checked.contains(i),
                    activeColor: RokkhaColors.brand,
                    secondary: Icon(items[i].icon,
                        color: RokkhaColors.forestDeep),
                    title: Text(
                      items[i].title.replaceAll('\n', ' '),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      items[i].subtitle,
                      style: const TextStyle(fontSize: 12),
                    ),
                    onChanged: (v) {
                      setState(() {
                        if (v == true) {
                          _checked.add(i);
                        } else {
                          _checked.remove(i);
                        }
                      });
                      setModalState(() {});
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isBn = widget.isBn;
    final items = _items(isBn);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: RokkhaColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: RokkhaColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.assignment_outlined,
                  size: 15, color: RokkhaColors.forestDeep),
              const SizedBox(width: 6),
              Text(
                isBn ? 'বন্যার আগে প্রস্তুতি' : 'BEFORE THE FLOOD',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                  color: RokkhaColors.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isBn
                          ? 'জরুরি সরঞ্জাম চেকলিস্ট'
                          : 'Essential Equipment Checklist',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: RokkhaColors.forestDeep,
                      ),
                    ),
                    Text(
                      isBn
                          ? 'প্রস্তুত থাকুন। নিরাপদ থাকুন।'
                          : 'Be prepared. Stay safe.',
                      style: const TextStyle(
                        fontSize: 11,
                        color: RokkhaColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () => _openAllSheet(context),
                child: Text(
                  isBn ? 'সব দেখুন →' : 'View all →',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: RokkhaColors.forestDeep,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 92,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final item = items[i];
                final done = _checked.contains(i);
                return InkWell(
                  onTap: () => setState(() {
                    if (done) {
                      _checked.remove(i);
                    } else {
                      _checked.add(i);
                    }
                  }),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 88,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 8),
                    decoration: BoxDecoration(
                      color: done ? RokkhaColors.brandSoft : RokkhaColors.page,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color:
                            done ? RokkhaColors.brand : RokkhaColors.border,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          done ? Icons.check_circle : item.icon,
                          size: 22,
                          color: done
                              ? RokkhaColors.brand
                              : RokkhaColors.forestDeep,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.title,
                          textAlign: TextAlign.center,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: RokkhaColors.forestDeep,
                            height: 1.15,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _EmergencyRequestTrackerCard extends StatelessWidget {
  const _EmergencyRequestTrackerCard({
    required this.request,
    required this.isLoading,
    required this.isBn,
    required this.onRefresh,
    required this.onMarkSafe,
  });

  final EmergencyRequestModel? request;
  final bool isLoading;
  final bool isBn;
  final VoidCallback onRefresh;
  final VoidCallback onMarkSafe;

  @override
  Widget build(BuildContext context) {
    final status = (request?.status ?? 'pending').toLowerCase();
    final team = request?.assignedTeam;
    final statusTitle = switch (status) {
      'assigned' => isBn ? 'টিম নির্ধারিত হয়েছে' : 'TEAM ASSIGNED',
      'in_progress' => isBn ? 'উদ্ধার অভিযান চলছে' : 'RESCUE IN PROGRESS',
      'completed' => isBn ? 'উদ্ধার সম্পন্ন' : 'RESCUE COMPLETED',
      _ => isBn ? 'এসওএস সক্রিয়' : 'SOS ACTIVATED',
    };
    final teamBadge = switch (status) {
      'in_progress' => isBn ? 'আসছে' : 'ON THE WAY',
      'completed' => isBn ? 'সম্পন্ন' : 'COMPLETED',
      _ => isBn ? 'নির্ধারিত' : 'ASSIGNED',
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: RokkhaColors.dangerAccent,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded,
                  color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  statusTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: isLoading ? null : onRefresh,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(32),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.white.withAlpha(90)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isLoading)
                        const SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      else
                        const Icon(Icons.refresh_rounded,
                            color: Colors.white, size: 15),
                      const SizedBox(width: 4),
                      Text(
                        isBn ? 'রিফ্রেশ' : 'Refresh',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (team != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(28),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withAlpha(75)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.health_and_safety_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      team.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      teamBadge,
                      style: const TextStyle(
                        color: RokkhaColors.dangerAccent,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: RokkhaColors.brand,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: isLoading ? null : onMarkSafe,
            icon: const Icon(Icons.verified_user_outlined, size: 18),
            label: Text(
              isBn ? 'আমি এখন নিরাপদ' : "I'M SAFE NOW",
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
