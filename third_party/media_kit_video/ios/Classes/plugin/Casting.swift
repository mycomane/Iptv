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

  /// Le silence partage la sortie de la télé : on le retient pendant un
  /// nouvel essai, pour que la télé ne reçoive que la vidéo.
  private var hush = false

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
  }

  private func handle(_ call: FlutterMethodCall, _ result: FlutterResult) {
    switch call.method {
    case "browse":
      browse(call.arguments as? Bool ?? false)
      result(nil)
    case "route":
      result(route)
    case "awake":
      casting = call.arguments as? Bool ?? false
      stayAwake(casting)
      result(nil)
    case "load":
      guard let text = call.arguments as? String, let url = URL(string: text)
      else { return result(nil) }
      load(url)
      result(nil)
    case "play":
      player?.play()
      result(nil)
    case "pause":
      player?.pause()
      result(nil)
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
      guard let self = self, !self.hush, let silence = self.silence,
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

  private func openSession() {
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.playback, mode: .moviePlayback)
    try? session.setActive(true)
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
      if route == nil && self.player != nil { self.tell("ended") }
    }
  }

  private func load(_ url: URL, again: Bool = false) {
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
    observations = [
      item.observe(\.status) { [weak self] item, _ in
        guard item.status == .failed else { return }
        NSLog("Casting: \(String(describing: item.error))")
        self?.tell("failed")
      },
      player.observe(\.timeControlStatus) { [weak self] player, _ in
        switch player.timeControlStatus {
        case .playing: self?.tell("playing")
        case .paused: self?.tell("paused")
        default: self?.tell("waiting")
        }
      },
    ]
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
          self.load(url, again: true)
        }
      }
    #endif
  }

  private func stop() {
    onTv?.invalidate()
    onTv = nil
    hush = false
    observations = []
    player?.pause()
    player?.replaceCurrentItem(with: nil)
    player = nil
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
    channel?.invokeMethod(
      "found",
      arguments: [
        "id": service.name, "name": name ?? service.name, "host": host,
        "port": service.port,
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
  ) -> FlutterPlatformView { AirPlayButton(frame: frame) }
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
}
