import AVFoundation
import Flutter
import UIKit
import UserNotifications
import flutter_local_notifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, AVAudioPlayerDelegate {
  private var adhanPlayer: AVAudioPlayer?
  private var adhanChannel: FlutterMethodChannel?
  private var activePrayerName: String?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    FlutterLocalNotificationsPlugin.setPluginRegistrantCallback { (registry) in
      GeneratedPluginRegistrant.register(with: registry)
    }
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let messenger = engineBridge.applicationRegistrar.messenger()
    let channel = FlutterMethodChannel(name: "com.zadaldhaker.app/adhan", binaryMessenger: messenger)
    adhanChannel = channel

    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(false)
        return
      }
      switch call.method {
      case "playAdhanNow":
        let args = call.arguments as? [String: Any]
        let prayerName = args?["prayerName"] as? String ?? "الصلاة"
        self.playAdhan(prayerName: prayerName)
        result(true)
      case "stopAdhanNow":
        self.stopAdhan()
        result(true)
      case "isAdhanPlaying":
        result([
          "playing": self.adhanPlayer?.isPlaying ?? false,
          "prayerName": self.activePrayerName as Any,
        ])
      case "canScheduleExactAlarms", "requestExactAlarmsPermission":
        result(true)
      case "scheduleAdhanAlarms", "cancelAllAdhanAlarms", "scheduleTestAdhan":
        result(true)
      case "consumeLaunchPayload":
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func playAdhan(prayerName: String) {
    stopAdhan()
    guard let url = Bundle.main.url(forResource: "adhan_full", withExtension: "m4a") else {
      return
    }
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.playback, mode: .default, options: [.duckOthers])
      try session.setActive(true)

      let player = try AVAudioPlayer(contentsOf: url)
      player.delegate = self
      player.volume = 1.0
      player.prepareToPlay()
      player.play()

      adhanPlayer = player
      activePrayerName = prayerName
      adhanChannel?.invokeMethod("onAdhanStateChanged", arguments: [
        "playing": true,
        "prayerName": prayerName,
      ])
    } catch {
      stopAdhan()
    }
  }

  private func stopAdhan() {
    adhanPlayer?.stop()
    adhanPlayer = nil
    activePrayerName = nil
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    adhanChannel?.invokeMethod("onAdhanStateChanged", arguments: [
      "playing": false,
      "prayerName": NSNull(),
    ])
  }

  func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
    stopAdhan()
  }
}
