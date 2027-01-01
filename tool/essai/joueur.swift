import AVFoundation
for name in CommandLine.arguments.dropFirst() {
  for from in [0.0, 15.0] {
    let item = AVPlayerItem(url: URL(string: "http://127.0.0.1:8000/\(name)/film.m3u8")!)
    let player = AVPlayer(playerItem: item)
    if from > 0 { player.seek(to: CMTime(seconds: from, preferredTimescale: 600)) }
    player.play()
    for _ in 0..<50 where item.currentTime().seconds < from + 4 && item.error == nil {
      RunLoop.main.run(until: Date().addingTimeInterval(1))
    }
    print("ESSAI", name, "de", from, "a", item.currentTime().seconds, "etat", item.status.rawValue,
      "image", item.presentationSize, "erreur", item.error.map { "\($0)" } ?? "-")
    for e in item.errorLog()?.events ?? [] { print("  journal", e.errorStatusCode, e.errorDomain, e.errorComment ?? "") }
    player.pause()
  }
}
