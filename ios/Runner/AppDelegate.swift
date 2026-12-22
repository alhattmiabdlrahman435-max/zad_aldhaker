import AVFoundation
import Flutter
import MediaPlayer
import PDFKit
import UIKit
import UserNotifications
import flutter_local_notifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, AVAudioPlayerDelegate {
  private var adhanPlayer: AVAudioPlayer?
  private var adhanChannel: FlutterMethodChannel?
  private var activePrayerName: String?

  private var nahhasPdfBridge: NahhasIosPdfBridge?
  private var nahhasMediaBridge: NahhasIosMediaBridge?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    FlutterLocalNotificationsPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let messenger = engineBridge.applicationRegistrar.messenger()

    // 1. Adhan channel (com.zadaldhaker.app/adhan)
    let channel = FlutterMethodChannel(
      name: "com.zadaldhaker.app/adhan",
      binaryMessenger: messenger
    )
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

    // 2. System channel (com.zadaldhaker.app/system) — Keep Screen On + External HTTPS URLs
    let systemChannel = FlutterMethodChannel(
      name: "com.zadaldhaker.app/system",
      binaryMessenger: messenger
    )
    systemChannel.setMethodCallHandler { call, result in
      switch call.method {
      case "openExternalUrl":
        let args = call.arguments as? [String: Any]
        if let urlStr = args?["url"] as? String,
           urlStr.hasPrefix("https://"),
           let url = URL(string: urlStr) {
          DispatchQueue.main.async {
            UIApplication.shared.open(url, options: [:]) { success in
              result(success)
            }
          }
        } else {
          result(false)
        }
      case "setKeepScreenOn":
        let args = call.arguments as? [String: Any]
        let enable = args?["enable"] as? Bool ?? false
        DispatchQueue.main.async {
          UIApplication.shared.isIdleTimerDisabled = enable
          result(true)
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    // 3. Section 3 Native PDF Renderer (com.zadaldhaker.app/nahhas_pdf)
    let pdfBridge = NahhasIosPdfBridge()
    nahhasPdfBridge = pdfBridge
    let pdfChannel = FlutterMethodChannel(
      name: "com.zadaldhaker.app/nahhas_pdf",
      binaryMessenger: messenger
    )
    pdfChannel.setMethodCallHandler { [weak pdfBridge] call, result in
      pdfBridge?.handle(call, result: result)
    }

    // 4. Section 3 Lock-Screen / Bluetooth Media Controls (com.zadaldhaker.app/nahhas_media)
    let mediaChannel = FlutterMethodChannel(
      name: "com.zadaldhaker.app/nahhas_media",
      binaryMessenger: messenger
    )
    let mediaBridge = NahhasIosMediaBridge(channel: mediaChannel)
    nahhasMediaBridge = mediaBridge
    mediaChannel.setMethodCallHandler { [weak mediaBridge] call, result in
      mediaBridge?.handle(call, result: result)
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

/// Zero-dependency native iOS PDF renderer for Section 3 Books Library using `PDFKit`.
private final class NahhasIosPdfBridge {
  private let queue = DispatchQueue(label: "com.zadaldhaker.nahhas.pdf", qos: .userInitiated)
  private var activePath: String?
  private var document: PDFDocument?

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "open":
      guard let path = args?["path"] as? String, !path.isEmpty else {
        result(FlutterError(code: "INVALID_PATH", message: "PDF path is empty", details: nil))
        return
      }
      queue.async {
        do {
          let info = try self.openInternal(path: path)
          DispatchQueue.main.async { result(info) }
        } catch {
          DispatchQueue.main.async {
            result(FlutterError(code: "OPEN_FAILED", message: error.localizedDescription, details: nil))
          }
        }
      }
    case "renderPage":
      guard let path = args?["path"] as? String, !path.isEmpty else {
        result(FlutterError(code: "INVALID_PATH", message: "PDF path is empty", details: nil))
        return
      }
      let pageIndex = args?["pageIndex"] as? Int ?? 0
      let widthPx = min(max(args?["widthPx"] as? Int ?? 1240, 320), 2600)
      queue.async {
        do {
          let data = try self.renderPageInternal(path: path, pageIndex: pageIndex, targetWidth: widthPx)
          DispatchQueue.main.async { result(FlutterStandardTypedData(bytes: data)) }
        } catch {
          DispatchQueue.main.async {
            result(FlutterError(code: "RENDER_FAILED", message: error.localizedDescription, details: nil))
          }
        }
      }
    case "close":
      queue.async {
        self.document = nil
        self.activePath = nil
        DispatchQueue.main.async { result(true) }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func openInternal(path: String) throws -> [String: Any] {
    guard FileManager.default.fileExists(atPath: path) else {
      throw NSError(domain: "NahhasPdf", code: 1, userInfo: [NSLocalizedDescriptionKey: "PDF file does not exist"])
    }
    if activePath != path || document == nil {
      guard let doc = PDFDocument(url: URL(fileURLWithPath: path)) else {
        throw NSError(domain: "NahhasPdf", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to open PDF document"])
      }
      document = doc
      activePath = path
    }
    guard let doc = document else {
      throw NSError(domain: "NahhasPdf", code: 3, userInfo: [NSLocalizedDescriptionKey: "Document not initialized"])
    }
    var firstRatio = 0.707
    if doc.pageCount > 0, let page = doc.page(at: 0) {
      let bounds = page.bounds(for: .mediaBox)
      if bounds.height > 0 {
        firstRatio = Double(bounds.width / bounds.height)
      }
    }
    return [
      "pageCount": doc.pageCount,
      "aspectRatio": firstRatio,
    ]
  }

  private func renderPageInternal(path: String, pageIndex: Int, targetWidth: Int) throws -> Data {
    if activePath != path || document == nil {
      _ = try openInternal(path: path)
    }
    guard let doc = document, pageIndex >= 0, pageIndex < doc.pageCount,
          let page = doc.page(at: pageIndex) else {
      throw NSError(domain: "NahhasPdf", code: 4, userInfo: [NSLocalizedDescriptionKey: "Page index out of bounds"])
    }
    let bounds = page.bounds(for: .mediaBox)
    let srcW = max(bounds.width, 1.0)
    let srcH = max(bounds.height, 1.0)
    let scale = CGFloat(targetWidth) / srcW
    let targetHeight = min(max(Int(srcH * scale), 320), 3800)
    let size = CGSize(width: CGFloat(targetWidth), height: CGFloat(targetHeight))

    let format = UIGraphicsImageRendererFormat()
    format.scale = 1.0
    format.opaque = true
    let renderer = UIGraphicsImageRenderer(size: size, format: format)
    let image = renderer.image { ctx in
      UIColor.white.setFill()
      ctx.fill(CGRect(origin: .zero, size: size))
      let cg = ctx.cgContext
      cg.saveGState()
      cg.translateBy(x: 0, y: size.height)
      cg.scaleBy(x: scale, y: -scale)
      cg.translateBy(x: -bounds.origin.x, y: -bounds.origin.y)
      page.draw(with: .mediaBox, to: cg)
      cg.restoreGState()
    }
    guard let png = image.pngData() else {
      throw NSError(domain: "NahhasPdf", code: 5, userInfo: [NSLocalizedDescriptionKey: "Failed to encode PNG"])
    }
    return png
  }
}

/// Native iOS Lock-Screen & Bluetooth controls for Section 3 audio playback.
private final class NahhasIosMediaBridge {
  private weak var channel: FlutterMethodChannel?
  private var commandsBound = false
  private var isPlaying = false

  init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "updateSession":
      let title = args?["title"] as? String ?? "مصاحف الشيخ علي النحاس"
      let subtitle = args?["subtitle"] as? String ?? ""
      let playing = args?["playing"] as? Bool ?? false
      let canSkip = args?["canSkip"] as? Bool ?? true
      updateNowPlaying(title: title, subtitle: subtitle, playing: playing, canSkip: canSkip)
      result(true)
    case "stopSession":
      stopNowPlaying()
      result(true)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func updateNowPlaying(title: String, subtitle: String, playing: Bool, canSkip: Bool) {
    isPlaying = playing
    bindCommandsIfNeeded()
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.playback, mode: .spokenAudio, options: [.allowBluetoothA2DP])
      try session.setActive(true)
    } catch {}

    let center = MPRemoteCommandCenter.shared()
    center.playCommand.isEnabled = true
    center.pauseCommand.isEnabled = true
    center.togglePlayPauseCommand.isEnabled = true
    center.stopCommand.isEnabled = true
    center.nextTrackCommand.isEnabled = canSkip
    center.previousTrackCommand.isEnabled = canSkip

    var info: [String: Any] = [
      MPMediaItemPropertyTitle: title,
      MPMediaItemPropertyArtist: subtitle,
      MPNowPlayingInfoPropertyPlaybackRate: playing ? 1.0 : 0.0,
    ]
    if let appIcon = UIImage(named: "AppIcon") {
      info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: appIcon.size) { _ in appIcon }
    }
    MPNowPlayingInfoCenter.default().nowPlayingInfo = info
  }

  private func stopNowPlaying() {
    isPlaying = false
    MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    let center = MPRemoteCommandCenter.shared()
    center.playCommand.isEnabled = false
    center.pauseCommand.isEnabled = false
    center.togglePlayPauseCommand.isEnabled = false
    center.nextTrackCommand.isEnabled = false
    center.previousTrackCommand.isEnabled = false
    center.stopCommand.isEnabled = false
  }

  private func bindCommandsIfNeeded() {
    guard !commandsBound else { return }
    commandsBound = true
    let center = MPRemoteCommandCenter.shared()
    center.playCommand.addTarget { [weak self] _ in
      self?.emit("play")
      return .success
    }
    center.pauseCommand.addTarget { [weak self] _ in
      self?.emit("pause")
      return .success
    }
    center.togglePlayPauseCommand.addTarget { [weak self] _ in
      guard let self = self else { return .commandFailed }
      self.emit(self.isPlaying ? "pause" : "play")
      return .success
    }
    center.nextTrackCommand.addTarget { [weak self] _ in
      self?.emit("next")
      return .success
    }
    center.previousTrackCommand.addTarget { [weak self] _ in
      self?.emit("previous")
      return .success
    }
    center.stopCommand.addTarget { [weak self] _ in
      self?.emit("stop")
      return .success
    }
  }

  private func emit(_ command: String) {
    DispatchQueue.main.async { [weak self] in
      self?.channel?.invokeMethod("onMediaCommand", arguments: ["command": command])
    }
  }
}
