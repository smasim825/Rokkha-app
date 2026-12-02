import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/rokkha_theme.dart';

class _ChecklistItemData {
  const _ChecklistItemData({
    required this.id,
    required this.en,
    required this.bn,
  });

  final String id;
  final String en;
  final String bn;
}

class _ChecklistCategoryData {
  const _ChecklistCategoryData({
    required this.titleEn,
    required this.titleBn,
    required this.accentColor,
    required this.softBgColor,
    required this.items,
  });

  final String titleEn;
  final String titleBn;
  final Color accentColor;
  final Color softBgColor;
  final List<_ChecklistItemData> items;
}

const List<_ChecklistCategoryData> _kCategories = [
  _ChecklistCategoryData(
    titleEn: 'A. MUST TAKE — Life-critical',
    titleBn: 'ক. অবশ্যই নিতে হবে — জীবনরক্ষাকারী',
    accentColor: RokkhaColors.dangerAccent,
    softBgColor: Color(0xFFFDF2F2),
    items: [
      _ChecklistItemData(
        id: 'must_1',
        en: 'Children, elderly family members and people needing assistance.',
        bn: 'শিশু, বয়স্ক সদস্য এবং সহায়তার প্রয়োজন এমন ব্যক্তি।',
      ),
      _ChecklistItemData(
        id: 'must_2',
        en: 'Essential medicines and medical supplies.',
        bn: 'প্রয়োজনীয় ওষুধ ও চিকিৎসা সামগ্রী।',
      ),
      _ChecklistItemData(
        id: 'must_3',
        en: 'Drinking water.',
        bn: 'পানীয় জল।',
      ),
      _ChecklistItemData(
        id: 'must_4',
        en: 'Phone and power bank.',
        bn: 'মোবাইল ফোন ও পাওয়ার ব্যাংক।',
      ),
      _ChecklistItemData(
        id: 'must_5',
        en: 'Emergency cash.',
        bn: 'জরুরি নগদ টাকা।',
      ),
      _ChecklistItemData(
        id: 'must_6',
        en: 'ID cards and essential documents in a waterproof bag.',
        bn: 'পানিরোধী ব্যাগে পরিচয়পত্র ও জরুরি কাগজপত্র।',
      ),
    ],
  ),
  _ChecklistCategoryData(
    titleEn: 'B. ESSENTIAL — Take if you have time',
    titleBn: 'খ. অত্যাবশ্যকীয় — সময় থাকলে নিন',
    accentColor: Color(0xFFB4690E),
    softBgColor: Color(0xFFFFF8EC),
    items: [
      _ChecklistItemData(
        id: 'ess_1',
        en: 'Dry clothes and underwear.',
        bn: 'শুকনো পোশাক ও অন্তর্বাস।',
      ),
      _ChecklistItemData(
        id: 'ess_2',
        en: 'Flashlight and extra batteries.',
        bn: 'টর্চলাইট ও অতিরিক্ত ব্যাটারি।',
      ),
      _ChecklistItemData(
        id: 'ess_3',
        en: 'First-aid kit.',
        bn: 'প্রাথমিক চিকিৎসা (ফার্স্ট-এইড) কিট।',
      ),
      _ChecklistItemData(
        id: 'ess_4',
        en: 'Baby food, diapers and sanitary products.',
        bn: 'শিশুখাদ্য, ডায়াপার ও স্যানিটারি সামগ্রী।',
      ),
      _ChecklistItemData(
        id: 'ess_5',
        en: 'Dry food and ready-to-eat snacks.',
        bn: 'শুকনো খাবার ও তাৎক্ষণিক খাওয়ার উপযোগী নাশতা।',
      ),
    ],
  ),
  _ChecklistCategoryData(
    titleEn: 'C. IF POSSIBLE — Additional belongings',
    titleBn: 'গ. সম্ভব হলে — অতিরিক্ত জিনিসপত্র',
    accentColor: RokkhaColors.brand,
    softBgColor: RokkhaColors.brandSoft,
    items: [
      _ChecklistItemData(
        id: 'opt_1',
        en: 'Glasses, hearing aids and spare batteries.',
        bn: 'চশমা, শ্রবণযন্ত্র ও অতিরিক্ত ব্যাটারি।',
      ),
      _ChecklistItemData(
        id: 'opt_2',
        en: 'House and vehicle keys.',
        bn: 'বাড়ি ও গাড়ির চাবি।',
      ),
      _ChecklistItemData(
        id: 'opt_3',
        en: 'Small valuable personal belongings.',
        bn: 'ছোট মূল্যবান ব্যক্তিগত জিনিসপত্র।',
      ),
      _ChecklistItemData(
        id: 'opt_4',
        en: 'Pet food, leash or carrier.',
        bn: 'পোষা প্রাণীর খাবার, রশি বা ক্যারিয়ার।',
      ),
      _ChecklistItemData(
        id: 'opt_5',
        en: 'Family photos or sentimental items.',
        bn: 'পারিবারিক ছবি বা স্মৃতিময় জিনিস।',
      ),
    ],
  ),
];

const List<({String en, String bn})> _kBeforeLeavingSteps = [
  (
    en: 'Turn off the main electricity breaker only if safe and accessible without entering floodwater.',
    bn: 'বন্যার পানিতে না নেমে নিরাপদ ও নাগালের মধ্যে থাকলে মূল বিদ্যুৎ সুইচ বন্ধ করুন।',
  ),
  (
    en: 'Turn off gas if safe.',
    bn: 'নিরাপদ হলে গ্যাস সংযোগ বন্ধ করুন।',
  ),
  (
    en: 'Tell family members where you are going.',
    bn: 'আপনি কোথায় যাচ্ছেন তা পরিবারের সদস্যদের জানান।',
  ),
  (
    en: 'Follow official evacuation routes and instructions.',
    bn: 'সরকারি আশ্রয়কেন্দ্রে যাওয়ার নির্ধারিত পথ ও নির্দেশনা অনুসরণ করুন।',
  ),
];

