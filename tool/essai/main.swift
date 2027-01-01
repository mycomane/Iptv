import Foundation
// Temporaire : StereoSound par l'entrée et la sortie, pour un essai Dart.
func read(_ n: Int) -> Data {
  var d = Data()
  while d.count < n {
    let p = FileHandle.standardInput.readData(ofLength: n - d.count)
    if p.isEmpty { exit(0) }
    d.append(p)
  }
  return d
}
func number() -> Int { read(4).reduce(0) { $0 << 8 | Int($1) } }
func write(_ v: Int) {
  FileHandle.standardOutput.write(Data([UInt8(v >> 24 & 255), UInt8(v >> 16 & 255), UInt8(v >> 8 & 255), UInt8(v & 255)]))
}
var sound: StereoSound?
while true {
  if number() == 0 {
    let kind = ["aac", "ac-3", "ec-3"][number()], frames = number()
    let rate = number(), channels = number()
    sound = StereoSound(
      kind: kind, setup: read(number()), rate: Double(rate), channels: channels, frames: frames)
    write(sound == nil ? 0 : 1)
  } else {
    let packets = (0..<number()).map { _ in read(number()) }
    guard let out = sound?.mix(packets) else { write(0); continue }
    write(out.count + 1)
    for p in out { write(p.count); FileHandle.standardOutput.write(p) }
  }
}
