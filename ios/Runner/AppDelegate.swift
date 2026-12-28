import AudioToolbox
import UIKit
import Flutter

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var uiSounds: [String: SystemSoundID] = [:]

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    registerUiSounds()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// System sounds rather than AVAudioPlayer: they follow the silent switch and leave the audio session alone, so
  /// a story or another app's music is never interrupted.
  private func registerUiSounds() {
    guard let registrar = registrar(forPlugin: "SzsUiSounds") else { return }
    let channel = FlutterMethodChannel(name: "szs/sfx", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "play", let asset = call.arguments as? String else {
        result(FlutterMethodNotImplemented)
        return
      }
      self?.playUiSound(asset, key: registrar.lookupKey(forAsset: asset))
      result(nil)
    }
  }

  private func playUiSound(_ asset: String, key: String) {
    if let id = uiSounds[asset] {
      AudioServicesPlaySystemSound(id)
      return
    }
    guard let url = Bundle.main.url(forResource: key, withExtension: nil) else { return }
    var id: SystemSoundID = 0
    guard AudioServicesCreateSystemSoundID(url as CFURL, &id) == kAudioServicesNoError else { return }
    uiSounds[asset] = id
    AudioServicesPlaySystemSound(id)
  }
}
