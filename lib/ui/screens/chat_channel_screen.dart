import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stream_chat_flutter/stream_chat_flutter.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../data/models/family_chat.dart';
import '../../state/app_state.dart';
import '../widgets/sos_banner.dart';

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
            tooltip: 'Refresh SOS',
            icon: const Icon(Icons.refresh),
            onPressed: state.refreshActiveSos,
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
            Expanded(
              child: StreamMessageListView(
                messageBuilder: (context, message, defaultProps) {
                  final event = message.extraData['rokkha_sos_event'];
                  if (event == 'activated') {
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
                      child: Text(
                        message.text ?? '',
                        style: const TextStyle(
                          color: RokkhaColors.dangerAccent,
                          fontWeight: FontWeight.w700,
                          height: 1.4,
                        ),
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
}
