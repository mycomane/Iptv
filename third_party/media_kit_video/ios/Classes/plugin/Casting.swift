// Ajout de Trivue : envoyer l'image à une télé, par AirPlay ou Chromecast.
import AVFoundation
import AVKit
import Flutter
import UIKit

/// Ce que seul iOS peut faire : trouver les Chromecast du Wi-Fi, garder l'appli
/// éveillée, et jouer par AirPlay. Le reste est en Dart, dans lib/cast.
final class Casting: NSObject {
  static let shared = Casting()

  private var channel: FlutterMethodChannel?
  private var browser: NetServiceBrowser?
  private var services = [NetService]()
  private var silence: AVAudioPlayer?
  private var watch: Timer?
  private var casting = false
  private var player: AVPlayer?
  private var observations = [NSKeyValueObservation]()
  private var onTv: Timer?

  /// Un film a une fin et une position; une chaîne, non.
  private var film = false
  private var ends: NSObjectProtocol?
  private var clock: Any?

  /// Le silence partage la sortie de la télé : on le retient pendant un
  /// nouvel essai, pour que la télé ne reçoive que la vidéo.
  private var hush = false

  /// Un appel a pris le son, et la vidéo jouait avant lui.
  private var interrupted = false
  private var wanted = false
  private weak var button: AirPlayButton?

  private var stereo: StereoSound?
  private let mixing = DispatchQueue(label: "trivue.son")

