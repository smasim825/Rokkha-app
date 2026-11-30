import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../core/utils/formatters.dart';
import '../../state/app_state.dart';
import '../widgets/common_widgets.dart';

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
          // ── 1. WEBSITE-MATCHED HERO SECTION ──
          Container(
            color: RokkhaColors.page,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Hero Illustration with Overlaid Pill Badge & Headline
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    height: 230,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: RokkhaColors.page,
                      border: Border.all(color: RokkhaColors.border),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(
                          'assets/images/hero.png',
                          fit: BoxFit.cover,
                          alignment: Alignment.centerRight,
                        ),
                        // Left-side text overlay over the cream sky area
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
                          child: FractionallySizedBox(
                            alignment: Alignment.topLeft,
                            widthFactor: 0.48,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: RokkhaColors.brandSoft
                                        .withAlpha(235),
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
                                          isBn
                                              ? 'বন্যা পূর্বাভাস'
                                              : 'AI FLOOD FORECAST',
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
                                  isBn
                                      ? 'পানি বাড়ার আগেই আগাম প্রস্তুতি — বন্যা থেকে জানমাল সুরক্ষায় \'রক্ষা\'।'
                                      : 'Intelligent flood foresight to protect lives before waters rise.',
                                  style: const TextStyle(
                                    color: RokkhaColors.forestDeep,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    height: 1.18,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                InkWell(
                                  onTap: () => state.setNavIndex(2),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: RokkhaColors.brand,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: RokkhaColors.brand,
                                        borderRadius: BorderRadius.circular(9),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.support,
                                              size: 14, color: Colors.white),
                                          const SizedBox(width: 6),
                                          Text(
                                            isBn
                                                ? 'সাহায্য চান'
                                                : 'Request help',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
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
                ),
                const SizedBox(height: 14),

                // Primary & Secondary CTAs
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: RokkhaColors.brand,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 48),
                        ),
                        onPressed: () => state.setNavIndex(1),
                        icon: const Icon(Icons.map_outlined, size: 18),
                        label: Text(
                          isBn ? 'লাইভ মানচিত্র দেখুন' : 'Explore Live Map',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: RokkhaColors.surface,
                          foregroundColor: RokkhaColors.forestDeep,
                          side: const BorderSide(color: RokkhaColors.border),
                          minimumSize: const Size(0, 48),
                        ),
                        onPressed: () => state.setNavIndex(2),
                        icon: const Icon(Icons.local_hospital_outlined,
                            size: 18, color: RokkhaColors.brand),
                        label: Text(
                          isBn ? 'আশ্রয় ও হেল্পলাইন' : 'Shelters & Aid',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Today's Nationwide Situation Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: RokkhaColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: RokkhaColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${isBn ? "আজকের সার্বিক পরিস্থিতি" : "TODAY'S NATIONWIDE SITUATION"} · ${Formatters.formatDisplayDate(state.targetDate, isBn).toUpperCase()}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                                color: RokkhaColors.muted,
                              ),
                            ),
                          ),
                          Container(
                            width: 8,
                            height: 8,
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
                      if (state.isLoadingForecast)
                        Text(
                          isBn
                              ? 'পূর্বাভাস লোড হচ্ছে…'
                              : 'Loading live forecast data…',
                          style: const TextStyle(
                              fontSize: 13, color: RokkhaColors.muted),
                        )
                      else if (state.forecastError != null)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                isBn
                                    ? 'পূর্বাভাস সাময়িকভাবে পাওয়া যাচ্ছে না।'
                                    : 'Forecast temporarily unavailable.',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: RokkhaColors.warning,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: state.refreshDailyData,
                              child: Text(state.s.retry),
                            ),
                          ],
                        )
                      else if (predictions.isEmpty)
                        Text(
                          isBn
                              ? 'এই তারিখের জন্য কোনো পূর্বাভাস নেই। নিচের তারিখ বার থেকে অতীতের বন্যা দেখুন।'
                              : 'No forecast issued for this date. Use the date bar below to inspect past floods.',
                          style: const TextStyle(
                            fontSize: 13,
                            color: RokkhaColors.warning,
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      else
                        Row(
                          children: [
                            _DotStat(
                              color: RokkhaColors.riskAlert,
                              count: Formatters.numStr(onAlert, isBn),
                              label: isBn
                                  ? 'জেলায় সতর্কতা'
                                  : 'Districts on Alert',
                            ),
                            const SizedBox(width: 14),
                            _DotStat(
                              color: RokkhaColors.riskWatch,
                              count: Formatters.numStr(onWatch, isBn),
                              label: isBn ? 'নজরদারি' : 'on Watch',
                            ),
                            const Spacer(),
                            InkWell(
                              onTap: () => state.setNavIndex(1),
                              child: Text(
                                isBn ? 'মানচিত্রে দেখুন →' : 'View on Map →',
                                style: const TextStyle(
                                  fontSize: 13,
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

          // ── 3. THREE CORE CAPABILITIES (How Rokkha Protects Communities) ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 22, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isBn ? 'মূল সুবিধাসমূহ' : 'CORE CAPABILITIES',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: RokkhaColors.brandStrong,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isBn
                      ? 'রক্ষা কীভাবে জানমাল রক্ষা করে'
                      : 'How Rokkha Protects Communities',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: RokkhaColors.forestDeep,
                  ),
                ),
                const SizedBox(height: 12),
                _PillarCard(
                  icon: Icons.psychology_outlined,
                  iconBg: RokkhaColors.brandSoft,
                  iconColor: RokkhaColors.brand,
                  title: isBn ? 'দৈনিক এআই পূর্বাভাস' : 'Daily AI Forecasting',
                  description: isBn
                      ? 'প্রতিদিন সকালে সেন্টিনেল-১ রাডার, বৃষ্টিপাত ও নদীর প্রবাহ বিশ্লেষণ করে সম্ভাব্য প্লাবনের পূর্বাভাস দেয়।'
                      : 'Calibrated machine-learning model computes flood risk every morning from Sentinel-1 radar, rainfall sums, and GloFAS river discharge.',
                  actionLabel: isBn
                      ? 'পূর্বাভাস মানচিত্র দেখুন →'
                      : 'Open Forecast Map →',
                  onTap: () => state.setNavIndex(1),
                ),
                const SizedBox(height: 10),
                _PillarCard(
                  icon: Icons.location_on_outlined,
                  iconBg: RokkhaColors.limestone,
                  iconColor: RokkhaColors.forest,
                  title: isBn
                      ? 'নির্দিষ্ট এলাকার ঝুঁকি যাচাই'
                      : 'Point-in-Zone Risk Check',
                  description: isBn
                      ? 'মানচিত্রে যেকোনো স্থানে ট্যাপ করে বা জিপিএস দিয়ে ৯০ মিটার গ্রিডে পানির সম্ভাব্য গভীরতা ও প্লাবন রেকর্ড যাচাই করুন।'
                      : 'Tap anywhere on the map or use GPS to inspect ~90m grid flood depth hazards and historical UNOSAT satellite inundation records.',
                  actionLabel:
                      isBn ? 'এলাকা যাচাই করুন →' : 'Inspect a Location →',
                  onTap: () => state.setNavIndex(1),
                ),
                const SizedBox(height: 10),
                _PillarCard(
                  icon: Icons.home_work_outlined,
                  iconBg: RokkhaColors.warningSoft,
                  iconColor: RokkhaColors.warning,
                  title: isBn
                      ? 'নিবন্ধিত আশ্রয় ও হেল্পলাইন'
                      : 'Verified Shelters & Helplines',
                  description: isBn
                      ? 'কাছের আশ্রয়কেন্দ্র, হাসপাতাল ও ক্লিনিক খুঁজুন এবং যাচাইকৃত জরুরি হেল্পলাইনে সরাসরি কল করুন।'
                      : 'Locate nearby flood shelters, hospitals, and clinics, and access verified national disaster response helplines.',
                  actionLabel:
                      isBn ? 'আশ্রয়কেন্দ্র দেখুন →' : 'Find Safe Shelters →',
                  onTap: () => state.setNavIndex(2),
                ),
              ],
            ),
          ),

          // ── 4. IMMEDIATE EMERGENCY ACCESS (Verified Hotlines) ──
          Container(
            margin: const EdgeInsets.only(top: 14),
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
            decoration: const BoxDecoration(
              color: RokkhaColors.secondary,
              border: Border(
                top: BorderSide(color: RokkhaColors.border),
                bottom: BorderSide(color: RokkhaColors.border),
              ),
            ),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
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
                            color: RokkhaColors.brandStrong,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isBn
                          ? 'জরুরি বিপদে সাহায্য দরকার?'
                          : 'In Immediate Flood Distress?',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: RokkhaColors.forestDeep,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _HotlinePill(
                          number: '999',
                          label:
                              isBn ? 'জাতীয় জরুরি সেবা' : 'National Emergency',
                          isBn: isBn,
                          onTap: () => _dial('999'),
                        ),
                        _HotlinePill(
                          number: '1090',
                          label: isBn ? 'দুর্যোগ আগাম বার্তা' : 'Early Warning',
                          isBn: isBn,
                          onTap: () => _dial('1090'),
                        ),
                        _HotlinePill(
                          number: '333',
                          label: isBn ? 'সরকারি তথ্য সেবা' : 'Citizen Info',
                          isBn: isBn,
                          onTap: () => _dial('333'),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        InkWell(
                          onTap: () => _openUrl('https://www.ffwc.gov.bd/'),
                          child: Text(
                            isBn
                                ? 'সরকারি সতর্কবার্তা: ffwc.gov.bd ↗'
                                : 'Official: FFWC (ffwc.gov.bd) ↗',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: RokkhaColors.forest,
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () => state.setNavIndex(2),
                          child: Text(
                            isBn ? 'সব নম্বর দেখুন' : 'All Helplines',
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
          ),

          // ── 5. SAVED HOME LOCATION & ATTRIBUTION ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
            child: Column(
              children: [
                _HomeLocationCard(state: state, onOpenAccount: onOpenAccount),
                const SizedBox(height: 14),
                AttributionCard(isBn: isBn),
              ],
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

class _PillarCard extends StatelessWidget {
  const _PillarCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String description;
  final String actionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: iconColor, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: RokkhaColors.forestDeep,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                description,
                style: const TextStyle(
                  fontSize: 13,
                  color: RokkhaColors.muted,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                actionLabel,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: RokkhaColors.brand,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HotlinePill extends StatelessWidget {
  const _HotlinePill({
    required this.number,
    required this.label,
    required this.isBn,
    required this.onTap,
  });

  final String number;
  final String label;
  final bool isBn;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: RokkhaColors.limestone,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: RokkhaColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.phone, size: 14, color: RokkhaColors.brand),
            const SizedBox(width: 6),
            Text(
              Formatters.numStr(number, isBn),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: RokkhaColors.forestDeep,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              '($label)',
              style: const TextStyle(
                fontSize: 11,
                color: RokkhaColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeLocationCard extends StatelessWidget {
  const _HomeLocationCard({
    required this.state,
    required this.onOpenAccount,
  });

  final AppState state;
  final VoidCallback onOpenAccount;

  @override
  Widget build(BuildContext context) {
    final isBn = state.isBn;
    final user = state.currentUser;
    final report = state.locationReport;

    if (user == null) {
      return Card(
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: const CircleAvatar(
            backgroundColor: RokkhaColors.limestone,
            child: Icon(Icons.bookmark_border, color: RokkhaColors.forest),
          ),
          title: Text(
            isBn
                ? 'আপনার বাড়ির অবস্থান সংরক্ষণ করুন'
                : 'Save Your Home Location',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: RokkhaColors.forest,
            ),
          ),
          subtitle: Text(
            isBn
                ? 'সাইন ইন করে আপনার এলাকার দৈনিক বন্যা প্রতিবেদন দেখুন।'
                : 'Sign in to get daily 90m flood reports for your saved place.',
            style: const TextStyle(fontSize: 12, color: RokkhaColors.muted),
          ),
          trailing: const Icon(Icons.chevron_right, color: RokkhaColors.forest),
          onTap: onOpenAccount,
        ),
      );
    }

    if (report == null) {
      return Card(
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: const CircleAvatar(
            backgroundColor: RokkhaColors.brandSoft,
            child: Icon(Icons.add_location_alt, color: RokkhaColors.forest),
          ),
          title: Text(
            isBn ? 'স্বাগতম, ${user.name}' : 'Welcome, ${user.name}',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: RokkhaColors.forest,
            ),
          ),
          subtitle: Text(
            isBn
                ? 'আপনার এলাকার পূর্বাভাস দেখতে বাড়ির অবস্থান সেট করুন।'
                : 'Set your home coordinates to see your personal flood report.',
            style: const TextStyle(fontSize: 12, color: RokkhaColors.muted),
          ),
          trailing: const Icon(Icons.chevron_right, color: RokkhaColors.forest),
          onTap: onOpenAccount,
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.home, color: RokkhaColors.forest, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    report.locationLabel ?? report.districtName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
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
              '${report.districtName}, ${report.division}',
              style: const TextStyle(fontSize: 12, color: RokkhaColors.muted),
            ),
            if (report.cellHistory != null) ...[
              const SizedBox(height: 8),
              Text(
                isBn
                    ? '৯০মি গ্রিড: ${Formatters.toBnNum(report.cellHistory!.timesObserved)} বার পর্যবেক্ষণ, ${Formatters.toBnNum(report.cellHistory!.timesFlooded)} বার প্লাবিত'
                    : '90m cell: observed ${report.cellHistory!.timesObserved}×, flooded ${report.cellHistory!.timesFlooded}×',
                style: const TextStyle(fontSize: 13, color: RokkhaColors.ink),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