class EvacuationChecklistView extends StatefulWidget {
  const EvacuationChecklistView({
    super.key,
    required this.isBn,
    this.bottomPadding = 24,
  });

  final bool isBn;
  final double bottomPadding;

  @override
  State<EvacuationChecklistView> createState() =>
      _EvacuationChecklistViewState();
}

class _EvacuationChecklistViewState extends State<EvacuationChecklistView> {
  static const String _storageKey = 'rokkha_evacuation_checklist_v1';
  final Set<String> _checkedIds = <String>{};

  int get _totalItems =>
      _kCategories.fold<int>(0, (sum, cat) => sum + cat.items.length);

  @override
  void initState() {
    super.initState();
    _loadProgress();
  }

  Future<void> _loadProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_storageKey);
      if (saved != null && mounted) {
        setState(() {
          _checkedIds
            ..clear()
            ..addAll(saved);
        });
      }
    } catch (_) {}
  }

  Future<void> _saveProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_storageKey, _checkedIds.toList());
    } catch (_) {}
  }

  void _toggleItem(String id) {
    setState(() {
      if (_checkedIds.contains(id)) {
        _checkedIds.remove(id);
      } else {
        _checkedIds.add(id);
      }
    });
    _saveProgress();
  }

  void _resetChecklist() {
    setState(() => _checkedIds.clear());
    _saveProgress();
  }

  @override
  Widget build(BuildContext context) {
    final isBn = widget.isBn;
    final completed = _checkedIds.length;
    final total = _totalItems;
    final progress = total == 0 ? 0.0 : completed / total;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(18, 16, 18, widget.bottomPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isBn ? 'প্রস্তুত হোন। গুছিয়ে নিন। সরে যান।' : 'Prepare. Pack. Evacuate.',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: RokkhaColors.forestDeep,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isBn
                ? 'আপনার এলাকায় বন্যা দেখা দিলে এই জরুরি জিনিসগুলো নিয়ে নিরাপদ স্থানে সরে যান।'
                : 'If your area is flooding, take these essentials and move to a safe location.',
            style: const TextStyle(
              fontSize: 13.5,
              color: RokkhaColors.muted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),

          // Prominent safety warning
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: RokkhaColors.dangerSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: RokkhaColors.dangerAccent.withAlpha(110),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: RokkhaColors.dangerAccent,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isBn
                        ? 'আপনার নিরাপত্তাই সবার আগে। জিনিসপত্র গোছাতে গিয়ে নিরাপদ স্থানে যাওয়ায় দেরি করবেন না। স্থানীয় কর্তৃপক্ষের নির্দেশনা অনুসরণ করুন।'
                        : "Your safety comes first. Do not delay evacuation to collect belongings. Follow local authorities' instructions.",
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: RokkhaColors.dangerAccent,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Overall progress + Reset button
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: RokkhaColors.page,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: RokkhaColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isBn
                            ? '$completed/$totalটি আইটেম সম্পন্ন'
                            : '$completed/$total items completed',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: RokkhaColors.forestDeep,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: completed == 0 ? null : _resetChecklist,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.refresh, size: 15),
                      label: Text(
                        isBn ? 'রিসেট' : 'Reset Checklist',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    backgroundColor: RokkhaColors.border,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      RokkhaColors.brand,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Priority categories
          for (final category in _kCategories) ...[
            _CategorySection(
              category: category,
              isBn: isBn,
              checkedIds: _checkedIds,
              onToggle: _toggleItem,
            ),
            const SizedBox(height: 14),
          ],

          // Before leaving home safety section
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: RokkhaColors.page,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: RokkhaColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.home_outlined,
                      size: 18,
                      color: RokkhaColors.forestDeep,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      isBn ? 'বাড়ি ছাড়ার আগে' : 'Before leaving home',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: RokkhaColors.forestDeep,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                for (final step in _kBeforeLeavingSteps)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '•  ',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: RokkhaColors.brand,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            isBn ? step.bn : step.en,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: RokkhaColors.ink,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CategorySection extends StatelessWidget {
  const _CategorySection({
    required this.category,
    required this.isBn,
    required this.checkedIds,
    required this.onToggle,
  });

  final _ChecklistCategoryData category;
  final bool isBn;
  final Set<String> checkedIds;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final doneCount =
        category.items.where((item) => checkedIds.contains(item.id)).length;
    final totalCount = category.items.length;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: category.accentColor.withAlpha(90)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: category.softBgColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(13),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: category.accentColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isBn ? category.titleBn : category.titleEn,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: category.accentColor,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: category.accentColor.withAlpha(70),
                    ),
                  ),
                  child: Text(
                    '$doneCount/$totalCount',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: category.accentColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < category.items.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, thickness: 1, color: Color(0xFFF0ECE2)),
            _ChecklistTile(
              label: isBn ? category.items[i].bn : category.items[i].en,
              checked: checkedIds.contains(category.items[i].id),
              accentColor: category.accentColor,
              onTap: () => onToggle(category.items[i].id),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChecklistTile extends StatelessWidget {
  const _ChecklistTile({
    required this.label,
    required this.checked,
    required this.accentColor,
    required this.onTap,
  });

  final String label;
  final bool checked;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: Checkbox(
                value: checked,
                onChanged: (_) => onTap(),
                activeColor: accentColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.35,
                  fontWeight: checked ? FontWeight.w500 : FontWeight.w600,
                  color: checked ? RokkhaColors.muted : RokkhaColors.ink,
                  decoration: checked ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
