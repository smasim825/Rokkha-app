import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:stream_chat_flutter/stream_chat_flutter.dart';

import '../models/family_chat.dart';

/// Clean push/local notification hook for incoming chat & SOS events.
typedef NotificationHook = void Function(Event event);

class ChannelPreviewInfo {
  const ChannelPreviewInfo({
    this.previewText,
    this.lastMessageAt,
    this.imageUrl,
  });

  final String? previewText;
  final DateTime? lastMessageAt;
  final String? imageUrl;
}

class StreamChatService {
  StreamChatClient? _client;
  StreamSubscription<Event>? _eventSub;
  NotificationHook? onNotificationEvent;

  StreamChatClient? get client => _client;
  bool get isConnected =>
      _client != null && _client!.state.currentUser != null;

  Future<StreamChatClient> connectWithPayload(ChatTokenPayload payload) async {
    if (_client != null &&
        _client!.state.currentUser?.id == payload.userId) {
      return _client!;
    }

    await disconnect();

    final client = StreamChatClient(
      payload.apiKey,
      logLevel: kDebugMode ? Level.INFO : Level.OFF,
    );

    await client.connectUser(
      User(
        id: payload.userId,
        name: payload.userName,
        image: payload.avatarUrl,
      ),
      payload.token,
    );

    _eventSub = client.on(EventType.messageNew).listen((event) {
      onNotificationEvent?.call(event);
    });

    _client = client;
    return client;
  }

  Channel? channelFor(String type, String id) {
    final c = _client;
    if (c == null) return null;
    return c.channel(type, id: id);
  }

  Future<void> sendLocationMessage({
    required Channel channel,
    required double lat,
    required double lng,
    String? label,
  }) async {
    final mapsUrl = 'https://maps.google.com/?q=$lat,$lng';
    final prefix = (label != null && label.isNotEmpty) ? '$label\n' : '';
    await channel.sendMessage(
      Message(
        text: '📍 Shared Location\n$prefix(${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)})\n$mapsUrl',
        extraData: {
          'rokkha_location': {
            'lat': lat,
            'lng': lng,
            'label': ?label,
          },
        },
      ),
    );
  }

  Future<Map<String, ChannelPreviewInfo>> fetchChannelPreviews(
    List<FamilyGroup> groups,
  ) async {
    final c = _client;
    if (c == null || groups.isEmpty) return const {};
    final cids = groups
        .map((g) => '${g.streamChannelType}:${g.streamChannelId}')
        .toList();
    try {
      final channels = await c
          .queryChannels(
            filter: Filter.in_('cid', cids),
            state: true,
          )
          .first;
      final currentUserId = c.state.currentUser?.id;
      final map = <String, ChannelPreviewInfo>{};
      for (final ch in channels) {
        final msgs = ch.state?.messages ?? const <Message>[];
        final lastMsg = msgs.isNotEmpty ? msgs.last : null;
        final img = ch.extraData['image'] as String?;
        map[ch.id ?? ''] = ChannelPreviewInfo(
          previewText: _formatLastMessage(lastMsg, currentUserId),
          lastMessageAt: lastMsg?.createdAt ?? ch.lastMessageAt,
          imageUrl: (img != null && img.isNotEmpty) ? img : null,
        );
      }
      return map;
    } catch (_) {
      return const {};
    }
  }

  String? _formatLastMessage(Message? msg, String? currentUserId) {
    if (msg == null) return null;
    final hasImage = msg.attachments.any((a) => a.type == 'image');
    final hasVoice = msg.attachments
        .any((a) => a.type == 'voiceRecording' || a.type == 'audio');
    final rawText = (msg.text ?? '').trim();
    final contentSnippet = hasImage
        ? (rawText.isNotEmpty ? '📷 $rawText' : '📷 Photo')
        : hasVoice
            ? '🎤 Voice message'
            : (rawText.isNotEmpty ? rawText : 'Message');

    final reactions = msg.latestReactions;
    if (reactions != null && reactions.isNotEmpty) {
      final latestReaction = reactions.last;
      final emoji = _emojiForReaction(latestReaction.type);
      final reactor = latestReaction.user?.name ?? 'Someone';
      return '$reactor reacted $emoji to "$contentSnippet"';
    }

    final isMe = msg.user?.id == currentUserId;
    final prefix = isMe ? 'You' : '~${msg.user?.name ?? 'Member'}';
    return '$prefix: $contentSnippet';
  }

  String _emojiForReaction(String type) {
    return switch (type) {
      'love' => '❤️',
      'like' => '👍',
      'haha' => '😂',
      'wow' => '😮',
      'sad' => '😢',
      'angry' => '😠',
      _ => type,
    };
  }

  Future<void> disconnect() async {
    await _eventSub?.cancel();
    _eventSub = null;
    if (_client != null) {
      try {
        await _client!.disconnectUser();
      } catch (_) {}
      _client = null;
    }
  }
}
