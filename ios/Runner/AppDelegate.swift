import Flutter
import UIKit
import GoogleMaps

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var isMapsConfigured = false

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: "com.mtc98.ubikemap/maps_config",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "setMapsApiKey",
            let apiKey = call.arguments as? String,
            !apiKey.isEmpty else {
        result(FlutterError(code: "INVALID_ARGS", message: "Invalid Google Maps API key", details: nil))
        return
      }
      if self?.isMapsConfigured == false {
        GMSServices.provideAPIKey(apiKey)
        self?.isMapsConfigured = true
      }
      result(nil)
    }
  }
}
