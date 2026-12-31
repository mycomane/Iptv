import AVFoundation
// Joue chaque liste avec le lecteur d'Apple, du début puis du milieu.
for name in CommandLine.arguments.dropFirst() {
  for from in [0.0, 22.0] {
    let item = AVPlayerItem(url: URL(string: "http://127.0.0.1:8000/\(name)/film.m3u8")!)
    let player = AVPlayer(playerItem: item)
    if from > 0 { player.seek(to: CMTime(seconds: from, preferredTimescale: 600)) }
    player.play()
    RunLoop.main.run(until: Date().addingTimeInterval(17))
    print("ESSAI", name, "de", from, "a", item.currentTime().seconds, "etat", item.status.rawValue,
      "image", item.presentationSize, "erreur", item.error.map { "\($0)" } ?? "-")
    for e in item.errorLog()?.events ?? [] {
      print("  journal", e.errorStatusCode, e.errorDomain, e.errorComment ?? "")
    }
    let log = item.accessLog()?.events.last
    print("  sautees", log?.numberOfDroppedVideoFrames ?? -1, "arrets", log?.numberOfStalls ?? -1)
    player.pause()
  }
}
