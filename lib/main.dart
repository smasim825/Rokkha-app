import 'package:device_preview/device_preview.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/preview/mobile_preview_wrapper.dart';
import 'core/theme/rokkha_theme.dart';
import 'state/app_state.dart';
import 'ui/navigation/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runMobilePreview(
    appBuilder: (context) => const RokkhaApp(),
  );
}

class RokkhaApp extends StatelessWidget {
  const RokkhaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppState>(
      create: (_) => AppState()..initialize(),
      child: MaterialApp(
        title: 'Rokkha — Climate Shield',
        debugShowCheckedModeBanner: false,
        locale: DevicePreview.locale(context),
        builder: DevicePreview.appBuilder,
        theme: RokkhaTheme.light(),
        home: const AppShell(),
      ),
    );
  }
}