  func attach(registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "trivue/cast", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result)
    }
    self.channel = channel
    registrar.register(AirPlayButtonFactory(), withId: "trivue/airplay-button")
    NotificationCenter.default.addObserver(
      self, selector: #selector(routeChanged),
      name: AVAudioSession.routeChangeNotification, object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(soundTaken),
      name: AVAudioSession.interruptionNotification, object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(resume),
      name: UIApplication.didBecomeActiveNotification, object: nil)
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "browse":
      browse(call.arguments as? Bool ?? false)
      result(nil)
    case "route":
      result(route)
    case "pick":
      button?.press()
      result(nil)
    case "awake":
      casting = call.arguments as? Bool ?? false
      stayAwake(casting)
      result(nil)
    case "load":
      guard let wanted = call.arguments as? [String: Any],
        let text = wanted["url"] as? String, let url = URL(string: text)
      else { return result(nil) }
      let from = wanted["from"] as? Double
      film = from != nil
      load(url, from: from.map { CMTime(seconds: $0, preferredTimescale: 600) })
      result(nil)
    case "play":
      wanted = true
      player?.play()
      resume()
      result(nil)
    case "seek":
      if let seconds = call.arguments as? Double {
        player?.seek(to: CMTime(seconds: seconds, preferredTimescale: 600)) {
          [weak self] _ in DispatchQueue.main.async { self?.tellNow() }
        }
      }
      result(nil)
    case "pause":
      wanted = false
      player?.pause()
      result(nil)
    case "mix-open":
      guard let sound = call.arguments as? [String: Any],
        let kind = sound["kind"] as? String,
        let setup = sound["setup"] as? FlutterStandardTypedData,
        let rate = sound["rate"] as? Int,
        let channels = sound["channels"] as? Int,
        let frames = sound["frames"] as? Int
      else { return result(false) }
      mixing.async {
        self.stereo = StereoSound(
          kind: kind, setup: setup.data, rate: Double(rate),
          channels: channels, frames: frames)
        let ready = self.stereo != nil
        DispatchQueue.main.async { result(ready) }
      }
    case "mix":
      let sounds = call.arguments as? [FlutterStandardTypedData] ?? []
      mixing.async {
        let mixed = self.stereo?.mix(sounds.map(\.data))
        DispatchQueue.main.async {
          result(mixed?.map { FlutterStandardTypedData(bytes: $0) })
        }
      }
    case "stop":
      stop()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: Chromecast

  private func browse(_ on: Bool) {
    browser?.stop()
    browser = nil
    services.forEach { $0.stop() }
    services = []
    guard on else { return }
    let browser = NetServiceBrowser()
    browser.delegate = self
    browser.searchForServices(ofType: "_googlecast._tcp.", inDomain: "local.")
    self.browser = browser
  }

  /// iOS endort une appli en arrière-plan qui ne joue rien; la télé perdrait
  /// alors la vidéo que l'iPhone lui sert.
  func stayAwake(_ on: Bool) {
    watch?.invalidate()
    watch = nil
    silence?.stop()
    silence = nil
    guard on else { return }
    let rate: UInt32 = 8000
    let count = rate * 2
    var wav = Data()
    func word(_ value: UInt32) {
      withUnsafeBytes(of: value.littleEndian) { wav.append(contentsOf: $0) }
    }
    func half(_ value: UInt16) {
      withUnsafeBytes(of: value.littleEndian) { wav.append(contentsOf: $0) }
    }
    wav.append(contentsOf: Array("RIFF".utf8))
    word(36 + count)
    wav.append(contentsOf: Array("WAVEfmt ".utf8))
    word(16)
    half(1)
    half(1)
    word(rate)
    word(rate * 2)
    half(2)
    half(16)
    wav.append(contentsOf: Array("data".utf8))
    word(count)
    wav.append(Data(count: Int(count)))
    openSession()
    silence = try? AVAudioPlayer(data: wav)
    silence?.numberOfLoops = -1
    silence?.play()
    // mpv, en rouvrant le son, peut l'arrêter.
    watch = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) {
      [weak self] _ in
      guard let self = self, !self.hush, !self.interrupted,
        let silence = self.silence,
        !silence.isPlaying
      else { return }
      self.openSession()
      silence.play()
    }
  }

  /// Fin de la petite fenêtre; une télé peut encore avoir besoin de nous.
  func endAwake() {
    if !casting && silence != nil { stayAwake(false) }
  }

  @discardableResult
  private func openSession() -> Bool {
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.playback, mode: .moviePlayback)
    do {
      try session.setActive(true)
      return true
    } catch {
      return false
    }
  }

  // MARK: Appels

  @objc private func soundTaken(_ note: Notification) {
    guard
      let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
      let type = AVAudioSession.InterruptionType(rawValue: raw)
    else { return }
    DispatchQueue.main.async {
      if type == .began {
        self.interrupted = self.casting
        // La suite attend la fin de l'appel : sans ça, le morceau où la télé
        // est rendue n'existerait plus après une minute et demie.
        if self.interrupted && self.player != nil { self.tell("paused") }
      } else {
        self.resume()
      }
    }
  }

  /// L'appel est fini : la vidéo repart où elle était. iOS ne le dit pas
  /// toujours; on essaie donc aussi quand l'appli revient à l'écran.
  @objc private func resume() {
    guard interrupted, openSession() else { return }
    interrupted = false
    guard casting else { return }
    silence?.play()
    if wanted { player?.play() }
    tellNow()
    checkRoute(after: 8)
    // Toujours rien : on recharge la vidéo où elle était rendue.
    guard wanted, let player = player else { return }
    DispatchQueue.main.asyncAfter(deadline: .now() + 12) {
      guard player === self.player, !self.interrupted, self.wanted,
        self.route != nil, player.timeControlStatus != .playing,
        let asset = player.currentItem?.asset as? AVURLAsset
      else { return }
      self.load(asset.url, from: player.currentTime())
    }
  }

  // MARK: AirPlay

  /// Nom de la télé choisie, s'il y en a une.
  private var route: String? {
    #if targetEnvironment(simulator)
      // Pas de télé ici : la vidéo joue dans l'iPhone simulé.
      return "Simulateur"
    #else
      return AVAudioSession.sharedInstance().currentRoute.outputs
        .first { $0.portType == .airPlay }?.portName
    #endif
  }

  @objc private func routeChanged() {
    DispatchQueue.main.async {
      let route = self.route
      self.channel?.invokeMethod("route", arguments: route)
      // Un appel change la sortie du son juste avant de s'annoncer.
      if route == nil { self.checkRoute(after: 2) }
    }
  }

  /// La télé n'est plus choisie : la vidéo jouerait sur l'iPhone.
  private func checkRoute(after seconds: Double) {
    guard let player = player else { return }
    DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
      if player === self.player, !self.interrupted, self.route == nil {
        self.tell("ended")
      }
    }
  }

  private func load(_ url: URL, again: Bool = false, from start: CMTime? = nil) {
    stop()
    if again {
      hush = true
      silence?.pause()
    }
    openSession()
    let item = AVPlayerItem(url: url)
    let player = AVPlayer(playerItem: item)
    player.allowsExternalPlayback = true
    player.usesExternalPlaybackWhileExternalScreenIsActive = true
    self.player = player
    wanted = true
    observations = [
      item.observe(\.status) { [weak self] item, _ in
        guard item.status == .failed else { return }
        NSLog("Casting: \(String(describing: item.error))")
        self?.tell("failed")
      },
      player.observe(\.timeControlStatus) { [weak self] _, _ in
        DispatchQueue.main.async { self?.tellNow() }
      },
    ]
    if let start = start, start.isNumeric { player.seek(to: start) }
    if film {
      ends = NotificationCenter.default.addObserver(
        forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main
      ) { [weak self] _ in self?.tell("finished") }
      clock = player.addPeriodicTimeObserver(
        forInterval: CMTime(seconds: 1, preferredTimescale: 600), queue: .main
      ) { [weak self] time in
        guard let self = self, let player = self.player,
          player.timeControlStatus == .playing
        else { return }
        let length = player.currentItem?.duration.seconds ?? 0
        self.channel?.invokeMethod(
          "time", arguments: [time.seconds, length.isFinite ? length : 0])
      }
    }
    player.play()
    #if !targetEnvironment(simulator)
      // La télé prend parfois le son seul : on recommence une fois. Une
      // enceinte AirPlay, elle, n'aura jamais l'image.
      onTv = Timer.scheduledTimer(
        withTimeInterval: again ? 15 : 10, repeats: false
      ) { [weak self] _ in
        guard let self = self, let player = self.player else { return }
        self.hush = false
        if player.isExternalPlaybackActive { return }
        if again {
          self.tell("failed")
        } else {
          self.load(url, again: true, from: start)
        }
      }
    #endif
  }

  private func stop() {
    onTv?.invalidate()
    onTv = nil
    hush = false
    observations = []
    if let ends = ends { NotificationCenter.default.removeObserver(ends) }
    ends = nil
    if let clock = clock { player?.removeTimeObserver(clock) }
    clock = nil
    player?.pause()
    player?.replaceCurrentItem(with: nil)
    player = nil
  }

  /// Pendant un appel, la vidéo est en pause, quoi qu'en dise le lecteur.
  private func tellNow() {
    guard let player = player, !interrupted else { return }
    switch player.timeControlStatus {
    case .playing: tell("playing")
    case .paused: tell("paused")
    default: tell("waiting")
    }
  }

  fileprivate func show(_ button: AirPlayButton) {
    self.button = button
  }

  private func tell(_ state: String) {
    DispatchQueue.main.async {
      self.channel?.invokeMethod("state", arguments: state)
    }
  }
}

