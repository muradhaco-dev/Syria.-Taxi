import Flutter
import GoogleMaps
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // مفتاح خرائط Google للآيفون: ضع هنا المفتاح الحقيقي القادم من
    // Google Cloud Console (بعد تفعيل Maps SDK for iOS)
    // (المفتاح الحقيقي مُدخل أدناه). انظر SETUP.md.
    GMSServices.provideAPIKey("AIzaSyDiNCnXEWQpJZ1x4izPEH3lm1PNLsS5TRY")
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
