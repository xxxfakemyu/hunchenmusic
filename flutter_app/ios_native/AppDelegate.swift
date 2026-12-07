import UIKit
import Flutter
import AVFoundation

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var player: AVPlayer?
  private var timeObserver: Any?
  private var events: FlutterEventSink?
  private var timer: Timer?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    guard let controller = window?.rootViewController as? FlutterViewController else {
      return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    let channel = FlutterMethodChannel(name: "huncher/audio", binaryMessenger: controller.binaryMessenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      switch call.method {
      case "play":
        guard let args = call.arguments as? [String: Any], let urlStr = args["url"] as? String,
              let url = URL(string: urlStr) else { result(FlutterError(code: "badurl", message: nil, details: nil)); return }
        self.play(url: url)
        result(nil)
      case "pause":
        self.player?.pause(); self.emit(); result(nil)
      case "resume":
        self.player?.play(); self.emit(); result(nil)
      case "seek":
        guard let ratio = call.arguments as? Double, let item = self.player?.currentItem else { result(nil); return }
        let dur = item.duration.seconds
        if dur.isFinite && dur > 0, let player = self.player {
          player.seek(to: CMTime(seconds: dur * ratio, preferredTimescale: 1000))
        }
        result(nil)
      case "stop":
        self.player?.pause(); self.player = nil; self.emit(); result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    let eventChannel = FlutterEventChannel(name: "huncher/audio_events", binaryMessenger: controller.binaryMessenger)
    eventChannel.setStreamHandler(StreamHandler(onListen: { [weak self] sink in
      self?.events = sink
      self?.emit()
    }, onCancel: { [weak self] in self?.events = nil }))

    try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
    try? AVAudioSession.sharedInstance().setActive(true)

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func play(url: URL) {
    player?.pause()
    let item = AVPlayerItem(url: url)
    player = AVPlayer(playerItem: item)
    NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
      self?.player?.pause(); self?.emit()
    }
    player?.play()
    timer?.invalidate()
    timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in self?.emit() }
    emit()
  }

  private func emit() {
    guard let sink = events else { return }
    let playing = player?.rate ?? 0 > 0
    var pos = 0.0
    var dur = 0.0
    if let item = player?.currentItem {
      pos = item.currentTime().seconds
      dur = item.duration.seconds
    }
    if !pos.isFinite { pos = 0 }
    if !dur.isFinite { dur = 0 }
    sink(["position": pos, "duration": dur, "playing": playing])
  }
}

final class StreamHandler: NSObject, FlutterStreamHandler {
  private let onListenCb: (@escaping FlutterEventSink) -> Void
  private let onCancelCb: () -> Void
  init(onListen: @escaping (@escaping FlutterEventSink) -> Void, onCancel: @escaping () -> Void) {
    onListenCb = onListen
    onCancelCb = onCancel
  }
  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    onListenCb(events); return nil
  }
  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    onCancelCb(); return nil
  }
}