extension Casting: NetServiceBrowserDelegate, NetServiceDelegate {
  func netServiceBrowser(
    _ browser: NetServiceBrowser, didFind service: NetService,
    moreComing: Bool
  ) {
    services.append(service)
    service.delegate = self
    service.resolve(withTimeout: 10)
  }

  func netServiceBrowser(
    _ browser: NetServiceBrowser, didRemove service: NetService,
    moreComing: Bool
  ) {
    services.removeAll { $0.name == service.name }
    channel?.invokeMethod("lost", arguments: service.name)
  }

  func netServiceDidResolveAddress(_ service: NetService) {
    guard let host = service.addresses?.lazy.compactMap(ipv4).first else {
      return
    }
    let record = service.txtRecordData().map(
      NetService.dictionary(fromTXTRecord:))
    let name = record?["fn"].flatMap { String(data: $0, encoding: .utf8) }
    let model = record?["md"].flatMap { String(data: $0, encoding: .utf8) }
    channel?.invokeMethod(
      "found",
      arguments: [
        "id": service.name, "name": name ?? service.name, "host": host,
        "port": service.port, "model": model ?? "",
      ] as [String: Any])
  }

  private func ipv4(_ address: Data) -> String? {
    address.withUnsafeBytes { raw -> String? in
      guard raw.count >= MemoryLayout<sockaddr_in>.size,
        raw.loadUnaligned(as: sockaddr.self).sa_family == sa_family_t(AF_INET)
      else { return nil }
      var ip = raw.loadUnaligned(as: sockaddr_in.self).sin_addr
      var text = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
      inet_ntop(AF_INET, &ip, &text, socklen_t(INET_ADDRSTRLEN))
      return String(cString: text)
    }
  }
}

/// Le bouton AirPlay d'Apple : seul lui peut montrer la liste des télés.
private final class AirPlayButtonFactory: NSObject, FlutterPlatformViewFactory {
  func create(
    withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?
  ) -> FlutterPlatformView {
    let button = AirPlayButton(frame: frame)
    Casting.shared.show(button)
    return button
  }
}

private final class AirPlayButton: NSObject, FlutterPlatformView {
  private let picker: AVRoutePickerView

  init(frame: CGRect) {
    picker = AVRoutePickerView(frame: frame)
    picker.prioritizesVideoDevices = true
    picker.tintColor = .white
    picker.activeTintColor = .white
    picker.backgroundColor = .clear
  }

  func view() -> UIView { picker }

  /// Comme si on touchait le symbole.
  func press() {
    for case let button as UIButton in picker.subviews {
      button.sendActions(for: .touchUpInside)
    }
  }
}
