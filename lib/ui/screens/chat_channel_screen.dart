import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stream_chat_flutter/stream_chat_flutter.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../data/models/family_chat.dart';
import '../../data/services/auth_service.dart';
import '../../state/app_state.dart';
import '../widgets/sos_banner.dart';
import 'group_settings_screen.dart';

class ChatChannelScreen extends StatefulWidget {
  const ChatChannelScreen({
    super.key,
    required this.channelType,
    required this.channelId,
    required this.title,
    required this.memberIds,
    this.group,
  });

  final String channelType;
  final String channelId;
  final String title;
  final List<String> memberIds;
  final FamilyGroup? group;

  @override
  State<ChatChannelScreen> createState() => _ChatChannelScreenState();
}

class _ChatChannelScreenState extends State<ChatChannelScreen> {
  Channel? _channel;
  bool _isWatching = true;
  bool _localMode = false;
  List<Map<String, dynamic>> _localMessages = [];
  String? _localGroupName;
  String? _localGroupImagePath;
  Map<String, String> _localNicknames = {};
  String? _error;

  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final FocusNode _inputFocus = FocusNode();
  final AudioRecorder _recorder = AudioRecorder();

  Message? _replyingTo;
  bool _sending = false;
  bool _hasText = false;
  bool _isRecording = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;

  @override
  void initState() {
    super.initState();
    context.read<AppState>().setActiveChatChannel(widget.channelId);
    _msgCtrl.addListener(() {
      final has = _msgCtrl.text.trim().isNotEmpty;
      if (has != _hasText && mounted) {
        setState(() => _hasText = has);
      }
    });
    _initChannel();
  }

  @override
  void dispose() {
    context.read<AppState>().setActiveChatChannel(null);
    _recordTimer?.cancel();
    _recorder.dispose();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  String get _localMsgsKey => 'rokkha_local_chat_msgs_${widget.channelId}';

  Future<void> _loadLocalMessages() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_localMsgsKey);
    if (raw == null || raw.isEmpty) {
      _localMessages = [];
    } else {
      try {
        final list = jsonDecode(raw) as List<dynamic>;
        _localMessages =
            list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      } catch (_) {
        _localMessages = [];
      }
    }

    final metaRaw =
        prefs.getString('rokkha_local_group_meta_${widget.channelId}');
    if (metaRaw != null && metaRaw.isNotEmpty) {
      try {
        final meta = jsonDecode(metaRaw) as Map<String, dynamic>;
        _localGroupName = meta['name'] as String?;
        _localGroupImagePath = meta['image_path'] as String?;
      } catch (_) {}
    }

