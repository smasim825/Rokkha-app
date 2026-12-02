import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rokkha_mobile/data/models/family_chat.dart';
import 'package:rokkha_mobile/data/services/shake_sos_service.dart';
import 'package:rokkha_mobile/state/app_state.dart';
import 'package:rokkha_mobile/ui/navigation/app_shell.dart';
import 'package:rokkha_mobile/ui/screens/emergency_safety_settings_pages.dart';
import 'package:rokkha_mobile/ui/widgets/sos_countdown_overlay.dart';

class FakeSosAppState extends AppState {
  int activateCallCount = 0;
  bool hasActiveSos = false;

  @override
  ActiveSosRecord? get myActiveSos => hasActiveSos
      ? const ActiveSosRecord(
          id: 'sos-1',
          userId: 'u-1',
          userName: 'Test User',
          isMine: true,
          sosState: 'ACTIVE',
          locationLabel: 'Dhaka',
        )
      : null;

  @override
  Future<void> refreshDailyData() async {}

  @override
  Future<Map<String, dynamic>> activateSos({
    String? clientId,
    String triggerSource = 'in_app_button',
    String? note,
    List<String> needs = const ['evacuation'],
    int people = 1,
    bool seriousInjury = false,
    List<String> vulnerable = const [],
    String? districtPcode,
    String? areaNote,
    String? contactName,
    String? contactPhone,
    double? overrideLat,
    double? overrideLng,
    double? overrideAccuracy,
  }) async {
    activateCallCount++;
    hasActiveSos = true;
    notifyListeners();
    return {'id': 'sos-1', 'status': 'available'};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ShakeSosService', () {
    test('triggers after 3 qualifying shakes within 3000ms and resets', () {
      final service = ShakeSosService();

      // Small movement (< 15.0 m/s² delta) ignored
      expect(service.processAcceleration(0, 0, 9.8, nowMs: 1000), isFalse);
      expect(service.processAcceleration(1, 1, 10.0, nowMs: 1400), isFalse);
      expect(service.currentShakeCount, 0);

      // Shake 1 (>= 15.0 delta from 10.1 -> 26.0 = 15.9)
      expect(service.processAcceleration(26, 0, 0, nowMs: 2000), isFalse);
      expect(service.currentShakeCount, 1);

      // Debounce (< 300ms) ignored
      expect(service.processAcceleration(0, 0, 0, nowMs: 2200), isFalse);
      expect(service.currentShakeCount, 1);

      // Shake 2 (>= 300ms later, from 0 -> 26)
      expect(service.processAcceleration(26, 0, 0, nowMs: 2400), isFalse);
      expect(service.currentShakeCount, 2);

      // Shake 3 within 3000ms window (from 26 -> 0) -> triggers and resets
      expect(service.processAcceleration(0, 0, 0, nowMs: 2800), isTrue);
      expect(service.currentShakeCount, 0);
    });

    test('drops stale shakes outside 3000ms rolling window', () {
      final service = ShakeSosService();

      expect(service.processAcceleration(25, 0, 0, nowMs: 1000), isFalse);
      expect(service.processAcceleration(0, 0, 0, nowMs: 1500), isFalse);
      expect(service.currentShakeCount, 2);

      // Next shake at 4600ms: 1000ms and 1500ms are >= 3000ms old and dropped
      expect(service.processAcceleration(25, 0, 0, nowMs: 4600), isFalse);
      expect(service.currentShakeCount, 1);
    });
  });

  group('AppState shake setting persistence', () {
    test('defaults to enabled and persists updates in SharedPreferences',
        () async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final state = FakeSosAppState();
      await state.initialize();
      expect(state.isShakeEnabled, isTrue);

      await state.updateShakeSetting(false);
      expect(state.isShakeEnabled, isFalse);

      final reloaded = FakeSosAppState();
      await reloaded.initialize();
      expect(reloaded.isShakeEnabled, isFalse);
    });
  });

  group('SOS countdown and settings UI', () {
    testWidgets('manual SOS starts 5s countdown and CANCEL aborts without alert',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = FakeSosAppState();

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: const MaterialApp(home: AppShell(showStartupOverlay: false)),
        ),
      );
      await tester.pump();

      // Tap bottom navbar SOS button
      await tester.tap(find.text('SOS'));
      await tester.pumpAndSettle();

      // Tap Send Live SOS & Alert Family
      await tester.tap(find.text('Send Live SOS & Alert Family'));
      await tester.pump();

      // Countdown overlay is visible at 5 seconds
      expect(find.byType(SosCountdownOverlay), findsOneWidget);
      expect(find.text('5'), findsOneWidget);

      // Cancel before countdown finishes
      await tester.tap(find.text('CANCEL SOS'));
      await tester.pump();

      expect(find.byType(SosCountdownOverlay), findsNothing);
      expect(state.activateCallCount, 0);
    });

    testWidgets('completing 5s countdown activates existing SOS workflow once',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = FakeSosAppState();

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: const MaterialApp(home: AppShell(showStartupOverlay: false)),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('SOS'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send Live SOS & Alert Family'));
      await tester.pump();

      expect(find.text('5'), findsOneWidget);
      for (int i = 0; i < 5; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await tester.pumpAndSettle();

      expect(find.byType(SosCountdownOverlay), findsNothing);
      expect(state.activateCallCount, 1);

      // Opening SOS sheet again while SOS is active disables duplicate trigger
      await tester.tap(find.text('SOS'));
      await tester.pumpAndSettle();
      final btn = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Send Live SOS & Alert Family'),
      );
      expect(btn.onPressed, isNull);
    });

    testWidgets('Safety Settings switch toggles Shake-to-SOS', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = FakeSosAppState();

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: const MaterialApp(home: ShakeSosSettingsPage()),
        ),
      );
      await tester.pump();

      expect(state.isShakeEnabled, isTrue);
      await tester.tap(find.text('Enable In-App Shake-to-SOS'));
      await tester.pump();
      expect(state.isShakeEnabled, isFalse);
    });
  });
}
