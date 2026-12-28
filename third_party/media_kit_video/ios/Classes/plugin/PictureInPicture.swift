// Ajout de Trivue : l'image dans l'image.
import AVFoundation
import AVKit
import Flutter
import UIKit

/// Une seule petite fenêtre pour toute l'appli. Tout se passe sur le fil
/// principal, sauf [show].
final class PictureInPicture: NSObject {
  static let shared = PictureInPicture()

  private final class LayerView: UIView {
    override class var layerClass: AnyClass { AVSampleBufferDisplayLayer.self }
    var video: AVSampleBufferDisplayLayer { layer as! AVSampleBufferDisplayLayer }
  }

  private var channel: FlutterMethodChannel?
  private var view: LayerView?
  private var controller: AVPictureInPictureController?
  private var outputs = NSHashTable<VideoOutput>.weakObjects()

  private var live = true
  private var paused = false
  private var duration: Double = 0
  /// Heure, à l'horloge du téléphone, où le film serait à zéro.
  private var origin: Double = 0

  /// La petite fenêtre s'ouvre ou est ouverte.
  private var open = false
  private var background = false

  private let lock = NSLock()
  private var target: AVSampleBufferDisplayLayer?

  /// Un délai accordé par iOS : l'échange de rendu coupe le son un instant, et
  /// iOS endort une appli muette.
  private var grace = UIBackgroundTaskIdentifier.invalid

  /// Vrai quand la puce graphique est interdite ou inutile.
  var reduced: Bool { open || background }

  func attach(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "trivue/pip", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result)
    }
    self.channel = channel
    let center = NotificationCenter.default
    center.addObserver(
      self, selector: #selector(didEnterBackground),
      name: UIApplication.didEnterBackgroundNotification, object: nil)
    center.addObserver(
      self, selector: #selector(didBecomeActive),
      name: UIApplication.didBecomeActiveNotification, object: nil)
  }

  func add(_ output: VideoOutput) { outputs.add(output) }

  private func handle(_ call: FlutterMethodCall, _ result: FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "enable":
      live = args?["live"] as? Bool ?? true
      result(enable())
    case "disable":
      disable()
      result(nil)
    case "start":
      controller?.startPictureInPicture()
      result(controller?.isPictureInPicturePossible ?? false)
    case "holds":
      result(open)
    case "update":
      update(
        paused: args?["paused"] as? Bool ?? false,
        position: args?["position"] as? Double ?? 0,
        duration: args?["duration"] as? Double ?? 0)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func enable() -> Bool {
    guard AVPictureInPictureController.isPictureInPictureSupported() else {
      return false
    }
    controller?.invalidatePlaybackState()
    if controller != nil { return true }
    let windows = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }.flatMap { $0.windows }
    guard let window = windows.first(where: { $0.isKeyWindow }) ?? windows.first
    else { return false }
    // iOS exige une vraie couche dans la fenêtre : elle est là, sous l'appli.
    let view = LayerView(frame: window.bounds)
    view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    view.isUserInteractionEnabled = false
    view.video.videoGravity = .resizeAspect
    window.insertSubview(view, at: 0)
    self.view = view
    lock.lock()
    target = view.video
    lock.unlock()

    let audio = AVAudioSession.sharedInstance()
    try? audio.setCategory(.playback, mode: .moviePlayback)
    try? audio.setActive(true)

    let controller = AVPictureInPictureController(
      contentSource: .init(
        sampleBufferDisplayLayer: view.video, playbackDelegate: self))
    controller.delegate = self
    controller.canStartPictureInPictureAutomaticallyFromInline = true
    self.controller = controller
    return true
  }

  private func disable() {
    if open { controller?.stopPictureInPicture() }
    controller?.canStartPictureInPictureAutomaticallyFromInline = false
    controller = nil
    open = false
    lock.lock()
    target = nil
    lock.unlock()
    view?.removeFromSuperview()
    view = nil
    restore()
  }

  private func update(paused: Bool, position: Double, duration: Double) {
    let origin = CACurrentMediaTime() - position
    let changed =
      paused != self.paused || duration != self.duration
      || abs(origin - self.origin) > 2
    guard changed else { return }
    self.paused = paused
    self.duration = duration
    self.origin = origin
    controller?.invalidatePlaybackState()
  }

  /// mpv a jeté ses images d'avance en changeant de rendu. Depuis n'importe
  /// quel fil.
  func redrawn(_ position: String?) {
    // Encore à l'ouverture : reprendre du début de ce qui est gardé.
    let position = position.flatMap(Double.init) ?? 0
    DispatchQueue.main.async {
      self.channel?.invokeMethod("redrawn", arguments: position)
    }
  }

  private func endGrace() {
    guard grace != .invalid else { return }
    UIApplication.shared.endBackgroundTask(grace)
    grace = .invalid
  }

  /// Depuis n'importe quel fil.
  func show(_ pixels: CVPixelBuffer) {
    lock.lock()
    defer { lock.unlock() }
    guard let target = target else { return }
    var format: CMVideoFormatDescription?
    CMVideoFormatDescriptionCreateForImageBuffer(
      allocator: nil, imageBuffer: pixels, formatDescriptionOut: &format)
    guard let format = format else { return }
    var timing = CMSampleTimingInfo(
      duration: .invalid,
      presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()),
      decodeTimeStamp: .invalid)
    var sample: CMSampleBuffer?
    CMSampleBufferCreateReadyWithImageBuffer(
      allocator: nil, imageBuffer: pixels, formatDescription: format,
      sampleTiming: &timing, sampleBufferOut: &sample)
    guard let sample = sample else { return }
    if let all = CMSampleBufferGetSampleAttachmentsArray(
      sample, createIfNecessary: true) as? [NSMutableDictionary]
    {
      all.first?[kCMSampleAttachmentKey_DisplayImmediately as NSString] = true
    }
    if target.status == .failed { target.flush() }
    target.enqueue(sample)
  }

  @objc private func didEnterBackground() {
    background = true
    if open {
      Casting.shared.stayAwake(true)
      endGrace()
      grace = UIApplication.shared.beginBackgroundTask { [weak self] in
        self?.endGrace()
      }
    }
    // Avant de rendre la main à iOS : après, un seul appel à la puce graphique
    // ferme l'appli.
    for output in outputs.allObjects { output.reduceNow() }
  }

  @objc private func didBecomeActive() {
    background = false
    Casting.shared.endAwake()
    endGrace()
    if open { controller?.stopPictureInPicture() }
    restore()
  }

  private func restore() {
    guard !reduced else { return }
    for output in outputs.allObjects { output.restore() }
  }
}