    final nickRaw =
        prefs.getString('rokkha_local_nicknames_${widget.channelId}');
    if (nickRaw != null && nickRaw.isNotEmpty) {
      try {
        final nicks = jsonDecode(nickRaw) as Map<String, dynamic>;
        _localNicknames =
            nicks.map((k, v) => MapEntry(k.toString(), v.toString()));
      } catch (_) {}
    }
    if (mounted) setState(() {});
  }

  Future<void> _appendLocalMessage(Map<String, dynamic> msg) async {
    setState(() => _localMessages.add(msg));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_localMsgsKey, jsonEncode(_localMessages));
  }

  Future<void> _sendLocalMessage() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    final state = context.read<AppState>();
    final user = state.currentUser;
    if (user == null) return;
    _msgCtrl.clear();
    await _appendLocalMessage({
      'id': 'm_${DateTime.now().millisecondsSinceEpoch}',
      'user_id': user.id,
      'user_name': user.name,
      'text': text,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> _openGroupSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GroupSettingsScreen(
          channel: _channel,
          channelId: widget.channelId,
          group: widget.group,
          initialTitle: _localGroupName ?? widget.title,
        ),
      ),
    );
    if (_localMode) {
      await _loadLocalMessages();
    } else if (mounted) {
      setState(() {});
    }
  }

  Future<void> _initChannel() async {
    final state = context.read<AppState>();
    final token = await state.auth.getToken();
    if (AuthService.isLocalToken(token)) {
      await _loadLocalMessages();
      if (mounted) {
        setState(() {
          _localMode = true;
          _isWatching = false;
        });
      }
      return;
    }
    try {
      if (!state.streamChat.isConnected) {
        final payload = await state.familyChat.getChatToken();
        await state.streamChat.connectWithPayload(payload);
      }
      final ch = state.streamChat.channelFor(
        widget.channelType,
        widget.channelId,
      );
      if (ch == null) {
        await _loadLocalMessages();
        if (mounted) {
          setState(() {
            _localMode = true;
            _isWatching = false;
          });
        }
        return;
      }
      await ch.watch();
      await ch.markRead();
      await state.refreshActiveSos();
      if (mounted) {
        setState(() {
          _channel = ch;
          _isWatching = false;
        });
      }
    } catch (_) {
      await _loadLocalMessages();
      if (mounted) {
        setState(() {
          _localMode = true;
          _isWatching = false;
        });
      }
    }
  }

  Map<String, String> get _nicknames {
    final raw = _channel?.extraData['rokkha_nicknames'];
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v.toString()));
    }
    return const {};
  }

  String _displayName(User? user) {
    if (user == null) return 'Member';
    final nick = _nicknames[user.id];
    if (nick != null && nick.trim().isNotEmpty) return nick.trim();
    return user.name.isNotEmpty ? user.name : user.id;
  }

  String? _senderAvatarUrl(User? user) {
    if (user == null) return null;
    final img = user.image;
    if (img != null && img.trim().isNotEmpty) return img.trim();
    final members = widget.group?.members;
    if (members != null) {
      for (final m in members) {
        if (m.userId == user.id &&
            m.avatarUrl != null &&
            m.avatarUrl!.trim().isNotEmpty) {
          return m.avatarUrl!.trim();
        }
      }
    }
    return null;
  }

  Future<void> _shareLocation() async {
    final ch = _channel;
    if (ch == null && !_localMode) return;
    final state = context.read<AppState>();
    try {
      final pos = await state.location.getCurrentLocation();
      if (_localMode) {
        final user = state.currentUser;
        if (user == null) return;
        final label = user.locationLabel ?? 'Current Location';
        await _appendLocalMessage({
          'id': 'loc_${DateTime.now().millisecondsSinceEpoch}',
          'user_id': user.id,
          'user_name': user.name,
          'event': 'location',
          'lat': pos.lat,
          'lng': pos.lng,
          'location_label': label,
          'text':
              '📍 Shared Location: $label (${pos.lat.toStringAsFixed(5)}, ${pos.lng.toStringAsFixed(5)})',
          'created_at': DateTime.now().toIso8601String(),
        });
        return;
      }
      await state.streamChat.sendLocationMessage(
        channel: ch!,
        lat: pos.lat,
        lng: pos.lng,
        label: state.currentUser?.locationLabel,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not retrieve GPS location: $e'),
          backgroundColor: RokkhaColors.dangerAccent,
        ),
      );
    }
  }

  Future<void> _sendTextMessage() async {
    final ch = _channel;
    final text = _msgCtrl.text.trim();
    if (ch == null || text.isEmpty || _sending) return;

    final quoted = _replyingTo;
    setState(() {
      _sending = true;
      _msgCtrl.clear();
      _replyingTo = null;
    });
    try {
      await ch.sendMessage(
        Message(
          text: text,
          quotedMessageId: quoted?.id,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not send message: $e'),
            backgroundColor: RokkhaColors.dangerAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _sendPhoto(ImageSource source) async {
    final ch = _channel;
    if (ch == null && !_localMode) return;
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (picked == null) return;

    setState(() => _sending = true);
    try {
      if (_localMode) {
        if (!mounted) return;
        final user = context.read<AppState>().currentUser;
        if (user != null) {
          await _appendLocalMessage({
            'id': 'img_${DateTime.now().millisecondsSinceEpoch}',
            'user_id': user.id,
            'user_name': user.name,
            'event': 'image',
            'image_path': picked.path,
            'text': '',
            'created_at': DateTime.now().toIso8601String(),
          });
        }
        return;
      }
      final bytes = await picked.readAsBytes();
      final res = await ch!.sendImage(
        AttachmentFile(
          path: picked.path,
          name: picked.name,
          size: bytes.length,
          bytes: bytes,
        ),
      );
      await ch.sendMessage(
        Message(
          quotedMessageId: _replyingTo?.id,
          attachments: [
            Attachment(
              type: 'image',
              imageUrl: res.file,
            ),
          ],
        ),
      );
      if (mounted) setState(() => _replyingTo = null);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not send photo: $e'),
            backgroundColor: RokkhaColors.dangerAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _startVoiceRecording() async {
    if (_sending || _isRecording) return;
    try {
      final permitted = await _recorder.hasPermission();
      if (!permitted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Microphone permission is required for voice messages.'),
              backgroundColor: RokkhaColors.dangerAccent,
            ),
          );
        }
        return;
      }
      final dir = await getTemporaryDirectory();
      final path =
          '${dir.path}/rokkha_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 96000),
        path: path,
      );
      _recordTimer?.cancel();
      setState(() {
        _isRecording = true;
        _recordSeconds = 0;
      });
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && _isRecording) {
          setState(() => _recordSeconds++);
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not start recording: $e'),
            backgroundColor: RokkhaColors.dangerAccent,
          ),
        );
      }
    }
  }

  Future<void> _cancelVoiceRecording() async {
    _recordTimer?.cancel();
    setState(() {
      _isRecording = false;
      _recordSeconds = 0;
    });
    try {
      final path = await _recorder.stop();
      if (path != null) {
        final f = File(path);
        if (await f.exists()) await f.delete();
      }
    } catch (_) {}
  }

  Future<void> _stopAndSendVoiceRecording() async {
    final ch = _channel;
    if ((ch == null && !_localMode) || !_isRecording) return;
    _recordTimer?.cancel();
    setState(() {
      _isRecording = false;
      _sending = true;
    });
    try {
      final path = await _recorder.stop();
      if (path == null) return;
      final file = File(path);
      if (!await file.exists()) return;
      if (_localMode) {
        if (!mounted) return;
        final user = context.read<AppState>().currentUser;
        if (user != null) {
          await _appendLocalMessage({
            'id': 'voice_${DateTime.now().millisecondsSinceEpoch}',
            'user_id': user.id,
            'user_name': user.name,
            'event': 'voice',
            'voice_path': path,
            'duration_s': _recordSeconds,
            'text': '🎤 Voice message (${_recordSeconds}s)',
            'created_at': DateTime.now().toIso8601String(),
          });
        }
        return;
      }
      final bytes = await file.readAsBytes();
      final res = await ch!.sendFile(
        AttachmentFile(
          path: path,
          name: 'voice_${DateTime.now().millisecondsSinceEpoch}.m4a',
          size: bytes.length,
          bytes: bytes,
        ),
      );
      await ch.sendMessage(
        Message(
          quotedMessageId: _replyingTo?.id,
          attachments: [
            Attachment(
              type: 'voiceRecording',
              assetUrl: res.file,
            ),
          ],
        ),
      );
      if (mounted) setState(() => _replyingTo = null);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not send voice message: $e'),
            backgroundColor: RokkhaColors.dangerAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
          _recordSeconds = 0;
        });
      }
    }
  }

  Future<void> _openAttachMenu() async {
    final isBn = context.read<AppState>().isBn;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: RokkhaColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: RokkhaColors.brandSoft,
                  child: Icon(Icons.photo_library_outlined,
                      color: RokkhaColors.forestDeep),
                ),
                title: Text(isBn ? 'গ্যালারি থেকে ছবি' : 'Photo from Gallery'),
                onTap: () {
                  Navigator.pop(ctx);
                  _sendPhoto(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: RokkhaColors.brandSoft,
                  child: Icon(Icons.location_on_outlined,
                      color: RokkhaColors.forestDeep),
                ),
                title: Text(
                    isBn ? 'বর্তমান অবস্থান শেয়ার করুন' : 'Share Current Location'),
                onTap: () {
                  Navigator.pop(ctx);
                  _shareLocation();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleReaction(Message msg, String type) async {
    final ch = _channel;
    if (ch == null) return;
    final existing = msg.ownReactions?.where((r) => r.type == type).firstOrNull;
    try {
      if (existing != null) {
        await ch.deleteReaction(msg, existing);
      } else {
        await ch.sendReaction(msg, Reaction(type: type));
      }
    } catch (_) {}
  }

  Future<void> _showMessageActions(Message msg, bool isMine) async {
    final isBn = context.read<AppState>().isBn;
    const quickReactions = [
      ('love', '❤️'),
      ('like', '👍'),
      ('haha', '😂'),
      ('wow', '😮'),
      ('sad', '😢'),
      ('pray', '🙏'),
    ];
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: RokkhaColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Quick Emoji Reaction Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: quickReactions.map((pair) {
                  final selected =
                      msg.ownReactions?.any((r) => r.type == pair.$1) ?? false;
                  return InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      Navigator.pop(ctx);
                      _toggleReaction(msg, pair.$1);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: selected
                            ? RokkhaColors.brandSoft
                            : Colors.transparent,
                        shape: BoxShape.circle,
                      ),
                      child: Text(pair.$2, style: const TextStyle(fontSize: 24)),
                    ),
                  );
                }).toList(),
              ),
              const Divider(height: 18, color: RokkhaColors.border),
              ListTile(
                leading: const Icon(Icons.reply_rounded,
                    color: RokkhaColors.forestDeep),
                title: Text(isBn ? 'উত্তর দিন' : 'Reply'),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _replyingTo = msg);
                  _inputFocus.requestFocus();
                },
              ),
              ListTile(
                leading: Icon(
                  msg.pinned ? Icons.push_pin : Icons.push_pin_outlined,
                  color: RokkhaColors.forestDeep,
                ),
                title: Text(
                  msg.pinned
                      ? (isBn ? 'পিন সরান' : 'Unpin Message')
                      : (isBn ? 'বার্তা পিন করুন' : 'Pin Message'),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  if (msg.pinned) {
                    await _channel?.unpinMessage(msg);
                  } else {
                    await _channel?.pinMessage(msg);
                  }
                },
              ),
              if ((msg.text ?? '').trim().isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.copy_outlined,
                      color: RokkhaColors.forestDeep),
                  title: Text(isBn ? 'কপি করুন' : 'Copy Text'),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: msg.text!.trim()));
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Copied to clipboard')),
                    );
                  },
                ),
              if (isMine)
                ListTile(
                  leading: const Icon(Icons.delete_outline,
                      color: RokkhaColors.dangerAccent),
                  title: Text(
                    isBn ? 'মুছে ফেলুন' : 'Delete Message',
                    style: const TextStyle(color: RokkhaColors.dangerAccent),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _channel?.deleteMessage(msg);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleMarkSafe(ActiveSosRecord sos) async {
    final state = context.read<AppState>();
    final confirmed = await showConfirmSafeDialog(context, isBn: state.isBn);
    if (!confirmed) return;

    try {
      await state.resolveMySos(sos.id);
      if (_localMode) {
        await _loadLocalMessages();
        if (mounted) setState(() {});
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            state.isBn
                ? 'আপনাকে নিরাপদ হিসেবে চিহ্নিত করা হয়েছে।'
                : 'Marked as safe. Emergency resolved.',
          ),
          backgroundColor: RokkhaColors.brand,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not resolve SOS (kept active): $e'),
          backgroundColor: RokkhaColors.dangerAccent,
        ),
      );
    }
  }

  void _openPhotoViewer(String url) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            InteractiveViewer(
              child: Center(
                child: (url.startsWith('http://') || url.startsWith('https://'))
                    ? Image.network(url, fit: BoxFit.contain)
                    : Image.file(File(url), fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                onPressed: () => Navigator.pop(ctx),
                icon: const Icon(Icons.close, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final activeSosList = state.activeSosForMembers(widget.memberIds);
    final hasEmergency = activeSosList.isNotEmpty;
    final primarySos = hasEmergency ? activeSosList.first : null;
    final streamClient = state.streamChat.client;

    final appBarBg =
        hasEmergency ? RokkhaColors.dangerAccent : RokkhaColors.forestDeep;
    final groupImg = _channel?.extraData['image'] as String?;
    final headerTitle = _localGroupName ?? _channel?.name ?? widget.title;
    final ImageProvider? headerAvatar = (_localGroupImagePath != null &&
            _localGroupImagePath!.isNotEmpty &&
            File(_localGroupImagePath!).existsSync())
        ? FileImage(File(_localGroupImagePath!))
        : (groupImg != null && groupImg.isNotEmpty)
            ? NetworkImage(groupImg)
            : null;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor:
            hasEmergency ? RokkhaColors.dangerSoft : RokkhaColors.page,
        appBar: AppBar(
          backgroundColor: appBarBg,
          foregroundColor: Colors.white,
          titleSpacing: 0,
          title: InkWell(
            onTap: (_channel != null || _localMode) ? _openGroupSettings : null,
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: Colors.white.withAlpha(35),
                  backgroundImage: headerAvatar,
                  child: headerAvatar == null
                      ? const Icon(Icons.groups_rounded,
                          color: Colors.white, size: 20)
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        headerTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        hasEmergency
                            ? (state.isBn
                                ? 'জরুরি সতর্কতা সক্রিয়'
                                : 'EMERGENCY ACTIVE')
                            : '${widget.memberIds.length} ${state.isBn ? 'সদস্য' : 'members'}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            IconButton(
              tooltip: state.isBn ? 'অবস্থান শেয়ার করুন' : 'Share Location',
              icon: const Icon(Icons.location_on_outlined),
              onPressed:
                  (_channel != null || _localMode) ? _shareLocation : null,
            ),
            IconButton(
              tooltip: state.isBn ? 'গ্রুপ সেটিংস' : 'Group Settings',
              icon: const Icon(Icons.settings_outlined),
              onPressed:
                  (_channel != null || _localMode) ? _openGroupSettings : null,
            ),
          ],
        ),
        body: Column(
          children: [
            if (primarySos != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                child: ActiveSosEmergencyBanner(
                  sos: primarySos,
                  isBusy: state.isSosBusy,
                  isBn: state.isBn,
                  onMarkSafe: () => _handleMarkSafe(primarySos),
                ),
              ),
            Expanded(
              child: _buildChatBody(streamClient, state),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocalChatBody(AppState appState) {
    final myId = appState.currentUser?.id;
    return Column(
      children: [
        Expanded(
          child: _localMessages.isEmpty
              ? Center(
                  child: Text(
                    appState.isBn
                        ? 'পরিবারের সদস্যদের সাথে চ্যাট শুরু করুন।'
                        : 'No messages yet. Say hello to your family!',
                    style: const TextStyle(color: RokkhaColors.muted),
                  ),
                )
              : ListView.builder(
                  controller: _scrollCtrl,
                  reverse: true,
                  padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
                  itemCount: _localMessages.length,
                  itemBuilder: (context, idx) {
                    final m = _localMessages[_localMessages.length - 1 - idx];
                    final event = m['event'] as String?;
                    if (event == 'sos_activated') {
                      return _buildLocalSosActivatedCard(m, appState.isBn);
                    }
                    if (event == 'sos_resolved') {
                      return _buildLocalSosResolvedCard(m);
                    }
                    return _buildLocalMessageBubble(m, myId, appState.isBn);
                  },
                ),
        ),
        _buildComposer(appState, onSendText: _sendLocalMessage),
      ],
    );
  }

  Widget _buildLocalSosActivatedCard(Map<String, dynamic> m, bool isBn) {
    final lat = (m['lat'] as num?)?.toDouble();
    final lng = (m['lng'] as num?)?.toDouble();
    final text = m['text'] as String? ?? '';
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: RokkhaColors.dangerSoft,
        border: Border.all(color: RokkhaColors.dangerAccent, width: 1.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            text,
            style: const TextStyle(
              color: RokkhaColors.dangerAccent,
              fontWeight: FontWeight.w700,
              height: 1.4,
            ),
          ),
          if (lat != null && lng != null) ...[
            const SizedBox(height: 10),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: RokkhaColors.forestDeep,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              onPressed: () {
                Navigator.of(context).popUntil((route) => route.isFirst);
                context.read<AppState>().openMapAtLocation(
                      lat: lat,
                      lng: lng,
                      label: 'SOS Last Location',
                    );
              },
              icon: const Icon(Icons.location_on_rounded, size: 16),
              label: Text(
                isBn ? 'সর্বশেষ অবস্থান' : 'Last Location',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLocalSosResolvedCard(Map<String, dynamic> m) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: RokkhaColors.brandSoft,
        border: Border.all(color: RokkhaColors.brand),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        m['text'] as String? ?? '',
        style: const TextStyle(
          color: RokkhaColors.forestDeep,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildLocalMessageBubble(
    Map<String, dynamic> m,
    String? myId,
    bool isBn,
  ) {
    final senderId = m['user_id'] as String? ?? '';
    final isMine = senderId == myId;
    final rawName = m['user_name'] as String? ?? 'Member';
    final nick = _localNicknames[senderId];
    final senderName = (nick != null && nick.trim().isNotEmpty)
        ? nick.trim()
        : rawName;
    final bubbleColor = isMine ? RokkhaColors.forestDeep : RokkhaColors.surface;
    final textColor = isMine ? Colors.white : RokkhaColors.ink;
    final timeColor = isMine ? Colors.white70 : RokkhaColors.muted;
    final createdAt = DateTime.tryParse(m['created_at'] as String? ?? '') ??
        DateTime.now();
    final timeStr = DateFormat('HH:mm').format(createdAt.toLocal());
    final imagePath = m['image_path'] as String?;
    final lat = (m['lat'] as num?)?.toDouble();
    final lng = (m['lng'] as num?)?.toDouble();
    final locLabel = m['location_label'] as String?;
    final text = m['text'] as String? ?? '';

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isMine)
            Padding(
              padding: const EdgeInsets.only(top: 3, right: 6),
              child: CircleAvatar(
                radius: 14,
                backgroundColor: RokkhaColors.brandSoft,
                child: Text(
                  senderName.isNotEmpty ? senderName[0].toUpperCase() : 'M',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: RokkhaColors.forestDeep,
                  ),
                ),
              ),
            ),
          Flexible(
            child: Container(
              margin: EdgeInsets.only(
                top: 3,
                bottom: 3,
                left: isMine ? 54 : 0,
                right: isMine ? 4 : 54,
              ),
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
              decoration: BoxDecoration(
                color: bubbleColor,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(14),
                  topRight: const Radius.circular(14),
                  bottomLeft: Radius.circular(isMine ? 14 : 4),
                  bottomRight: Radius.circular(isMine ? 4 : 14),
                ),
                border: isMine ? null : Border.all(color: RokkhaColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isMine)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        senderName,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: RokkhaColors.brandStrong,
                        ),
                      ),
                    ),
                  if (imagePath != null && imagePath.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: GestureDetector(
                        onTap: () => _openPhotoViewer(imagePath),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: 230,
                              maxHeight: 250,
                            ),
                            child: Image.file(
                              File(imagePath),
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  Container(
                                width: 180,
                                height: 120,
                                color: RokkhaColors.brandSoft,
                                child: const Icon(Icons.broken_image_outlined),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (lat != null && lng != null)
                    InkWell(
                      onTap: () {
                        Navigator.of(context).popUntil((r) => r.isFirst);
                        context.read<AppState>().openMapAtLocation(
                              lat: lat,
                              lng: lng,
                              label: locLabel ?? 'Shared Location',
                            );
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 4),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: isMine
                              ? Colors.white.withAlpha(28)
                              : RokkhaColors.brandSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.location_on_rounded,
                              size: 16,
                              color: isMine ? Colors.white : RokkhaColors.brand,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                locLabel ??
                                    '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (text.isNotEmpty)
                    Text(
                      text,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 14,
                        height: 1.35,
                      ),
                    ),
                  const SizedBox(height: 3),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        timeStr,
                        style: TextStyle(fontSize: 10, color: timeColor),
                      ),
                      if (isMine) ...[
                        const SizedBox(width: 3),
                        Icon(
                          Icons.done_all_rounded,
                          size: 13,
                          color: timeColor,
                        ),
                      ],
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

  Widget _buildChatBody(StreamChatClient? streamClient, AppState appState) {
    if (_isWatching) {
      return const Center(
        child: CircularProgressIndicator(color: RokkhaColors.forest),
      );
    }
    if (_localMode) {
      return _buildLocalChatBody(appState);
    }
    if (_error != null || streamClient == null || _channel == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.chat_bubble_outline,
                  size: 40, color: RokkhaColors.muted),
              const SizedBox(height: 12),
              Text(
                _error ?? 'Chat is unavailable right now.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: RokkhaColors.muted),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    _error = null;
                    _isWatching = true;
                  });
                  _initChannel();
                },
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final myId = streamClient.state.currentUser?.id;

    return Column(
      children: [
        // Pinned Message Banner
        StreamBuilder<List<Message>>(
          stream: _channel!.state?.pinnedMessagesStream,
          initialData: _channel!.state?.pinnedMessages ?? const [],
          builder: (context, snap) {
            final pinned = snap.data ?? const <Message>[];
            if (pinned.isEmpty) return const SizedBox.shrink();
            final latest = pinned.first;
            final snippet = (latest.text ?? '').trim().isNotEmpty
                ? latest.text!.trim()
                : '📷 Photo';
            return Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: const BoxDecoration(
                color: RokkhaColors.brandSoft,
                border: Border(
                  bottom: BorderSide(color: RokkhaColors.border),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.push_pin_rounded,
                    size: 16,
                    color: RokkhaColors.brand,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pinned • ${_displayName(latest.user)}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: RokkhaColors.brandStrong,
                          ),
                        ),
                        Text(
                          snippet,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: RokkhaColors.forestDeep,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Unpin',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: () => _channel!.unpinMessage(latest),
                  ),
                ],
              ),
            );
          },
        ),

        // WhatsApp-style Message List
        Expanded(
          child: StreamBuilder<List<Message>>(
            stream: _channel!.state?.messagesStream,
            initialData: _channel!.state?.messages ?? const [],
            builder: (context, snap) {
              final allMsgs = (snap.data ?? const <Message>[])
                  .where((m) => !m.isDeleted)
                  .toList();
              if (allMsgs.isEmpty) {
                return Center(
                  child: Text(
                    appState.isBn
                        ? 'এখনও কোনো বার্তা নেই। কথোপকথন শুরু করুন!'
                        : 'No messages yet. Say hello to your family!',
                    style: const TextStyle(color: RokkhaColors.muted),
                  ),
                );
              }
              return ListView.builder(
                controller: _scrollCtrl,
                reverse: true,
                padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
                itemCount: allMsgs.length,
                itemBuilder: (context, idx) {
                  final msg = allMsgs[allMsgs.length - 1 - idx];
                  final isMine = msg.user?.id == myId;
                  final sosEvent = msg.extraData['rokkha_sos_event'];

                  if (sosEvent == 'activated') {
                    return _buildSosActivatedCard(msg, appState.isBn);
                  }
                  if (sosEvent == 'resolved') {
                    return _buildSosResolvedCard(msg);
                  }

                  return _WhatsAppMessageBubble(
                    message: msg,
                    isMine: isMine,
                    senderName: _displayName(msg.user),
                    senderAvatarUrl: _senderAvatarUrl(msg.user),
                    quotedSenderName: msg.quotedMessage != null
                        ? (msg.quotedMessage!.user?.id == myId
                            ? 'You'
                            : _displayName(msg.quotedMessage!.user))
                        : null,
                    onReply: () {
                      setState(() => _replyingTo = msg);
                      _inputFocus.requestFocus();
                    },
                    onLongPress: () => _showMessageActions(msg, isMine),
                    onTapImage: _openPhotoViewer,
                  );
                },
              );
            },
          ),
        ),

        // Reply Preview Bar (when replying)
        if (_replyingTo != null)
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            decoration: const BoxDecoration(
              color: RokkhaColors.surface,
              border: Border(top: BorderSide(color: RokkhaColors.border)),
            ),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 36,
                  decoration: BoxDecoration(
                    color: RokkhaColors.brand,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _replyingTo!.user?.id == myId
                            ? 'Replying to You'
                            : 'Replying to ${_displayName(_replyingTo!.user)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: RokkhaColors.brandStrong,
                        ),
                      ),
                      Text(
                        (_replyingTo!.text ?? '').trim().isNotEmpty
                            ? _replyingTo!.text!.trim()
                            : '📷 Photo',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: RokkhaColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _replyingTo = null),
                  icon: const Icon(Icons.close, size: 18),
                ),
              ],
            ),
          ),

        // WhatsApp-style Bottom Composer (in Rokkha colors, no call/video)
        _buildComposer(appState, onSendText: _sendTextMessage),
      ],
    );
  }

  Widget _buildComposer(
    AppState appState, {
    required VoidCallback onSendText,
  }) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
        color: RokkhaColors.page,
        child: _isRecording
            ? Row(
                children: [
                  IconButton(
                    tooltip: 'Cancel recording',
                    onPressed: _cancelVoiceRecording,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: RokkhaColors.dangerAccent,
                      size: 26,
                    ),
                  ),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 11),
                      decoration: BoxDecoration(
                        color: RokkhaColors.surface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                            color: RokkhaColors.dangerAccent.withAlpha(110)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.fiber_manual_record,
                              color: RokkhaColors.dangerAccent, size: 14),
                          const SizedBox(width: 8),
                          Text(
                            'Recording ${_recordSeconds ~/ 60}:${(_recordSeconds % 60).toString().padLeft(2, '0')}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: RokkhaColors.forestDeep,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Material(
                    color: RokkhaColors.brand,
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: _stopAndSendVoiceRecording,
                      customBorder: const CircleBorder(),
                      child: const Padding(
                        padding: EdgeInsets.all(11),
                        child: Icon(
                          Icons.send_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    onPressed: _sending ? null : _openAttachMenu,
                    icon: const Icon(
                      Icons.add_circle_outline_rounded,
                      color: RokkhaColors.forestDeep,
                      size: 26,
                    ),
                  ),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: RokkhaColors.surface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: RokkhaColors.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _msgCtrl,
                              focusNode: _inputFocus,
                              minLines: 1,
                              maxLines: 4,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: InputDecoration(
                                hintText: appState.isBn
                                    ? 'বার্তা লিখুন...'
                                    : 'Message',
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                contentPadding:
                                    const EdgeInsets.symmetric(vertical: 10),
                              ),
                              onSubmitted: (_) => onSendText(),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: _sending
                                ? null
                                : () => _sendPhoto(ImageSource.camera),
                            icon: const Icon(
                              Icons.camera_alt_outlined,
                              color: RokkhaColors.muted,
                              size: 22,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Material(
                    color: RokkhaColors.brand,
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: _sending
                          ? null
                          : (_hasText ? onSendText : _startVoiceRecording),
                      customBorder: const CircleBorder(),
                      child: Padding(
                        padding: const EdgeInsets.all(11),
                        child: _sending
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(
                                _hasText
                                    ? Icons.send_rounded
                                    : Icons.mic_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildSosActivatedCard(Message message, bool isBn) {
    final coords = _extractCoordinates(message);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: RokkhaColors.dangerSoft,
        border: Border.all(color: RokkhaColors.dangerAccent, width: 1.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message.text ?? '',
            style: const TextStyle(
              color: RokkhaColors.dangerAccent,
              fontWeight: FontWeight.w700,
              height: 1.4,
            ),
          ),
          if (coords != null) ...[
            const SizedBox(height: 10),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: RokkhaColors.forestDeep,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              onPressed: () {
                Navigator.of(context).popUntil((route) => route.isFirst);
                context.read<AppState>().openMapAtLocation(
                      lat: coords.$1,
                      lng: coords.$2,
                      label: 'SOS Last Location',
                    );
              },
              icon: const Icon(Icons.location_on_rounded, size: 16),
              label: Text(
                isBn ? 'সর্বশেষ অবস্থান' : 'Last Location',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSosResolvedCard(Message message) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: RokkhaColors.brandSoft,
        border: Border.all(color: RokkhaColors.brand),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        message.text ?? '',
        style: const TextStyle(
          color: RokkhaColors.forestDeep,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  (double, double)? _extractCoordinates(Message message) {
    final extra = message.extraData;
    final latRaw = extra['lat'];
    final lngRaw = extra['lng'];
    if (latRaw is num && lngRaw is num) {
      return (latRaw.toDouble(), lngRaw.toDouble());
    }
    final text = message.text ?? '';
    final match = RegExp(r'\((-?\d+\.\d+),\s*(-?\d+\.\d+)\)').firstMatch(text);
    if (match != null) {
      final lat = double.tryParse(match.group(1) ?? '');
      final lng = double.tryParse(match.group(2) ?? '');
      if (lat != null && lng != null) {
        return (lat, lng);
      }
    }
    return null;
  }
}

class _WhatsAppMessageBubble extends StatelessWidget {
  const _WhatsAppMessageBubble({
    required this.message,
    required this.isMine,
    required this.senderName,
    this.senderAvatarUrl,
    required this.quotedSenderName,
    required this.onReply,
    required this.onLongPress,
    required this.onTapImage,
  });

  final Message message;
  final bool isMine;
  final String senderName;
  final String? senderAvatarUrl;
  final String? quotedSenderName;
  final VoidCallback onReply;
  final VoidCallback onLongPress;
  final ValueChanged<String> onTapImage;

  static ({double lat, double lng, String? label})? _extractSharedLocation(
    Message message,
  ) {
    final extra = message.extraData['rokkha_location'];
    if (extra is Map) {
      final latRaw = extra['lat'];
      final lngRaw = extra['lng'];
      if (latRaw is num && lngRaw is num) {
        return (
          lat: latRaw.toDouble(),
          lng: lngRaw.toDouble(),
          label: extra['label'] as String?,
        );
      }
    }
    final text = message.text ?? '';
    if (text.startsWith('📍 Shared Location')) {
      final match =
          RegExp(r'\((-?\d+\.\d+),\s*(-?\d+\.\d+)\)').firstMatch(text);
      if (match != null) {
        final lat = double.tryParse(match.group(1) ?? '');
        final lng = double.tryParse(match.group(2) ?? '');
        if (lat != null && lng != null) {
          return (lat: lat, lng: lng, label: null);
        }
      }
    }
    return null;
  }

  static String _emojiFor(String type) {
    return switch (type) {
      'love' => '❤️',
      'like' => '👍',
      'haha' => '😂',
      'wow' => '😮',
      'sad' => '😢',
      'angry' => '😠',
      'pray' => '🙏',
      _ => type,
    };
  }

  @override
  Widget build(BuildContext context) {
    final bubbleColor = isMine ? RokkhaColors.forestDeep : RokkhaColors.surface;
    final textColor = isMine ? Colors.white : RokkhaColors.ink;
    final timeColor = isMine ? Colors.white70 : RokkhaColors.muted;
    final timeStr = DateFormat('HH:mm').format(message.createdAt.toLocal());

    final imageUrls = message.attachments
        .where((a) => a.type == 'image')
        .map((a) => a.imageUrl ?? a.assetUrl)
        .whereType<String>()
        .where((u) => u.isNotEmpty)
        .toList();

    final reactions = <String, int>{};
    final groups = message.reactionGroups;
    if (groups != null) {
      for (final entry in groups.entries) {
        if (entry.value.count > 0) {
          reactions[entry.key] = entry.value.count;
        }
      }
    }

    final sharedLocation = _extractSharedLocation(message);

    return Dismissible(
      key: ValueKey('swipe_${message.id}'),
      direction: DismissDirection.startToEnd,
      confirmDismiss: (_) async {
        onReply();
        return false;
      },
      background: const Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: EdgeInsets.only(left: 16),
          child: Icon(Icons.reply_rounded, color: RokkhaColors.forestDeep),
        ),
      ),
      child: Align(
        alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isMine)
              Padding(
                padding: const EdgeInsets.only(top: 3, right: 6),
                child: CircleAvatar(
                  radius: 14,
                  backgroundColor: RokkhaColors.brandSoft,
                  backgroundImage: (senderAvatarUrl != null &&
                          senderAvatarUrl!.isNotEmpty)
                      ? NetworkImage(senderAvatarUrl!)
                      : null,
                  child: (senderAvatarUrl == null || senderAvatarUrl!.isEmpty)
                      ? Text(
                          senderName.isNotEmpty
                              ? senderName[0].toUpperCase()
                              : 'M',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: RokkhaColors.forestDeep,
                          ),
                        )
                      : null,
                ),
              ),
            Flexible(
              child: GestureDetector(
                onLongPress: onLongPress,
                child: Container(
                  margin: EdgeInsets.only(
                    top: 3,
                    bottom: reactions.isNotEmpty ? 14 : 3,
                    left: isMine ? 54 : 0,
                    right: isMine ? 4 : 54,
                  ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
                  decoration: BoxDecoration(
                    color: bubbleColor,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(14),
                      topRight: const Radius.circular(14),
                      bottomLeft: Radius.circular(isMine ? 14 : 4),
                      bottomRight: Radius.circular(isMine ? 4 : 14),
                    ),
                    border: isMine
                        ? null
                        : Border.all(color: RokkhaColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!isMine)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            senderName,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: RokkhaColors.brandStrong,
                            ),
                          ),
                        ),

                      // Quoted Reply Box (WhatsApp style)
                      if (message.quotedMessage != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                          decoration: BoxDecoration(
                            color: isMine
                                ? Colors.black.withAlpha(45)
                                : RokkhaColors.page,
                            borderRadius: BorderRadius.circular(8),
                            border: const Border(
                              left: BorderSide(
                                color: RokkhaColors.brand,
                                width: 3.5,
                              ),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                quotedSenderName ?? 'Member',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: isMine
                                      ? const Color(0xFF9EE5C6)
                                      : RokkhaColors.brandStrong,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                (message.quotedMessage!.text ?? '')
                                        .trim()
                                        .isNotEmpty
                                    ? message.quotedMessage!.text!.trim()
                                    : '📷 Photo',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isMine
                                      ? Colors.white70
                                      : RokkhaColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),

                      // Image Attachments
                      for (final url in imageUrls)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: GestureDetector(
                            onTap: () => onTapImage(url),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxHeight: 220,
                                  minWidth: 160,
                                ),
                                child: Image.network(
                                  url,
                                  fit: BoxFit.cover,
                                  errorBuilder: (c, e, s) => Container(
                                    height: 120,
                                    color: RokkhaColors.brandSoft,
                                    child: const Icon(
                                        Icons.broken_image_outlined),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                      // Voice Message Attachments
                      for (final att in message.attachments.where((a) =>
                          a.type == 'voiceRecording' || a.type == 'audio'))
                        if ((att.assetUrl ?? '').isNotEmpty)
                          _VoiceMessagePlayer(
                            url: att.assetUrl!,
                            isMine: isMine,
                            textColor: textColor,
                          ),

                      // Shared Location Card (with View Location button)
                      if (sharedLocation != null)
                        Container(
                          width: 220,
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: isMine
                                ? Colors.black.withAlpha(45)
                                : RokkhaColors.page,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isMine
                                  ? Colors.white24
                                  : RokkhaColors.border,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor: RokkhaColors.brandSoft,
                                    child: const Icon(
                                      Icons.location_on_rounded,
                                      size: 18,
                                      color: RokkhaColors.dangerAccent,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          context.read<AppState>().isBn
                                              ? 'শেয়ার করা অবস্থান'
                                              : 'Shared Location',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                            color: textColor,
                                          ),
                                        ),
                                        if (sharedLocation.label != null &&
                                            sharedLocation.label!.isNotEmpty)
                                          Text(
                                            sharedLocation.label!,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: timeColor,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: isMine
                                      ? Colors.white
                                      : RokkhaColors.forestDeep,
                                  foregroundColor: isMine
                                      ? RokkhaColors.forestDeep
                                      : Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 7),
                                  minimumSize: const Size.fromHeight(34),
                                ),
                                onPressed: () {
                                  Navigator.of(context)
                                      .popUntil((route) => route.isFirst);
                                  context.read<AppState>().openMapAtLocation(
                                        lat: sharedLocation.lat,
                                        lng: sharedLocation.lng,
                                        label: sharedLocation.label ??
                                            '$senderName • Location',
                                      );
                                },
                                icon: const Icon(Icons.map_outlined, size: 15),
                                label: Text(
                                  context.read<AppState>().isBn
                                      ? 'অবস্থান দেখুন'
                                      : 'View Location',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      // Message Text + Timestamp + Read Ticks
                      Wrap(
                        alignment: WrapAlignment.end,
                        crossAxisAlignment: WrapCrossAlignment.end,
                        spacing: 8,
                        children: [
                          if (sharedLocation == null &&
                              (message.text ?? '').trim().isNotEmpty)
                            Text(
                              message.text!.trim(),
                              style: TextStyle(
                                fontSize: 14.5,
                                color: textColor,
                                height: 1.32,
                              ),
                            ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (message.pinned)
                                Padding(
                                  padding: const EdgeInsets.only(right: 4),
                                  child: Icon(
                                    Icons.push_pin,
                                    size: 12,
                                    color: timeColor,
                                  ),
                                ),
                              Text(
                                timeStr,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: timeColor,
                                ),
                              ),
                              if (isMine) ...[
                                const SizedBox(width: 3),
                                const Icon(
                                  Icons.done_all_rounded,
                                  size: 14,
                                  color: Color(0xFF7BE3B5),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Reaction Pill Badge overlapping bottom corner
                if (reactions.isNotEmpty)
                  Positioned(
                    right: isMine ? 8 : null,
                    left: isMine ? null : 8,
                    bottom: -12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: RokkhaColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: RokkhaColors.border),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black12,
                            blurRadius: 3,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: reactions.entries.map((e) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 1.5),
                            child: Text(
                              e.value > 1
                                  ? '${_emojiFor(e.key)} ${e.value}'
                                  : _emojiFor(e.key),
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          );
                        }).toList(),
                      ),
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
    );
  }
}

class _VoiceMessagePlayer extends StatefulWidget {
  const _VoiceMessagePlayer({
    required this.url,
    required this.isMine,
    required this.textColor,
  });

  final String url;
  final bool isMine;
  final Color textColor;

  @override
  State<_VoiceMessagePlayer> createState() => _VoiceMessagePlayerState();
}

class _VoiceMessagePlayerState extends State<_VoiceMessagePlayer> {
  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _player.playerStateStream.listen((state) {
      if (!mounted) return;
      final completed = state.processingState == ProcessingState.completed;
      if (completed) {
        _player.seek(Duration.zero);
        _player.pause();
      }
      setState(() {
        _playing = state.playing && !completed;
      });
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    try {
      if (_playing) {
        await _player.pause();
      } else {
        if (!_loaded) {
          await _player.setUrl(widget.url);
          _loaded = true;
        }
        await _player.play();
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 190,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Row(
        children: [
          InkWell(
            onTap: _toggle,
            borderRadius: BorderRadius.circular(20),
            child: CircleAvatar(
              radius: 17,
              backgroundColor:
                  widget.isMine ? Colors.white24 : RokkhaColors.brandSoft,
              child: Icon(
                _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: widget.isMine ? Colors.white : RokkhaColors.forestDeep,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Voice message',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: widget.textColor,
                  ),
                ),
                const SizedBox(height: 3),
                LinearProgressIndicator(
                  value: _playing ? null : 0.0,
                  minHeight: 3,
                  backgroundColor:
                      widget.isMine ? Colors.white24 : RokkhaColors.border,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    widget.isMine ? Colors.white : RokkhaColors.brand,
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
