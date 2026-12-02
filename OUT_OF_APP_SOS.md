# Rokkha Out-of-App SOS Documentation (Android & iOS)

## Architecture Overview
Every SOS trigger in Rokkha routes into the same backend endpoint (`POST /api/v1/sos`) with:
- Idempotent `client_id` (`rokkha-<32-hex>`), preventing duplicate SOS records, duplicate family alerts, or duplicate Stream Chat messages on retries.
- `trigger_source` (`in_app_button`, `in_app_shake`, `android_bg_shake`, `android_notification`, `ios_home_widget`, `ios_lock_widget`, `ios_siri_or_shortcut`, `ios_widget`).
- Offline pending queue (`rokkha_pending_sos_v1` in `SharedPreferences`) that retries with the same `client_id` when connectivity returns.

---

## Android: Background Shake-to-SOS
- **Implementation**: `RokkhaShakeService.kt` (Android `specialUse` foreground service) + `RokkhaBootReceiver.kt` + `MainActivity.kt` (`MethodChannel: com.rokkha.rokkha_mobile/sos_bg`).
- **How it works**: Listens to `Sensor.TYPE_ACCELEROMETER` using `sqrt(x² + y² + z²)` delta against configurable sensitivity (`Low = 22.0`, `Medium = 15.0`, `High = 10.0` m/s²), 300ms debounce, 3s window, 3 shakes required, and 15s cooldown after SOS dispatch.
- **Persistent Notification**: Displays `"Rokkha Emergency Protection — Background shake detection is active."` with **Trigger SOS**, **Settings**, and **Disable** actions.
- **Countdown**: Starts a configurable (default 5s) high-priority notification countdown with **Cancel SOS**.
- **Permissions**: `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_SPECIAL_USE`, `POST_NOTIFICATIONS` (Android 13+), `VIBRATE`, `RECEIVE_BOOT_COMPLETED`, `ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION`.
- **Limitations**:
  - Background shake detection stops if the user **force-stops** the app from Android System Settings.
  - Some OEMs (Xiaomi/MIUI, Samsung, Oppo, Vivo) aggressively kill background services unless **Battery Optimization** is set to **Unrestricted** in Profile → Emergency & Safety → Shake-to-SOS.

---

## iOS: Home Screen Widget, Lock Screen Widget, Siri & Back Tap
Apple iOS does not allow third-party apps to continuously monitor the accelerometer while locked or suspended. Instead, Rokkha provides:
1. **Home Screen & Lock Screen Widgets** (`ios/RokkhaSosWidget/RokkhaSosWidget.swift`):
   - Supports `.systemSmall`, `.systemMedium`, `.accessoryCircular`, `.accessoryRectangular`, and `.accessoryInline`.
   - Deep-links via `com.rokkha.rokkhamobile://sos?source=ios_home_widget` (or `ios_lock_widget`) into the unified Rokkha SOS countdown & confirmation flow.
2. **Siri & App Shortcuts** (`RokkhaTriggerSosIntent` & `RokkhaSosShortcutsProvider` in `ios/Runner/AppDelegate.swift`):
   - Phrases: *"Trigger Rokkha SOS"*, *"I need emergency help in Rokkha"*, *"Activate Rokkha emergency"*.
   - Includes `requestConfirmation` to prevent accidental activation.
3. **Back Tap SOS** (configured by user in iOS Settings):
   - Open iPhone **Settings → Accessibility → Touch → Back Tap → Double Tap / Triple Tap → Trigger Rokkha SOS**.
4. **Manual Xcode Step Required for Widget Extension**:
   - Open `ios/Runner.xcworkspace` in Xcode → **File → New → Target → Widget Extension** named `RokkhaSosWidget` (or attach `ios/RokkhaSosWidget/RokkhaSosWidget.swift` & `Info.plist`) and enable **App Groups** (`group.com.rokkha.rokkhaMobile`) + **Signing & Capabilities** with your Apple Developer Team.
