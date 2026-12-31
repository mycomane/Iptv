// Ajout de Trivue : un son AAC à plusieurs canaux, ramené à deux.
import AVFoundation

/// Bien des télés refusent l'AAC 5.1. Garde le fil d'un appel à l'autre : les
/// sons qui sortent se suivent, avec le retard habituel d'un encodeur AAC.
final class StereoSound {
  private let decoder: AVAudioConverter
  private let encoder: AVAudioConverter
  private let source: AVAudioFormat
  private let many: AVAudioFormat
  private let two: AVAudioFormat
  private let coded: AVAudioFormat

  /// [setup] décrit le son, comme dans un fichier MP4 (« esds »).
  init?(setup: Data, rate: Double, channels: Int) {
    // L'ordre des canaux de la norme AAC : centre, gauche, droite, arrières,
    // puis les graves.
    let layouts: [Int: AudioChannelLayoutTag] = [
      3: kAudioChannelLayoutTag_AAC_3_0, 4: kAudioChannelLayoutTag_AAC_4_0,
      5: kAudioChannelLayoutTag_AAC_5_0, 6: kAudioChannelLayoutTag_AAC_5_1,
      8: kAudioChannelLayoutTag_AAC_7_1,
    ]
    guard let tag = layouts[channels],
      let layout = AVAudioChannelLayout(layoutTag: tag)
    else { return nil }
    var from = AudioStreamBasicDescription(
      mSampleRate: rate, mFormatID: kAudioFormatMPEG4AAC, mFormatFlags: 0,
      mBytesPerPacket: 0, mFramesPerPacket: 1024, mBytesPerFrame: 0,
      mChannelsPerFrame: UInt32(channels), mBitsPerChannel: 0, mReserved: 0)
    var to = from
    to.mChannelsPerFrame = 2
    let many = AVAudioFormat(
      commonFormat: .pcmFormatFloat32, sampleRate: rate, interleaved: false,
      channelLayout: layout)
    guard
      let two = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2),
      let source = AVAudioFormat(streamDescription: &from, channelLayout: layout),
      let coded = AVAudioFormat(streamDescription: &to),
      let decoder = AVAudioConverter(from: source, to: many),
      let encoder = AVAudioConverter(from: two, to: coded)
    else { return nil }
    decoder.magicCookie = setup
    decoder.primeMethod = .none
    encoder.bitRate = 192_000
    self.source = source
    self.many = many
    self.two = two
    self.coded = coded
    self.decoder = decoder
    self.encoder = encoder
  }

  /// Nul si le son est illisible.
  func mix(_ packets: [Data]) -> [Data]? {
    guard let sound = decode(packets) else { return nil }
    return encode(sound)
  }

  private func decode(_ packets: [Data]) -> AVAudioPCMBuffer? {
    guard
      let out = AVAudioPCMBuffer(
        pcmFormat: many, frameCapacity: UInt32(packets.count + 4) * 1024)
    else { return nil }
    var next = 0
    var error: NSError?
    let status = decoder.convert(to: out, error: &error) { wanted, state in
      let count = min(max(1, Int(wanted)), packets.count - next)
      guard count > 0 else {
        state.pointee = .noDataNow
        return nil
      }
      let part = packets[next..<next + count]
      next += count
      let bytes = AVAudioCompressedBuffer(
        format: self.source, packetCapacity: UInt32(count),
        maximumPacketSize: max(1, part.map(\.count).max() ?? 1))
      var at = 0
      for (i, packet) in part.enumerated() {
        packet.copyBytes(
          to: bytes.data.advanced(by: at).assumingMemoryBound(to: UInt8.self),
          count: packet.count)
        bytes.packetDescriptions?[i] = AudioStreamPacketDescription(
          mStartOffset: Int64(at), mVariableFramesInPacket: 0,
          mDataByteSize: UInt32(packet.count))
        at += packet.count
      }
      bytes.byteLength = UInt32(at)
      bytes.packetCount = UInt32(count)
      state.pointee = .haveData
      return bytes
    }
    if status == .error {
      NSLog("StereoSound: décodage \(String(describing: error))")
      return nil
    }
    return out
  }

  private func encode(_ sound: AVAudioPCMBuffer) -> [Data]? {
    var used = 0
    var packets = [Data]()
    while true {
      let out = AVAudioCompressedBuffer(
        format: coded, packetCapacity: 64,
        maximumPacketSize: encoder.maximumOutputPacketSize)
      var error: NSError?
      let status = encoder.convert(to: out, error: &error) { wanted, state in
        let count = min(Int(wanted), Int(sound.frameLength) - used)
        guard count > 0,
          let part = AVAudioPCMBuffer(
            pcmFormat: self.two, frameCapacity: UInt32(count))
        else {
          state.pointee = .noDataNow
          return nil
        }
        part.frameLength = UInt32(count)
        self.fold(sound, from: used, into: part)
        used += count
        state.pointee = .haveData
        return part
      }
      if status == .error {
        NSLog("StereoSound: encodage \(String(describing: error))")
        return nil
      }
      if let table = out.packetDescriptions {
        for i in 0..<Int(out.packetCount) {
          packets.append(
            Data(
              bytes: out.data.advanced(by: Int(table[i].mStartOffset)),
              count: Int(table[i].mDataByteSize)))
        }
      }
      if status != .haveData || out.packetCount == 0 { return packets }
    }
  }

  /// Les voix sont au centre : elles vont des deux côtés. Les graves à part
  /// sont laissés de côté, comme le veut la norme.
  private func fold(
    _ sound: AVAudioPCMBuffer, from: Int, into part: AVAudioPCMBuffer
  ) {
    guard let all = sound.floatChannelData, let sides = part.floatChannelData
    else { return }
    let channels = Int(sound.format.channelCount)
    let last = channels == 6 || channels == 8 ? channels - 1 : channels
    for i in 0..<Int(part.frameLength) {
      let center = all[0][from + i] * 0.7071
      var (left, right) = (center + all[1][from + i], center + all[2][from + i])
      if last == 4 {
        let back = all[3][from + i] * 0.5
        left += back
        right += back
      } else {
        for c in 3..<max(3, last) {
          let sample = all[c][from + i] * 0.7071
          if c % 2 == 1 { left += sample } else { right += sample }
        }
      }
      // Assez bas pour que tout à la fois sature rarement.
      sides[0][i] = max(-1, min(1, left * 0.6))
      sides[1][i] = max(-1, min(1, right * 0.6))
    }
  }
}
