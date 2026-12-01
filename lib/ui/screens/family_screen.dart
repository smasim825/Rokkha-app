import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../state/app_state.dart';

class _FamilyMessage {
  const _FamilyMessage({
    required this.sender,
    required this.text,
    required this.time,
    this.isSystem = false,
  });

  final String sender;
  final String text;
  final String time;
  final bool isSystem;

  Map<String, dynamic> toJson() => {
        'sender': sender,
        'text': text,
        'time': time,
        'isSystem': isSystem,
      };

  factory _FamilyMessage.fromJson(Map<String, dynamic> json) => _FamilyMessage(
        sender: json['sender'] as String? ?? 'Member',
        text: json['text'] as String? ?? '',
        time: json['time'] as String? ?? '',
        isSystem: json['isSystem'] == true,
      );
}

class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  static const _groupKey = 'rokkha_family_group';

  String? _groupName;
  String? _inviteCode;
  String? _myLastLocation;
  bool _updatingLoc = false;
  List<_FamilyMessage> _messages = const [];

  final _createNameCtrl = TextEditingController();
  final _joinCodeCtrl = TextEditingController();
  final _msgCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadSavedGroup();
  }

  @override
  void dispose() {
    _createNameCtrl.dispose();
    _joinCodeCtrl.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSavedGroup() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_groupKey);
    if (raw == null) return;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _groupName = data['name'] as String?;
        _inviteCode = data['code'] as String?;
        _myLastLocation = data['lastLocation'] as String?;
        _messages = (data['messages'] as List<dynamic>? ?? const [])
            .map((e) => _FamilyMessage.fromJson(e as Map<String, dynamic>))
            .toList();
      });
    } catch (_) {}
  }

  Future<void> _persistGroup() async {
    final prefs = await SharedPreferences.getInstance();
    if (_groupName == null) {
      await prefs.remove(_groupKey);
      return;
    }
    await prefs.setString(
      _groupKey,
      jsonEncode({
        'name': _groupName,
        'code': _inviteCode,
        'lastLocation': _myLastLocation,
        'messages': _messages.map((m) => m.toJson()).toList(),
      }),
    );
  }

  String _nowLabel() {
    final now = DateTime.now();
    final h = now.hour.toString().padLeft(2, '0');
    final m = now.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  Future<void> _createGroup(bool isBn) async {
    final name = _createNameCtrl.text.trim();
    if (name.isEmpty) return;
    final rng = Random();
    final code = 'RKK-${1000 + rng.nextInt(9000)}';
    setState(() {
      _groupName = name;
      _inviteCode = code;
      _messages = [
        _FamilyMessage(
          sender: 'System',
          text: isBn
              ? 'গ্রুপ "$name" তৈরি হয়েছে। কোড: $code'
              : 'Group "$name" created. Share code $code with family.',
          time: _nowLabel(),
          isSystem: true,
        ),
      ];
    });
    _createNameCtrl.clear();
    await _persistGroup();
  }

  Future<void> _joinGroup(bool isBn) async {
    final code = _joinCodeCtrl.text.trim().toUpperCase();
    if (code.isEmpty) return;
    setState(() {
      _groupName = isBn ? 'পরিবার নিরাপত্তা গ্রুপ' : 'Family Safety Group';
      _inviteCode = code;
      _messages = [
        _FamilyMessage(
          sender: 'System',
          text: isBn
              ? 'কোড $code দিয়ে গ্রুপে যোগ দিয়েছেন।'
              : 'Joined family group using code $code.',
          time: _nowLabel(),
          isSystem: true,
        ),
      ];
    });
    _joinCodeCtrl.clear();
    await _persistGroup();
  }

  Future<void> _updateMyLocation(bool isBn) async {
    setState(() => _updatingLoc = true);
    final state = context.read<AppState>();
    final sender = state.currentUser?.name ?? (isBn ? 'আমি' : 'Me');
    try {
      final loc = await state.location.getCurrentLocation();
      final coords =
          '${loc.lat.toStringAsFixed(4)}, ${loc.lng.toStringAsFixed(4)}';
      if (!mounted) return;
      setState(() {
        _myLastLocation = coords;
        _messages = [
          ..._messages,
          _FamilyMessage(
            sender: sender,
            text: isBn
                ? 'অবস্থান আপডেট (নিরাপদ): $coords'
                : 'Location updated (Safe): $coords',
            time: _nowLabel(),
          ),
        ];
        _updatingLoc = false;
      });
      await _persistGroup();
    } catch (e) {
      if (!mounted) return;
      setState(() => _updatingLoc = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Future<void> _sendMessage(bool isBn) async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    final sender =
        context.read<AppState>().currentUser?.name ?? (isBn ? 'আমি' : 'Me');
    setState(() {
      _messages = [
        ..._messages,
        _FamilyMessage(sender: sender, text: text, time: _nowLabel()),
      ];
    });
    _msgCtrl.clear();
    await _persistGroup();
  }

  Future<void> _leaveGroup() async {
    setState(() {
      _groupName = null;
      _inviteCode = null;
      _myLastLocation = null;
      _messages = const [];
    });
    await _persistGroup();
  }

  @override
  Widget build(BuildContext context) {
    final isBn = context.watch<AppState>().isBn;

    if (_groupName == null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: RokkhaColors.forestDeep,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isBn ? 'পরিবার নিরাপত্তা ও চ্যাট' : 'Family Safety & Chat',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isBn
                      ? 'পরিবারের সদস্যদের সাথে গ্রুপ তৈরি করুন বা যোগ দিন এবং বন্যার সময় লাইভ অবস্থান শেয়ার করুন।'
                      : 'Create or join a family group to share your live location and check in during floods.',
                  style: const TextStyle(
                    color: RokkhaColors.mist,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Create Group Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isBn ? 'নতুন পরিবার গ্রুপ তৈরি করুন' : 'Create a Family Group',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: RokkhaColors.forestDeep,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _createNameCtrl,
                    decoration: InputDecoration(
                      labelText: isBn
                          ? 'গ্রুপের নাম (যেমন: আমাদের পরিবার)'
                          : 'Group Name (e.g. Rahman Family)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: RokkhaColors.brand,
                    ),
                    onPressed: () => _createGroup(isBn),
                    icon: const Icon(Icons.group_add_outlined, size: 18),
                    label: Text(isBn ? 'গ্রুপ তৈরি করুন' : 'Create Group'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Join Group Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isBn ? 'কোড দিয়ে গ্রুপে যোগ দিন' : 'Join Existing Group',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: RokkhaColors.forestDeep,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _joinCodeCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: isBn
                          ? 'আমন্ত্রণ কোড (যেমন: RKK-4821)'
                          : 'Invite Code (e.g. RKK-4821)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => _joinGroup(isBn),
                    icon: const Icon(Icons.login, size: 18),
                    label: Text(isBn ? 'যোগ দিন' : 'Join Group'),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    // Active Family Group View
    return Column(
      children: [
        // Group Header + Share Code + Update Location
        Container(
          margin: const EdgeInsets.fromLTRB(14, 12, 14, 8),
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
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _groupName!,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: RokkhaColors.forestDeep,
                          ),
                        ),
                        const SizedBox(height: 2),
                        GestureDetector(
                          onTap: () {
                            Clipboard.setData(
                                ClipboardData(text: _inviteCode ?? ''));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(isBn
                                    ? 'কোড কপি হয়েছে: $_inviteCode'
                                    : 'Copied invite code: $_inviteCode'),
                              ),
                            );
                          },
                          child: Text(
                            '${isBn ? "কোড" : "Invite Code"}: $_inviteCode (${isBn ? "কপি" : "tap to copy"})',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: RokkhaColors.brand,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: isBn ? 'গ্রুপ ছাড়ুন' : 'Leave group',
                    icon: const Icon(Icons.logout,
                        size: 20, color: RokkhaColors.danger),
                    onPressed: _leaveGroup,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: RokkhaColors.brand,
                        minimumSize: const Size(0, 42),
                      ),
                      onPressed:
                          _updatingLoc ? null : () => _updateMyLocation(isBn),
                      icon: _updatingLoc
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.my_location, size: 16),
                      label: Text(
                        isBn
                            ? 'আমার অবস্থান আপডেট করুন'
                            : 'Update My Location',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                ],
              ),
              if (_myLastLocation != null) ...[
                const SizedBox(height: 6),
                Text(
                  '${isBn ? "সর্বশেষ অবস্থান" : "Last shared"}: $_myLastLocation',
                  style: const TextStyle(
                      fontSize: 11.5, color: RokkhaColors.muted),
                ),
              ],
            ],
          ),
        ),

        // Chat Messages
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
            itemCount: _messages.length,
            itemBuilder: (_, i) {
              final m = _messages[i];
              if (m.isSystem) {
                return Center(
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: RokkhaColors.limestone,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      m.text,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 11.5, color: RokkhaColors.muted),
                    ),
                  ),
                );
              }
              return Align(
                alignment: Alignment.centerRight,
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: RokkhaColors.brandSoft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: RokkhaColors.brand.withAlpha(55)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${m.sender} · ${m.time}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: RokkhaColors.brandStrong,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        m.text,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: RokkhaColors.forestDeep,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        // Chat Input Bar (cleared above notched SOS navbar)
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 104),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _msgCtrl,
                  decoration: InputDecoration(
                    hintText: isBn
                        ? 'পরিবারকে বার্তা লিখুন...'
                        : 'Message your family...',
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                  ),
                  onSubmitted: (_) => _sendMessage(isBn),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: RokkhaColors.forestDeep,
                ),
                onPressed: () => _sendMessage(isBn),
                icon: const Icon(Icons.send, size: 18, color: Colors.white),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
