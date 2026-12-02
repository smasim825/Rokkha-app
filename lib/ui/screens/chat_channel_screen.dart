import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stream_chat_flutter/stream_chat_flutter.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../data/models/family_chat.dart';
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
  String? _error;

  @override
  void initState() {
    super.initState();
    _initChannel();
  }

  Future<void> _initChannel() async {
    final state = context.read<AppState>();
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
        setState(() {
          _error = 'Stream Chat client is not initialized.';
          _isWatching = false;
        });
        return;
      }
      await ch.watch();
      await state.refreshActiveSos();
      if (mounted) {
        setState(() {
          _channel = ch;
          _isWatching = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isWatching = false;
        });
      }
    }
  }

  Future<void> _shareLocation() async {
    final ch = _channel;
    if (ch == null) return;
    final state = context.read<AppState>();
    try {
      final pos = await state.location.getCurrentLocation();
      await state.streamChat.sendLocationMessage(
        channel: ch,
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

  Future<void> _handleMarkSafe(ActiveSosRecord sos) async {
    final state = context.read<AppState>();
    final confirmed = await showConfirmSafeDialog(context, isBn: state.isBn);
    if (!confirmed) return;

    try {
      await state.resolveMySos(sos.id);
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
          content: Text(
            'Could not resolve SOS (kept active): $e',
          ),
          backgroundColor: RokkhaColors.dangerAccent,
        ),
      );
    }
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

    return Scaffold(
      backgroundColor: RokkhaColors.page,
      appBar: AppBar(
        backgroundColor: appBarBg,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (hasEmergency)
              Text(
                state.isBn ? 'জরুরি সতর্কতা সক্রিয়' : 'EMERGENCY ACTIVE',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: state.isBn ? 'অবস্থান শেয়ার করুন' : 'Share Location',
            icon: const Icon(Icons.location_on_outlined),
            onPressed: _channel != null ? _shareLocation : null,
          ),
          IconButton(
            tooltip: state.isBn ? 'গ্রুপ সেটিংস' : 'Group Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: _channel != null
                ? () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => GroupSettingsScreen(
                          channel: _channel!,
                          group: widget.group,
                          initialTitle: widget.title,
                        ),
                      ),
                    );
                    if (mounted) setState(() {});
                  }
                : null,
          ),
        ],
      ),
      body: Column(
        children: [
          if (primarySos != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: ActiveSosEmergencyBanner(
                sos: primarySos,
                isBusy: state.isSosBusy,
                isBn: state.isBn,
                onMarkSafe: () => _handleMarkSafe(primarySos),
              ),
            ),
          Expanded(
            child: _buildChatBody(streamClient),
          ),
        ],
      ),
    );
  }

  Widget _buildChatBody(StreamChatClient? streamClient) {
    if (_isWatching) {
      return const Center(
        child: CircularProgressIndicator(color: RokkhaColors.forest),
      );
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

    return StreamChat(
      client: streamClient,
      child: StreamChannel(
        channel: _channel!,
        child: Column(
          children: [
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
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
                              'Pinned • ${latest.user?.name ?? 'Member'}',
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
            Expanded(
              child: StreamMessageListView(
                messageBuilder: (context, message, defaultProps) {
                  final event = message.extraData['rokkha_sos_event'];
                  if (event == 'activated') {
                    final coords = _extractCoordinates(message);
                    return Container(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: RokkhaColors.dangerSoft,
                        border: Border.all(
                            color: RokkhaColors.dangerAccent, width: 1.5),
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
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 8),
                              ),
                              onPressed: () {
                                Navigator.of(context)
                                    .popUntil((route) => route.isFirst);
                                context.read<AppState>().openMapAtLocation(
                                      lat: coords.$1,
                                      lng: coords.$2,
                                      label: 'SOS Last Location',
                                    );
                              },
                              icon: const Icon(Icons.location_on_rounded,
                                  size: 16),
                              label: Text(
                                context.read<AppState>().isBn
                                    ? 'সর্বশেষ অবস্থান'
                                    : 'Last Location',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }
                  if (event == 'resolved') {
                    return Container(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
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
                  return DefaultStreamMessageItem(props: defaultProps);
                },
              ),
            ),
            StreamMessageComposer(),
          ],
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
