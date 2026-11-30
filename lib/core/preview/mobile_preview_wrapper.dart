import 'package:device_preview/device_preview.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

/// Runs [appBuilder] inside the Mobile Web Preview shell (DevicePreview)
/// when running on Flutter Web, and runs directly on Android/iOS devices.
void runMobilePreview({
  required Widget Function(BuildContext context) appBuilder,
  bool enabledOnWebOnly = true,
  DeviceInfo? defaultDevice,
}) {
  WidgetsFlutterBinding.ensureInitialized();

  final bool shouldEnable = enabledOnWebOnly ? kIsWeb : true;

  runApp(
    DevicePreview(
      enabled: shouldEnable,
      defaultDevice: defaultDevice ?? Devices.ios.iPhone13ProMax,
      builder: appBuilder,
    ),
  );
}
