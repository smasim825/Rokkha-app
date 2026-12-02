import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../state/app_state.dart';
import 'evacuation_checklist_view.dart';

Future<void> showRequestHelpSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _RequestHelpSheet(),
  );
}

class _RequestHelpSheet extends StatefulWidget {
  const _RequestHelpSheet();

  @override
  State<_RequestHelpSheet> createState() => _RequestHelpSheetState();
}

class _RequestHelpSheetState extends State<_RequestHelpSheet> {
  int _pageIndex = 0;
  final Set<String> _needs = {'evacuation'};
  bool _isLocating = false;
  bool _showPlace = false;
  double? _lat;
  double? _lng;
  double? _accuracy;
  String? _locationLabel;
  String? _districtPcode;
  int _people = 1;
  bool _seriousInjury = false;
  final Set<String> _vulnerable = {};

  final _areaCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = context.read<AppState>().currentUser;
    if (user != null) {
      _nameCtrl.text = user.name;
    }
  }

  @override
  void dispose() {
    _areaCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _dial999() async {
    final uri = Uri(scheme: 'tel', path: '999');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _useGps() async {
    setState(() {
      _isLocating = true;
      _error = null;
    });
    try {
      final res = await context.read<AppState>().location.getCurrentLocation();
      if (!mounted) return;
      setState(() {
        _lat = res.lat;
        _lng = res.lng;
        _accuracy = res.accuracyMeters;
        _locationLabel =
            'GPS (${res.lat.toStringAsFixed(4)}, ${res.lng.toStringAsFixed(4)})';
        _isLocating = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLocating = false;
      });
    }
  }

  Future<void> _submit() async {
    if (_needs.isEmpty) {
      setState(() => _error = 'Please select at least one type of help.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    final state = context.read<AppState>();
    try {
      await state.activateSos(
        needs: _needs.toList(),
        people: _people,
        seriousInjury: _seriousInjury,
        vulnerable: _vulnerable.toList(),
        districtPcode: _districtPcode,
        areaNote: _areaCtrl.text.trim(),
        contactName: _nameCtrl.text.trim(),
        contactPhone: _phoneCtrl.text.trim(),
        note: _noteCtrl.text.trim(),
        overrideLat: _lat,
        overrideLng: _lng,
        overrideAccuracy: _accuracy,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            state.isBn
                ? 'জরুরি সাহায্যের অনুরোধ পাঠানো হয়েছে।'
                : 'Emergency help request sent.',
          ),
          backgroundColor: RokkhaColors.brand,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isBn = state.isBn;
    final districts = state.districts;
    final maxH = MediaQuery.of(context).size.height * 0.90;

    final needOptions = [
      (
        id: 'evacuation',
        label: isBn ? 'উদ্ধার / সরিয়ে নেওয়া' : 'Rescue / evacuation'
      ),
      (id: 'medical', label: isBn ? 'চিকিৎসা সহায়তা' : 'Medical help'),
      (
        id: 'food_water',
        label: isBn ? 'খাবার ও বিশুদ্ধ পানি' : 'Food and drinking water'
      ),
      (id: 'house_danger', label: isBn ? 'বাড়ি অনিরাপদ' : 'House is unsafe'),
      (id: 'other', label: isBn ? 'অন্যান্য সাহায্য' : 'Other help'),
    ];

    final careOptions = [
      (id: 'children', label: isBn ? 'শিশু' : 'Children'),
      (id: 'elderly', label: isBn ? 'বয়োবৃদ্ধ' : 'Elderly people'),
      (
        id: 'disability',
        label: isBn ? 'প্রতিবন্ধী ব্যক্তি' : 'Person with a disability'
      ),
      (id: 'pregnant', label: isBn ? 'গর্ভবতী নারী' : 'Pregnant woman'),
    ];

    return Container(
      constraints: BoxConstraints(maxHeight: maxH),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top green bar matching website dialog
          Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
            decoration: const BoxDecoration(
              color: RokkhaColors.brand,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Row(
              children: [
                Icon(
                  _pageIndex == 0 ? Icons.support : Icons.checklist_rounded,
                  color: Colors.white,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _pageIndex == 0
                        ? (isBn
                            ? 'জরুরি সাহায্য চান'
                            : 'Ask for emergency help')
                        : (isBn
                            ? 'জরুরি সরে যাওয়ার চেকলিস্ট'
                            : 'Urgent Evacuation Checklist'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ],
            ),
          ),

          // Two-page switcher: Ask for emergency help | Evacuation Checklist
          Container(
            color: RokkhaColors.page,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: RokkhaColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _SheetTabButton(
                      icon: Icons.support_outlined,
                      label: isBn ? 'জরুরি সাহায্য' : 'Ask for Help',
                      selected: _pageIndex == 0,
                      onTap: () => setState(() => _pageIndex = 0),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _SheetTabButton(
                      icon: Icons.checklist_rounded,
                      label: isBn ? 'চেকলিস্ট' : 'Checklist',
                      selected: _pageIndex == 1,
                      onTap: () => setState(() => _pageIndex = 1),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Scrollable body for active page
          if (_pageIndex == 1)
            Flexible(
              child: EvacuationChecklistView(
                isBn: isBn,
                bottomPadding: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
            )
          else
            Flexible(
              child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                18,
                16,
                18,
                MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: RokkhaColors.forestDeep,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _dial999,
                    icon: const Icon(Icons.call, size: 18),
                    label: Text(
                      isBn
                          ? '৯৯৯ নম্বরে কল করুন (জাতীয় জরুরি সেবা)'
                          : 'Call 999 (national emergency number)',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: RokkhaColors.dangerSoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: RokkhaColors.dangerAccent),
                      ),
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: RokkhaColors.dangerAccent,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),

                  // 1. What help do you need?
                  Text(
                    isBn
                        ? '১. কী সাহায্য দরকার?'
                        : '1. What help do you need?',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: RokkhaColors.forestDeep,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: needOptions.map((item) {
                      final selected = _needs.contains(item.id);
                      return InkWell(
                        onTap: () => setState(() {
                          if (selected) {
                            _needs.remove(item.id);
                          } else {
                            _needs.add(item.id);
                          }
                        }),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: selected
                                ? RokkhaColors.brandSoft
                                : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected
                                  ? RokkhaColors.brand
                                  : RokkhaColors.border,
                              width: selected ? 1.8 : 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (selected) ...[
                                const Icon(Icons.check,
                                    size: 15, color: RokkhaColors.brand),
                                const SizedBox(width: 5),
                              ],
                              Text(
                                item.label,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: RokkhaColors.forestDeep,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),

                  // 2. Where are you?
                  Text(
                    isBn ? '২. আপনি কোথায়?' : '2. Where are you?',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: RokkhaColors.forestDeep,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _isLocating ? null : _useGps,
                        icon: const Icon(Icons.my_location, size: 16),
                        label: Text(
                          _isLocating
                              ? (isBn
                                  ? 'অবস্থান নেওয়া হচ্ছে...'
                                  : 'Reading location...')
                              : (isBn
                                  ? 'আমার জিপিএস অবস্থান'
                                  : 'Use my GPS location'),
                        ),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          backgroundColor:
                              _showPlace ? RokkhaColors.brand : Colors.white,
                          foregroundColor:
                              _showPlace ? Colors.white : RokkhaColors.forestDeep,
                        ),
                        onPressed: () =>
                            setState(() => _showPlace = !_showPlace),
                        icon: const Icon(Icons.location_on_outlined, size: 16),
                        label: Text(isBn
                            ? 'জায়গার বর্ণনা দিন'
                            : 'Describe the place'),
                      ),
                    ],
                  ),
                  if (_locationLabel != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: RokkhaColors.brandSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle,
                              size: 16, color: RokkhaColors.brand),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _locationLabel!,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: RokkhaColors.forestDeep,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_showPlace) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: _districtPcode,
                      decoration: InputDecoration(
                        labelText: isBn ? 'জেলা' : 'District',
                        isDense: true,
                      ),
                      items: districts
                          .map((d) => DropdownMenuItem(
                                value: d.pcode,
                                child: Text(d.name),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _districtPcode = v),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _areaCtrl,
                      decoration: InputDecoration(
                        labelText: isBn
                            ? 'গ্রাম, এলাকা বা পরিচিত স্থান'
                            : 'Village, area or landmark',
                        isDense: true,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),

                  // 3. Who is with you?
                  Text(
                    isBn ? '৩. আপনার সাথে কে কে আছেন?' : '3. Who is with you?',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: RokkhaColors.forestDeep,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Text(
                        isBn ? 'মানুষের সংখ্যা' : 'Number of people',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: RokkhaColors.ink,
                        ),
                      ),
                      const SizedBox(width: 14),
                      IconButton.outlined(
                        onPressed: _people > 1
                            ? () => setState(() => _people--)
                            : null,
                        icon: const Icon(Icons.remove, size: 18),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          '$_people',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: RokkhaColors.forestDeep,
                          ),
                        ),
                      ),
                      IconButton.outlined(
                        onPressed: () => setState(() => _people++),
                        icon: const Icon(Icons.add, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isBn
                        ? 'কেউ কি গুরুতর অসুস্থ বা আহত?'
                        : 'Is anyone seriously ill or injured?',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: RokkhaColors.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      ChoiceChip(
                        label: Text(isBn ? 'হ্যাঁ' : 'Yes'),
                        selected: _seriousInjury,
                        onSelected: (_) =>
                            setState(() => _seriousInjury = true),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: Text(isBn ? 'না' : 'No'),
                        selected: !_seriousInjury,
                        onSelected: (_) =>
                            setState(() => _seriousInjury = false),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isBn
                        ? 'অতিরিক্ত যত্ন প্রয়োজন এমন কেউ? (ঐচ্ছিক)'
                        : 'Anyone who needs extra care? (optional)',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: RokkhaColors.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: careOptions.map((c) {
                      final on = _vulnerable.contains(c.id);
                      return FilterChip(
                        label: Text(c.label),
                        selected: on,
                        onSelected: (val) => setState(() {
                          if (val) {
                            _vulnerable.add(c.id);
                          } else {
                            _vulnerable.remove(c.id);
                          }
                        }),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),

                  // 4. How can the team reach you?
                  Text(
                    isBn
                        ? '৪. দল কীভাবে যোগাযোগ করবে? (ঐচ্ছিক)'
                        : '4. How can the team reach you? (optional)',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: RokkhaColors.forestDeep,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _nameCtrl,
                          decoration: InputDecoration(
                            labelText: isBn ? 'আপনার নাম' : 'Your name',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: InputDecoration(
                            labelText: isBn ? 'ফোন নম্বর' : 'Phone number',
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _noteCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: isBn ? 'অতিরিক্ত তথ্য' : 'Short note (optional)',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: RokkhaColors.dangerAccent,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _submitting ? null : _submit,
                    icon: _submitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.sos_rounded),
                    label: Text(
                      isBn
                          ? 'জরুরি সাহায্যের অনুরোধ পাঠান'
                          : 'Send Emergency Help Request',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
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

class _SheetTabButton extends StatelessWidget {
  const _SheetTabButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? RokkhaColors.forestDeep : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : RokkhaColors.forestDeep,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : RokkhaColors.forestDeep,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
