import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../data/models/family_chat.dart';
import '../../state/app_state.dart';
import 'account_screen.dart';
import 'chat_channel_screen.dart';

class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  Future<void> _openCreateGroupDialog(AppState state) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: RokkhaColors.surface,
        title: Text(state.isBn ? 'পরিবার গ্রুপ তৈরি করুন' : 'Create Family Group'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            labelText: state.isBn ? 'গ্রুপের নাম' : 'Group Name',
            hintText: state.isBn ? 'যেমন: আমাদের পরিবার' : 'e.g. Rahman Family',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(state.isBn ? 'বাতিল' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(state.isBn ? 'তৈরি করুন' : 'Create'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    try {
      await state.familyChat.createGroup(name);
      await state.refreshFamilyAndChat();
    } catch (e) {
      _showError(e.toString());
    }
  }

  Future<void> _openJoinByCodeDialog(AppState state) async {
    final controller = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: RokkhaColors.surface,
        title: Text(state.isBn ? 'কোড দিয়ে যোগ দিন' : 'Join by Invite Code'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Invite Code',
            hintText: 'RK-XXXXXX',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(state.isBn ? 'বাতিল' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(state.isBn ? 'যোগ দিন' : 'Join'),
          ),
        ],
      ),
    );
    if (code == null || code.isEmpty) return;
    try {
      await state.familyChat.joinByCode(code);
      await state.refreshFamilyAndChat();
    } catch (e) {
      _showError(e.toString());
    }
  }

  Future<void> _openStartDmDialog(AppState state) async {
    final controller = TextEditingController();
    final email = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: RokkhaColors.surface,
        title: Text(state.isBn ? '১-টু-১ চ্যাট শুরু করুন' : 'Start 1-on-1 Chat'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            labelText: state.isBn ? 'রক্ষা অ্যাকাউন্ট ইমেইল' : 'Rokkha User Email',
            hintText: 'member@example.com',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(state.isBn ? 'বাতিল' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(state.isBn ? 'চ্যাট খুলুন' : 'Open Chat'),
          ),
        ],
      ),
    );
    if (email == null || email.isEmpty) return;
    try {
      final dm = await state.familyChat.startDirectMessage(email: email);
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatChannelScreen(
            channelType: dm.channelType,
            channelId: dm.channelId,
            title: dm.targetUserName,
            memberIds: [state.currentUser!.id, dm.targetUserId],
          ),
        ),
      );
    } catch (e) {
      _showError(e.toString());
    }
  }

  void _openGroupSettings(AppState state, FamilyGroup group) {
    final emailCtrl = TextEditingController();
    final renameCtrl = TextEditingController(text: group.name);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RokkhaColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      group.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: RokkhaColors.forestDeep,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: RokkhaColors.brandSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.vpn_key_outlined,
                        color: RokkhaColors.forest, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Invite Code: ${group.inviteCode}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: RokkhaColors.forestDeep,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: group.inviteCode));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Invite code copied')),
                        );
                      },
                      child: const Text('Copy'),
                    ),
                  ],
                ),
              ),
              if (group.isAdmin) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: renameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Rename Group',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () async {
                        final newName = renameCtrl.text.trim();
                        if (newName.isEmpty) return;
                        try {
                          await state.familyChat
                              .updateGroup(group.id, name: newName);
                          await state.refreshFamilyAndChat();
                          if (ctx.mounted) Navigator.pop(ctx);
                        } catch (e) {
                          _showError(e.toString());
                        }
                      },
                      child: const Text('Save'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Invite member by email',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () async {
                        final em = emailCtrl.text.trim();
                        if (em.isEmpty) return;
                        try {
                          await state.familyChat.inviteByEmail(group.id, em);
                          emailCtrl.clear();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Invitation sent')),
                            );
                          }
                        } catch (e) {
                          _showError(e.toString());
                        }
                      },
                      child: const Text('Invite'),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Text(
                'Members (${group.members.length})',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: RokkhaColors.forestDeep,
                ),
              ),
              const SizedBox(height: 8),
              ...group.members.map(
                (m) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: RokkhaColors.brandSoft,
                    backgroundImage:
                        (m.avatarUrl != null && m.avatarUrl!.isNotEmpty)
                            ? NetworkImage(m.avatarUrl!)
                            : null,
                    child: (m.avatarUrl == null || m.avatarUrl!.isEmpty)
                        ? Text(
                            m.name.isNotEmpty ? m.name[0].toUpperCase() : 'R',
                            style: const TextStyle(
                              color: RokkhaColors.forestDeep,
                              fontWeight: FontWeight.w700,
                            ),
                          )
                        : null,
                  ),
                  title: Text(m.name),
                  subtitle: Text(m.role.toUpperCase(),
                      style: const TextStyle(fontSize: 11)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (m.userId != state.currentUser?.id)
                        IconButton(
                          tooltip: 'Direct Message',
                          icon: const Icon(Icons.chat_bubble_outline, size: 18),
                          onPressed: () async {
                            Navigator.pop(ctx);
                            try {
                              final dm = await state.familyChat
                                  .startDirectMessage(targetUserId: m.userId);
                              if (!mounted) return;
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ChatChannelScreen(
                                    channelType: dm.channelType,
                                    channelId: dm.channelId,
                                    title: dm.targetUserName,
                                    memberIds: [
                                      state.currentUser!.id,
                                      dm.targetUserId,
                                    ],
                                  ),
                                ),
                              );
                            } catch (e) {
                              _showError(e.toString());
                            }
                          },
                        ),
                      if (group.isAdmin && m.userId != state.currentUser?.id)
                        IconButton(
                          tooltip: 'Remove member',
                          icon: const Icon(Icons.person_remove_outlined,
                              color: RokkhaColors.dangerAccent, size: 18),
                          onPressed: () async {
                            try {
                              await state.familyChat
                                  .removeMember(group.id, m.userId);
                              await state.refreshFamilyAndChat();
                              if (ctx.mounted) Navigator.pop(ctx);
                            } catch (e) {
                              _showError(e.toString());
                            }
                          },
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: RokkhaColors.dangerAccent,
                  side: const BorderSide(color: RokkhaColors.dangerAccent),
                ),
                onPressed: () async {
                  try {
                    await state.familyChat.leaveGroup(group.id);
                    await state.refreshFamilyAndChat();
                    if (ctx.mounted) Navigator.pop(ctx);
                  } catch (e) {
                    _showError(e.toString());
                  }
                },
                icon: const Icon(Icons.exit_to_app),
                label: Text(state.isBn ? 'গ্রুপ ত্যাগ করুন' : 'Leave Group'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showError(String msg) {
    if (!mounted) return;
    var clean = msg
        .replaceFirst(RegExp(r'^ApiException\(\d+\):\s*'), '')
        .replaceFirst(RegExp(r'^Exception:\s*'), '')
        .trim();
    if (clean == 'Target Rokkha user not found.') {
      clean = 'User not found.';
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(clean),
        backgroundColor: RokkhaColors.dangerAccent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isBn = state.isBn;
    final user = state.currentUser;

    if (user == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: RokkhaColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: RokkhaColors.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircleAvatar(
                  radius: 28,
                  backgroundColor: RokkhaColors.brandSoft,
                  child: Icon(Icons.groups_rounded,
                      size: 30, color: RokkhaColors.forest),
                ),
                const SizedBox(height: 14),
                Text(
                  isBn ? 'পরিবার ও জরুরি চ্যাট' : 'Family Chat & SOS Coordination',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: RokkhaColors.forestDeep,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isBn
                      ? 'পরিবার গ্রুপ তৈরি করতে, অবস্থান শেয়ার করতে এবং রিয়েল-টাইম SOS সতর্কতা পেতে সাইন ইন করুন।'
                      : 'Sign in to create family groups, chat in real time, share your location, and receive instant SOS alerts.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: RokkhaColors.muted, height: 1.4),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const AccountScreen()),
                    );
                  },
                  icon: const Icon(Icons.login_rounded),
                  label: Text(isBn ? 'সাইন ইন / নিবন্ধন' : 'Sign In / Register'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: RokkhaColors.forest,
      onRefresh: state.refreshFamilyAndChat,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isBn ? 'পরিবার ও চ্যাট' : 'Family & Chat',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: RokkhaColors.forestDeep,
                      ),
                    ),
                    Text(
                      state.streamChat.isConnected
                          ? (isBn ? 'রিয়েল-টাইম চ্যাট সংযুক্ত' : 'Real-time chat connected')
                          : (isBn ? 'সিঙ্ক হচ্ছে...' : 'Connecting to chat...'),
                      style: const TextStyle(
                        fontSize: 12,
                        color: RokkhaColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: isBn ? '১-টু-১ চ্যাট' : 'Direct Message',
                onPressed: () => _openStartDmDialog(state),
                icon: const Icon(Icons.person_search_outlined,
                    color: RokkhaColors.forestDeep),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _openCreateGroupDialog(state),
                  icon: const Icon(Icons.group_add_outlined, size: 18),
                  label: Text(isBn ? 'নতুন গ্রুপ' : 'Create Group'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _openJoinByCodeDialog(state),
                  icon: const Icon(Icons.vpn_key_outlined, size: 18),
                  label: Text(isBn ? 'কোড দিয়ে যোগ' : 'Join Code'),
                ),
              ),
            ],
          ),
          if (state.invitations.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              isBn ? 'পেন্ডিং আমন্ত্রণ' : 'Pending Invitations',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: RokkhaColors.forestDeep,
              ),
            ),
            const SizedBox(height: 8),
            ...state.invitations.map(
              (inv) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: RokkhaColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: RokkhaColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            inv.groupName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: RokkhaColors.forestDeep,
                            ),
                          ),
                          Text(
                            'Invited by ${inv.invitedByName}',
                            style: const TextStyle(
                                fontSize: 12, color: RokkhaColors.muted),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        await state.familyChat
                            .respondInvitation(inv.id, accept: false);
                        await state.refreshFamilyAndChat();
                      },
                      child: const Text('Reject'),
                    ),
                    ElevatedButton(
                      onPressed: () async {
                        await state.familyChat
                            .respondInvitation(inv.id, accept: true);
                        await state.refreshFamilyAndChat();
                      },
                      child: const Text('Accept'),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          Text(
            isBn ? 'আপনার পরিবার গ্রুপ' : 'Your Family Groups',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: RokkhaColors.forestDeep,
            ),
          ),
          const SizedBox(height: 8),
          if (state.isFamilyLoading && state.familyGroups.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: CircularProgressIndicator(color: RokkhaColors.forest),
              ),
            )
          else if (state.familyGroups.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: RokkhaColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: RokkhaColors.border),
              ),
              child: Text(
                isBn
                    ? 'এখনও কোনো পরিবার গ্রুপ নেই। উপরে "নতুন গ্রুপ" বা "কোড দিয়ে যোগ" চাপুন।'
                    : 'No family groups yet. Create one or join with an invite code above.',
                style: const TextStyle(color: RokkhaColors.muted),
              ),
            )
          else
            ...state.familyGroups.map((group) {
              final memberIds = group.members.map((m) => m.userId).toList();
              final activeSos = state.activeSosForMembers(memberIds);
              final hasSos = activeSos.isNotEmpty;
              final preview = state.channelPreviews[group.streamChannelId];
              final timeText = preview?.lastMessageAt != null
                  ? DateFormat('h:mm a').format(preview!.lastMessageAt!.toLocal())
                  : null;
              final subtitleText = hasSos
                  ? '${activeSos.first.userName} needs help • ${group.members.length} members'
                  : (preview?.previewText ??
                      '${group.members.length} members • Code: ${group.inviteCode}');

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: hasSos ? RokkhaColors.dangerAccent : RokkhaColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: hasSos
                        ? RokkhaColors.dangerAccent
                        : RokkhaColors.border,
                    width: hasSos ? 1.5 : 1,
                  ),
                ),
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  leading: CircleAvatar(
                    backgroundColor: hasSos
                        ? Colors.white.withAlpha(45)
                        : RokkhaColors.brandSoft,
                    backgroundImage: preview?.imageUrl != null
                        ? NetworkImage(preview!.imageUrl!)
                        : null,
                    child: preview?.imageUrl == null
                        ? Icon(
                            hasSos ? Icons.sos_rounded : Icons.groups_rounded,
                            color: hasSos ? Colors.white : RokkhaColors.forest,
                          )
                        : null,
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          group.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: hasSos ? Colors.white : RokkhaColors.forestDeep,
                          ),
                        ),
                      ),
                      if (hasSos)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'SOS ACTIVE',
                            style: TextStyle(
                              color: RokkhaColors.dangerAccent,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        )
                      else if (timeText != null)
                        Text(
                          timeText,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: RokkhaColors.muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                  subtitle: Text(
                    subtitleText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: hasSos
                          ? Colors.white.withAlpha(225)
                          : RokkhaColors.muted,
                      fontWeight: preview?.previewText != null && !hasSos
                          ? FontWeight.w500
                          : FontWeight.w500,
                    ),
                  ),
                  trailing: IconButton(
                    icon: Icon(
                      Icons.settings_outlined,
                      color: hasSos ? Colors.white : RokkhaColors.forestDeep,
                    ),
                    onPressed: () => _openGroupSettings(state, group),
                  ),
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ChatChannelScreen(
                          channelType: group.streamChannelType,
                          channelId: group.streamChannelId,
                          title: group.name,
                          memberIds: memberIds,
                          group: group,
                        ),
                      ),
                    );
                    if (mounted) {
                      await state.refreshChannelPreviews();
                    }
                  },
                ),
              );
            }),
        ],
      ),
    );
  }
}
