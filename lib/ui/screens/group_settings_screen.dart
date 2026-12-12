import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stream_chat_flutter/stream_chat_flutter.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../data/models/family_chat.dart';
import '../../state/app_state.dart';

class GroupSettingsScreen extends StatefulWidget {
  const GroupSettingsScreen({
    super.key,
    this.channel,
    this.channelId,
    this.group,
    required this.initialTitle,
  });

  final Channel? channel;
  final String? channelId;
  final FamilyGroup? group;
  final String initialTitle;

  @override
  State<GroupSettingsScreen> createState() => _GroupSettingsScreenState();
}

class _GroupSettingsScreenState extends State<GroupSettingsScreen> {
  bool _uploadingPhoto = false;
  late String _title;
  FamilyGroup? _group;
  String? _localImagePath;
  Map<String, String> _localNicknames = {};
  List<String> _localPhotos = [];
  bool _muted = false;

  String get _storageId =>
      widget.channelId ??
      widget.channel?.id ??
      widget.group?.streamChannelId ??
      widget.group?.id ??
      widget.initialTitle;

  @override
  void initState() {
    super.initState();
    _title = widget.channel?.name ?? widget.group?.name ?? widget.initialTitle;
    _group = widget.group;
    _loadLocalPrefs();
  }

  Future<void> _loadLocalPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final metaRaw = prefs.getString('rokkha_local_group_meta_$_storageId');
    final nickRaw = prefs.getString('rokkha_local_nicknames_$_storageId');
    final msgsRaw = prefs.getString('rokkha_local_chat_msgs_$_storageId');
    final muted = prefs.getBool('rokkha_muted_group_$_storageId') ?? false;
    String? titleOverride;
    String? imgPath;
    if (metaRaw != null && metaRaw.isNotEmpty) {
      try {
        final m = jsonDecode(metaRaw) as Map<String, dynamic>;
        titleOverride = m['name'] as String?;
        imgPath = m['image_path'] as String?;
      } catch (_) {}
    }
    final nicks = <String, String>{};
    if (nickRaw != null && nickRaw.isNotEmpty) {
      try {
        final m = jsonDecode(nickRaw) as Map<String, dynamic>;
        m.forEach((k, v) => nicks[k] = v.toString());
      } catch (_) {}
    }
    final photos = <String>[];
    if (msgsRaw != null && msgsRaw.isNotEmpty) {
      try {
        final list = jsonDecode(msgsRaw) as List<dynamic>;
        for (final item in list.reversed) {
          if (item is Map && item['image_path'] is String) {
            final p = item['image_path'] as String;
            if (p.isNotEmpty) photos.add(p);
          }
        }
      } catch (_) {}
    }
    if (mounted) {
      setState(() {
        if (titleOverride != null && titleOverride.isNotEmpty) {
          _title = titleOverride;
        }
        _localImagePath = imgPath;
        _localNicknames = nicks;
        _localPhotos = photos;
        _muted = muted;
      });
    }
  }

  Map<String, String> get _nicknames {
    final ch = widget.channel;
    if (ch == null) return _localNicknames;
    final raw = ch.extraData['rokkha_nicknames'];
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v.toString()));
    }
    return _localNicknames;
  }

  String? get _groupImageUrl {
    final ch = widget.channel;
    if (ch != null) {
      final img = ch.extraData['image'];
      if (img is String && img.isNotEmpty) return img;
    }
    return _localImagePath;
  }

  ImageProvider? _imageProviderFor(String? pathOrUrl) {
    if (pathOrUrl == null || pathOrUrl.isEmpty) return null;
    if (pathOrUrl.startsWith('http://') || pathOrUrl.startsWith('https://')) {
      return NetworkImage(pathOrUrl);
    }
    final file = File(pathOrUrl);
    if (file.existsSync()) return FileImage(file);
    return null;
  }

  Future<void> _changeGroupPhoto() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      imageQuality: 85,
    );
    if (picked == null) return;

    setState(() => _uploadingPhoto = true);
    try {
      final ch = widget.channel;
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
        await ch.updatePartial(set: {'image': res.file});
      } else {
        final prefs = await SharedPreferences.getInstance();
        final metaRaw = prefs.getString('rokkha_local_group_meta_$_storageId');
        final meta = metaRaw != null && metaRaw.isNotEmpty
            ? Map<String, dynamic>.from(jsonDecode(metaRaw) as Map)
            : <String, dynamic>{};
        meta['image_path'] = picked.path;
        await prefs.setString(
            'rokkha_local_group_meta_$_storageId', jsonEncode(meta));
        _localImagePath = picked.path;
      }
      if (mounted) {
        setState(() => _uploadingPhoto = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Group photo updated')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _uploadingPhoto = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not update photo: $e'),
            backgroundColor: RokkhaColors.dangerAccent,
          ),
        );
      }
    }
  }

  Future<void> _renameGroup() async {
    final ctrl = TextEditingController(text: _title);
    final next = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: RokkhaColors.surface,
        title: const Text('Rename Group'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Group Name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (next == null || next.isEmpty || next == _title) return;
    try {
      if (widget.group != null && mounted) {
        try {
          await context
              .read<AppState>()
              .familyChat
              .updateGroup(widget.group!.id, name: next);
          if (mounted) {
            await context.read<AppState>().refreshFamilyAndChat();
          }
        } catch (_) {}
      }
      final ch = widget.channel;
      if (ch != null) {
        await ch.updatePartial(set: {'name': next});
      } else {
        final prefs = await SharedPreferences.getInstance();
        final metaRaw = prefs.getString('rokkha_local_group_meta_$_storageId');
        final meta = metaRaw != null && metaRaw.isNotEmpty
            ? Map<String, dynamic>.from(jsonDecode(metaRaw) as Map)
            : <String, dynamic>{};
        meta['name'] = next;
        await prefs.setString(
            'rokkha_local_group_meta_$_storageId', jsonEncode(meta));
      }
      if (mounted) setState(() => _title = next);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not rename group: $e'),
          backgroundColor: RokkhaColors.dangerAccent,
        ),
      );
    }
  }

  Future<void> _editNickname(String userId, String realName) async {
    final current = _nicknames[userId] ?? '';
    final ctrl = TextEditingController(text: current);
    final next = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: RokkhaColors.surface,
        title: Text('Nickname for $realName'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nickname',
            hintText: 'Leave empty to clear',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (next == null) return;
    final updated = Map<String, String>.from(_nicknames);
    if (next.isEmpty) {
      updated.remove(userId);
    } else {
      updated[userId] = next;
    }
    try {
      final ch = widget.channel;
      if (ch != null) {
        await ch.updatePartial(set: {'rokkha_nicknames': updated});
      } else {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          'rokkha_local_nicknames_$_storageId',
          jsonEncode(updated),
        );
        _localNicknames = updated;
      }
      if (mounted) setState(() {});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not save nickname: $e'),
          backgroundColor: RokkhaColors.dangerAccent,
        ),
      );
    }
  }

  Future<void> _toggleAdminRole(String memberId, String currentRole) async {
    final group = _group;
    if (group == null) return;
    final nextRole = currentRole == 'admin' ? 'member' : 'admin';
    try {
      final state = context.read<AppState>();
      final updated = await state.familyChat.setMemberRole(
        group.id,
        memberId,
        nextRole,
      );
      await state.refreshFamilyAndChat();
      if (mounted) {
        setState(() => _group = updated);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              nextRole == 'admin'
                  ? 'Member promoted to Admin'
                  : 'Admin role removed',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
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
    final isBn = context.watch<AppState>().isBn;
    final imageUrl = _groupImageUrl;
    final nicknames = _nicknames;

    final messages = widget.channel?.state?.messages ?? const <Message>[];
    final sharedPhotos = <String>[..._localPhotos];
    for (final msg in messages.reversed) {
      if (msg.isDeleted) continue;
      for (final att in msg.attachments) {
        if (att.type == 'image') {
          final url = att.imageUrl ?? att.assetUrl;
          if (url != null && url.isNotEmpty) {
            sharedPhotos.add(url);
          }
        }
      }
    }

    final pinnedMessages =
        widget.channel?.state?.pinnedMessages ?? const <Message>[];

    // Prefer FamilyGroup member list (includes roles), fallback to Stream members.
    final activeGroup = _group;
    final members = activeGroup != null
        ? activeGroup.members
            .map((m) => (
                  id: m.userId,
                  name: m.name,
                  role: m.role,
                  avatarUrl: m.avatarUrl,
                ))
            .toList()
        : (widget.channel?.state?.members ?? const <Member>[])
            .map((m) => (
                  id: m.userId ?? '',
                  name: m.user?.name ?? m.userId ?? 'Member',
                  role: m.channelRole ?? 'member',
                  avatarUrl: m.user?.image,
                ))
            .toList();
    final isAdmin = activeGroup?.isAdmin ?? false;
    final myId = context.read<AppState>().currentUser?.id;

    return Scaffold(
      backgroundColor: RokkhaColors.page,
      appBar: AppBar(
        backgroundColor: RokkhaColors.forestDeep,
        foregroundColor: Colors.white,
        title: Text(isBn ? 'গ্রুপ সেটিংস' : 'Group Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 36),
        children: [
          // Group Photo + Name
          Center(
            child: Column(
              children: [
                Stack(
                  children: [
                    CircleAvatar(
                      radius: 44,
                      backgroundColor: RokkhaColors.brandSoft,
                      backgroundImage: _imageProviderFor(imageUrl),
                      child: _imageProviderFor(imageUrl) == null
                          ? const Icon(
                              Icons.groups_rounded,
                              size: 42,
                              color: RokkhaColors.forest,
                            )
                          : null,
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Material(
                        color: RokkhaColors.forestDeep,
                        shape: const CircleBorder(),
                        child: InkWell(
                          onTap: _uploadingPhoto ? null : _changeGroupPhoto,
                          customBorder: const CircleBorder(),
                          child: Padding(
                            padding: const EdgeInsets.all(7),
                            child: _uploadingPhoto
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.camera_alt_rounded,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _title,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: RokkhaColors.forestDeep,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      color: RokkhaColors.forestDeep,
                      onPressed: _renameGroup,
                    ),
                  ],
                ),
                TextButton.icon(
                  onPressed: _uploadingPhoto ? null : _changeGroupPhoto,
                  icon: const Icon(Icons.photo_library_outlined, size: 17),
                  label: Text(
                    isBn ? 'গ্রুপের ছবি পরিবর্তন করুন' : 'Change Group Photo',
                  ),
                ),
                if (widget.group != null)
                  ActionChip(
                    avatar: const Icon(Icons.vpn_key_outlined, size: 16),
                    label: Text('Code: ${widget.group!.inviteCode}'),
                    onPressed: () {
                      Clipboard.setData(
                          ClipboardData(text: widget.group!.inviteCode));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Invite code copied')),
                      );
                    },
                  ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Messenger-style Chat Controls (Mute notifications)
          Container(
            decoration: BoxDecoration(
              color: RokkhaColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: RokkhaColors.border),
            ),
            child: SwitchListTile(
              secondary: Icon(
                _muted
                    ? Icons.notifications_off_outlined
                    : Icons.notifications_active_outlined,
                color: RokkhaColors.forestDeep,
              ),
              title: Text(
                isBn ? 'নোটিফিকেশন মিউট করুন' : 'Mute Notifications',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                isBn
                    ? 'জরুরি SOS সতর্কতা সবসময় চালু থাকবে'
                    : 'SOS alerts always bypass mute',
                style: const TextStyle(fontSize: 11.5, color: RokkhaColors.muted),
              ),
              value: _muted,
              activeThumbColor: RokkhaColors.brand,
              onChanged: (v) async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('rokkha_muted_group_$_storageId', v);
                if (mounted) setState(() => _muted = v);
              },
            ),
          ),

          const SizedBox(height: 20),

          // Members & Nicknames
          Text(
            isBn
                ? 'সদস্য ও ডাকনাম (${members.length})'
                : 'Members & Nicknames (${members.length})',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: RokkhaColors.forestDeep,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: RokkhaColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: RokkhaColors.border),
            ),
            child: Column(
              children: [
                for (var i = 0; i < members.length; i++) ...[
                  if (i > 0)
                    const Divider(height: 1, color: RokkhaColors.border),
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: RokkhaColors.brandSoft,
                      backgroundImage: (members[i].avatarUrl != null &&
                              members[i].avatarUrl!.isNotEmpty)
                          ? NetworkImage(members[i].avatarUrl!)
                          : null,
                      child: (members[i].avatarUrl == null ||
                              members[i].avatarUrl!.isEmpty)
                          ? Text(
                              members[i].name.isNotEmpty
                                  ? members[i].name[0].toUpperCase()
                                  : 'U',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: RokkhaColors.forestDeep,
                              ),
                            )
                          : null,
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            nicknames[members[i].id]?.isNotEmpty == true
                                ? '${nicknames[members[i].id]} (${members[i].name})'
                                : members[i].name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: RokkhaColors.forestDeep,
                            ),
                          ),
                        ),
                        if (members[i].role == 'admin')
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: RokkhaColors.brandSoft,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: RokkhaColors.brand.withAlpha(80),
                              ),
                            ),
                            child: const Text(
                              'Admin',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: RokkhaColors.brandStrong,
                              ),
                            ),
                          ),
                      ],
                    ),
                    subtitle: Text(
                      nicknames[members[i].id]?.isNotEmpty == true
                          ? 'Tap to edit nickname • ${members[i].role}'
                          : 'Tap to add nickname • ${members[i].role}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: RokkhaColors.muted,
                      ),
                    ),
                    trailing: (isAdmin &&
                            activeGroup != null &&
                            members[i].id != myId)
                        ? PopupMenuButton<String>(
                            icon: const Icon(
                              Icons.more_vert,
                              size: 20,
                              color: RokkhaColors.muted,
                            ),
                            onSelected: (val) {
                              if (val == 'nickname') {
                                _editNickname(members[i].id, members[i].name);
                              } else if (val == 'role') {
                                _toggleAdminRole(
                                  members[i].id,
                                  members[i].role,
                                );
                              }
                            },
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: 'nickname',
                                child: Text('Edit Nickname'),
                              ),
                              PopupMenuItem(
                                value: 'role',
                                child: Text(
                                  members[i].role == 'admin'
                                      ? 'Remove Admin'
                                      : 'Make Admin',
                                ),
                              ),
                            ],
                          )
                        : const Icon(
                            Icons.edit_outlined,
                            size: 18,
                            color: RokkhaColors.muted,
                          ),
                    onTap: () => _editNickname(members[i].id, members[i].name),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 22),

          // Pinned Messages
          Text(
            isBn
                ? 'পিন করা বার্তা (${pinnedMessages.length})'
                : 'Pinned Messages (${pinnedMessages.length})',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: RokkhaColors.forestDeep,
            ),
          ),
          const SizedBox(height: 8),
          if (pinnedMessages.isEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: RokkhaColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: RokkhaColors.border),
              ),
              child: Text(
                isBn
                    ? 'কোনো বার্তা পিন করা নেই। চ্যাটে যেকোনো বার্তায় চাপ দিয়ে ধরে পিন করুন।'
                    : 'No pinned messages yet. Long-press any message in chat to pin important forecast or safety updates.',
                style: const TextStyle(fontSize: 12.5, color: RokkhaColors.muted),
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: RokkhaColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: RokkhaColors.border),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < pinnedMessages.length; i++) ...[
                    if (i > 0)
                      const Divider(height: 1, color: RokkhaColors.border),
                    ListTile(
                      leading: const Icon(
                        Icons.push_pin_rounded,
                        color: RokkhaColors.brand,
                      ),
                      title: Text(
                        pinnedMessages[i].text?.isNotEmpty == true
                            ? pinnedMessages[i].text!
                            : '📷 Photo',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        pinnedMessages[i].user?.name ?? 'Member',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: RokkhaColors.muted,
                        ),
                      ),
                      trailing: IconButton(
                        tooltip: 'Unpin',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () async {
                          await widget.channel?.unpinMessage(pinnedMessages[i]);
                          if (mounted) setState(() {});
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),

          const SizedBox(height: 22),

          // Photo Gallery
          Text(
            isBn
                ? 'ফটো গ্যালারি (${sharedPhotos.length})'
                : 'Photo Gallery (${sharedPhotos.length})',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: RokkhaColors.forestDeep,
            ),
          ),
          const SizedBox(height: 8),
          if (sharedPhotos.isEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: RokkhaColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: RokkhaColors.border),
              ),
              child: Text(
                isBn
                    ? 'এই চ্যাটে এখনও কোনো ছবি শেয়ার করা হয়নি।'
                    : 'No photos shared in this chat yet.',
                style: const TextStyle(fontSize: 12.5, color: RokkhaColors.muted),
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: sharedPhotos.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 6,
                mainAxisSpacing: 6,
              ),
              itemBuilder: (ctx, idx) {
                final url = sharedPhotos[idx];
                return GestureDetector(
                  onTap: () => _openPhotoViewer(url),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: (url.startsWith('http://') || url.startsWith('https://'))
                        ? Image.network(
                            url,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                Container(
                              color: RokkhaColors.brandSoft,
                              child: const Icon(Icons.broken_image_outlined),
                            ),
                          )
                        : Image.file(
                            File(url),
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                Container(
                              color: RokkhaColors.brandSoft,
                              child: const Icon(Icons.broken_image_outlined),
                            ),
                          ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
