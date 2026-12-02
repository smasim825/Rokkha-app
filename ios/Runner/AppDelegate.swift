import Flutter
import Security
import UIKit

#if canImport(AppIntents)
import AppIntents
#endif

private enum RokkhaKeychainStore {
  private static let service = "com.rokkha.rokkhaMobile.shared"
  private static let account = "rokkha_jwt_token"

  static func saveToken(_ token: String?) {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
    ]
    SecItemDelete(query as CFDictionary)
    guard let token = token, !token.isEmpty, let data = token.data(using: .utf8) else {
      return
    }
    var addQuery = query
    addQuery[kSecValueData as String] = data
    addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    SecItemAdd(addQuery as CFDictionary, nil)
  }

  static func readToken() -> String? {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne,
    ]
    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    guard status == errSecSuccess, let data = item as? Data else { return nil }
    return String(data: data, encoding: .utf8)
  }
}

final class RokkhaSosBridgeState {
  static let shared = RokkhaSosBridgeState()
  var pendingSource: String?
  var methodChannel: FlutterMethodChannel?

  func triggerFromNative(source: String) {
    pendingSource = source
    DispatchQueue.main.async {
      self.methodChannel?.invokeMethod("onIosSosTriggered", arguments: ["trigger_source": source])
    }
  }

  @discardableResult
  func handleSosDeepLink(_ url: URL) -> Bool {
    guard url.scheme?.lowercased() == "com.rokkha.rokkhamobile",
          url.host?.lowercased() == "sos" else {
      return false
    }
    let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
    let source = comps?.queryItems?.first(where: { $0.name == "source" })?.value ?? "ios_widget"
    triggerFromNative(source: source)
    return true
  }
}

#if canImport(AppIntents)
@available(iOS 16.0, *)
struct RokkhaTriggerSosIntent: AppIntent {
  static var title: LocalizedStringResource = "Trigger Rokkha SOS"
  static var description = IntentDescription(
    "Send an emergency flood SOS alert to your family groups and Rokkha responders."
  )
  static var openAppWhenRun: Bool = true

  @MainActor
  func perform() async throws -> some IntentResult & ProvidesDialog {
    try await requestConfirmation(
      result: .result(dialog: "Confirm sending an emergency SOS alert via Rokkha?")
    )
    RokkhaSosBridgeState.shared.triggerFromNative(source: "ios_siri_or_shortcut")
    return .result(dialog: "Opening Rokkha to activate emergency SOS.")
  }
}

@available(iOS 16.0, *)
struct RokkhaSosShortcutsProvider: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: RokkhaTriggerSosIntent(),
      phrases: [
        "Trigger \(.applicationName) SOS",
        "Send \(.applicationName) SOS",
        "Start \(.applicationName) SOS",
        "\(.applicationName) SOS",
        "I need emergency help in \(.applicationName)",
        "Activate \(.applicationName) emergency",
      ],
      shortTitle: "Trigger Rokkha SOS",
      systemImageName: "sos"
    )
  }
}
#endif

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self
    }
    #if canImport(AppIntents)
    if #available(iOS 16.0, *) {
      RokkhaSosShortcutsProvider.updateAppShortcutParameters()
    }
    #endif
    if let url = launchOptions?[.url] as? URL {
      RokkhaSosBridgeState.shared.handleSosDeepLink(url)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if RokkhaSosBridgeState.shared.handleSosDeepLink(url) {
      return true
    }
    return super.application(app, open: url, options: options)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "com.rokkha.rokkha_mobile/ios_sos",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    RokkhaSosBridgeState.shared.methodChannel = channel
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "syncAuthContext":
        let args = call.arguments as? [String: Any]
        let token = args?["authToken"] as? String
        RokkhaKeychainStore.saveToken(token)
        result(true)
      case "clearAuthContext":
        RokkhaKeychainStore.saveToken(nil)
        result(true)
      case "consumePendingSosTrigger":
        let src = RokkhaSosBridgeState.shared.pendingSource
        RokkhaSosBridgeState.shared.pendingSource = nil
        result(src)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
