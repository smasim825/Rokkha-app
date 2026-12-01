import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:stream_chat_flutter/stream_chat_flutter.dart';

import '../models/family_chat.dart';

/// Clean push/local notification hook for incoming chat & SOS events.
typedef NotificationHook = void Function(Event event);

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
