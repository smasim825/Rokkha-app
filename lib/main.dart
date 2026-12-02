import 'package:device_preview/device_preview.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/preview/mobile_preview_wrapper.dart';
import 'core/theme/rokkha_theme.dart';
import 'state/app_state.dart';
import 'ui/navigation/app_shell.dart';

const String _supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://pgmfoovjgowcsimmfjmq.supabase.co',
);
const String _supabaseAnonKey = String.fromEnvironment(
  'SUPABASE_ANON_KEY',
  defaultValue: 'sb_publishable_3_JOKuUHFA5LzX1Ynm2gCw_oqUoI4l4',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: _supabaseUrl,
    publishableKey: _supabaseAnonKey,
  );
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
