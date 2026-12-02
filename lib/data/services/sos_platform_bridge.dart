import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

typedef ExternalSosCallback = void Function(
  String triggerSource,
  String? clientId,
);

class SosPlatformBridge {
  static const MethodChannel _androidChannel =
      MethodChannel('com.rokkha.rokkha_mobile/sos_bg');
  static const MethodChannel _iosChannel =
      MethodChannel('com.rokkha.rokkha_mobile/ios_sos');

  bool _initialized = false;

  void init({
    required ExternalSosCallback onExternalSos,
    required VoidCallback onAndroidServiceStopped,
  }) {
    if (_initialized || kIsWeb) return;
    _initialized = true;

    if (Platform.isAndroid) {
      _androidChannel.setMethodCallHandler((call) async {
        if (call.method == 'onBackgroundSosTriggered') {
          final args = call.arguments as Map<dynamic, dynamic>?;
          final src =
              (args?['trigger_source'] as String?) ?? 'android_bg_shake';
          final cid = args?['client_id'] as String?;
          onExternalSos(src, cid);
        } else if (call.method == 'onBackgroundServiceStopped') {
          onAndroidServiceStopped();
        }
      });
    } else if (Platform.isIOS) {
      _iosChannel.setMethodCallHandler((call) async {
        if (call.method == 'onIosSosTriggered') {
          final args = call.arguments as Map<dynamic, dynamic>?;
          final src = (args?['trigger_source'] as String?) ?? 'ios_widget';
          onExternalSos(src, null);
        }
      });
    }
  }

  Future<String?> consumePendingIosTrigger() async {
    if (kIsWeb || !Platform.isIOS) return null;
    try {
      return await _iosChannel.invokeMethod<String>('consumePendingSosTrigger');
    } catch (_) {
      return null;
    }
  }

  Future<void> syncAuthContext({String? authToken}) async {
    if (kIsWeb) return;
    try {
      if (Platform.isIOS) {
        if (authToken == null || authToken.isEmpty) {
          await _iosChannel.invokeMethod('clearAuthContext');
        } else {
          await _iosChannel.invokeMethod('syncAuthContext', {
            'authToken': authToken,
          });
        }
      }
    } catch (_) {}
  }

  Future<bool> startAndroidBackgroundService({
    required double threshold,
    required int countdownSeconds,
    required String apiBaseUrl,
    String? authToken,
  }) async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      final ok = await _androidChannel.invokeMethod<bool>(
        'startBackgroundShakeService',
        {
          'threshold': threshold,
          'countdownSeconds': countdownSeconds,
          'apiBaseUrl': apiBaseUrl,
          'authToken': authToken,
        },
      );
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> stopAndroidBackgroundService() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _androidChannel.invokeMethod('stopBackgroundShakeService');
    } catch (_) {}
  }

  Future<void> updateAndroidConfig({
    required double threshold,
    required int countdownSeconds,
    required String apiBaseUrl,
    String? authToken,
  }) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _androidChannel.invokeMethod('updateShakeConfig', {
        'threshold': threshold,
        'countdownSeconds': countdownSeconds,
        'apiBaseUrl': apiBaseUrl,
        'authToken': authToken,
      });
    } catch (_) {}
  }

  Future<bool> isAndroidServiceRunning() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      return (await _androidChannel
              .invokeMethod<bool>('isBackgroundServiceRunning')) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> hasAndroidNotificationPermission() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      return (await _androidChannel
              .invokeMethod<bool>('hasNotificationPermission')) ??
          true;
    } catch (_) {
      return true;
    }
  }

  Future<void> requestAndroidNotificationPermission() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _androidChannel.invokeMethod('requestNotificationPermission');
    } catch (_) {}
  }

  Future<bool> isIgnoringBatteryOptimizations() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      return (await _androidChannel
              .invokeMethod<bool>('isIgnoringBatteryOptimizations')) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openBatteryOptimizationSettings() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _androidChannel.invokeMethod('openBatteryOptimizationSettings');
    } catch (_) {}
  }
}
