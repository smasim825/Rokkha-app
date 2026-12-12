import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    hide Message;
import 'package:stream_chat_flutter/stream_chat_flutter.dart';

/// Displays WhatsApp/Messenger-style local notifications for incoming
/// Stream Chat messages and family SOS alerts.
class ChatNotificationService {
  ChatNotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  static const _chatChannelId = 'rokkha_chat_messages';
  static const _sosChannelId = 'rokkha_sos_alerts';

  Future<void> ensureInitialized({
    void Function(String? payload)? onTapNotification,
  }) async {
    if (_initialized || kIsWeb) return;
    _initialized = true;

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    try {
      await _plugin.initialize(
        const InitializationSettings(
          android: androidInit,
          iOS: darwinInit,
        ),
        onDidReceiveNotificationResponse: (details) {
          onTapNotification?.call(details.payload);
        },
      );

      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            _chatChannelId,
            'Family Chat Messages',
            description: 'Incoming messages from your Rokkha family chats.',
            importance: Importance.high,
          ),
        );
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            _sosChannelId,
            'Emergency SOS Alerts',
            description: 'Urgent SOS alerts from family group members.',
            importance: Importance.max,
          ),
        );
      }
    } catch (_) {
      // Safe no-op in widget tests or unsupported environments.
    }
  }

  Future<void> showChatMessageNotification({
    required Event event,
    required String? currentUserId,
    String? groupName,
    String? activeChannelId,
  }) async {
    if (kIsWeb) return;
    final msg = event.message;
    if (msg == null) return;
    if (currentUserId != null && msg.user?.id == currentUserId) return;

    final isSos = msg.extraData['rokkha_sos_event'] == 'activated';
    final channelId = event.channelId;

    // Don't show a banner for the chat the user is currently viewing
    // (except urgent SOS alerts).
    if (!isSos &&
        activeChannelId != null &&
        channelId != null &&
        activeChannelId == channelId) {
      return;
    }

    await ensureInitialized();

    final senderName = (msg.user?.name.trim().isNotEmpty ?? false)
        ? msg.user!.name.trim()
        : 'Family Member';

    final String title;
    if (isSos) {
      title = '🚨 Emergency SOS • $senderName';
    } else if (groupName != null && groupName.trim().isNotEmpty) {
      title = '$senderName • ${groupName.trim()}';
    } else {
      title = senderName;
    }

    final body = _formatBody(msg, isSos: isSos);
    final notifId =
        (channelId ?? msg.id).hashCode & 0x7FFFFFFF;

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        isSos ? _sosChannelId : _chatChannelId,
        isSos ? 'Emergency SOS Alerts' : 'Family Chat Messages',
        importance: isSos ? Importance.max : Importance.high,
        priority: isSos ? Priority.max : Priority.high,
        category: isSos
            ? AndroidNotificationCategory.alarm
            : AndroidNotificationCategory.message,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBanner: true,
        presentList: true,
        presentSound: true,
        threadIdentifier: channelId,
        interruptionLevel: isSos
            ? InterruptionLevel.timeSensitive
            : InterruptionLevel.active,
      ),
    );

    try {
      await _plugin.show(
        notifId,
        title,
        body,
        details,
        payload: channelId,
      );
    } catch (_) {}
  }

  /// Shows an immediate local notification (used for SOS activation and Safe resolution).
  Future<void> showDirectNotification({
    required String title,
    required String body,
    bool isSos = false,
    String? channelId,
  }) async {
    await ensureInitialized();
    final notifId = DateTime.now().millisecondsSinceEpoch & 0x7fffffff;
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        isSos ? _sosChannelId : _chatChannelId,
        isSos ? 'Emergency SOS Alerts' : 'Family Chat Messages',
        importance: isSos ? Importance.max : Importance.high,
        priority: isSos ? Priority.max : Priority.high,
        playSound: true,
        enableVibration: true,
        category: isSos
            ? AndroidNotificationCategory.alarm
            : AndroidNotificationCategory.message,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBanner: true,
        presentList: true,
        presentSound: true,
        interruptionLevel: isSos
            ? InterruptionLevel.timeSensitive
            : InterruptionLevel.active,
      ),
    );
    try {
      await _plugin.show(notifId, title, body, details, payload: channelId);
    } catch (_) {}
  }

  static String _formatBody(Message msg, {required bool isSos}) {
    if (isSos) {
      return 'Emergency SOS activated! Tap to view location and respond.';
    }
    final text = (msg.text ?? '').trim();
    if (msg.extraData['rokkha_location'] != null ||
        text.startsWith('📍 Shared Location')) {
      return '📍 Shared a location';
    }
    final hasVoice = msg.attachments.any(
      (a) => a.type == 'voiceRecording' || a.type == 'audio',
    );
    if (hasVoice) return '🎤 Voice message';

    final hasImage = msg.attachments.any((a) => a.type == 'image');
    if (hasImage) {
      return text.isNotEmpty ? '📷 $text' : '📷 Photo';
    }

    final hasVideo = msg.attachments.any((a) => a.type == 'video');
    if (hasVideo) {
      return text.isNotEmpty ? '🎥 $text' : '🎥 Video';
    }

    return text.isNotEmpty ? text : 'New message';
  }
}
