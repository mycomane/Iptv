import Flutter
import StoreKit
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "TrivueAchats") {
      AppStorePurchases.register(registrar.messenger())
    }
  }
}

/// Ce que l'App Store dit de cet identifiant Apple, partage familial compris.
/// Les signatures sont vérifiées par StoreKit.
enum AppStorePurchases {
  static func register(_ messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "trivue/achats", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        switch call.method {
        case "dates":
          Task { @MainActor in result(await dates()) }
        case "sync":
          // Demande parfois le mot de passe Apple; y renoncer n'est pas grave.
          Task { @MainActor in
            try? await AppStore.sync()
            result(nil)
          }
        default:
          result(FlutterMethodNotImplemented)
        }
      }
  }

  /// Date d'achat, en millisecondes, de chaque article encore valable.
  private static func dates() async -> [String: Int] {
    var dates = [String: Int]()
    for await entitlement in Transaction.currentEntitlements {
      guard case .verified(let bought) = entitlement else { continue }
      dates[bought.productID] = Int(
        bought.originalPurchaseDate.timeIntervalSince1970 * 1000)
    }
    return dates
  }
}