extension PictureInPicture: AVPictureInPictureControllerDelegate {
  func pictureInPictureControllerWillStartPictureInPicture(
    _ controller: AVPictureInPictureController
  ) {
    open = true
    for output in outputs.allObjects { output.reduce() }
    channel?.invokeMethod("open", arguments: nil)
  }

  func pictureInPictureController(
    _ controller: AVPictureInPictureController,
    failedToStartPictureInPictureWithError error: Error
  ) {
    NSLog("PictureInPicture: \(error.localizedDescription)")
    closed()
  }

  func pictureInPictureControllerDidStopPictureInPicture(
    _ controller: AVPictureInPictureController
  ) {
    closed()
  }

  private func closed() {
    open = false
    if background { Casting.shared.endAwake() }
    restore()
    // Fermée depuis une autre appli : il n'y a plus rien à regarder.
    channel?.invokeMethod("closed", arguments: background)
  }

  func pictureInPictureController(
    _ controller: AVPictureInPictureController,
    restoreUserInterfaceForPictureInPictureStopWithCompletionHandler
      completionHandler: @escaping (Bool) -> Void
  ) {
    completionHandler(true)
  }
}

extension PictureInPicture: AVPictureInPictureSampleBufferPlaybackDelegate {
  func pictureInPictureController(
    _ controller: AVPictureInPictureController, setPlaying playing: Bool
  ) {
    channel?.invokeMethod("playing", arguments: playing)
  }

  func pictureInPictureControllerTimeRangeForPlayback(
    _ controller: AVPictureInPictureController
  ) -> CMTimeRange {
    if live || duration <= 0 {
      return CMTimeRange(start: .negativeInfinity, duration: .positiveInfinity)
    }
    return CMTimeRange(
      start: CMTime(seconds: origin, preferredTimescale: 1000),
      duration: CMTime(seconds: duration, preferredTimescale: 1000))
  }

  func pictureInPictureControllerIsPlaybackPaused(
    _ controller: AVPictureInPictureController
  ) -> Bool { paused }

  func pictureInPictureController(
    _ controller: AVPictureInPictureController,
    didTransitionToRenderSize newRenderSize: CMVideoDimensions
  ) {}

  func pictureInPictureController(
    _ controller: AVPictureInPictureController,
    skipByInterval skipInterval: CMTime,
    completion completionHandler: @escaping () -> Void
  ) {
    channel?.invokeMethod("skip", arguments: skipInterval.seconds)
    completionHandler()
  }
}
