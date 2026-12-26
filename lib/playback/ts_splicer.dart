import 'dart:typed_data';

import 'ts_timeline.dart';

/// Recoud un flux MPEG-TS après une reconnexion.
///
/// À la reconnexion, un serveur renvoie souvent des secondes déjà reçues. Sans
/// tri, l'image recule et mpv perd le compte de sa réserve. On se repère donc
/// à l'horloge du flux (PCR) pour jeter ce qu'on a déjà. Ce qui reste passe par
/// [TsTimeline], qui garde cette horloge continue.
class TsSplicer {
  static const packetSize = 188;
  static const _sync = 0x47;

  /// Le PCR compte à 90 kHz sur 33 bits, puis recommence à zéro.
  static const _clockWrap = 1 << 33;

  /// Un recul plus grand vient d'une horloge remise à zéro, pas d'un rattrapage.
  static const _maxOverlap = 180 * 90000;

  /// Sans PCR après tant d'octets, on laisse passer le flux tel quel.
  static const _maxSearch = 4 * 1024 * 1024;

  final _timeline = TsTimeline();

  /// Durée transmise jusqu'ici, en secondes.
  double get seconds => _timeline.seconds;

  Uint8List _rest = Uint8List(0);
  int? _lastPcr;
  int _packetsSincePcr = 0;
  bool _searching = false;
  int _searched = 0;
  int _skip = 0;

  /// À appeler avant les premiers octets d'une nouvelle connexion.
  void reconnected() {
    _timeline.reconnected();
    _rest = Uint8List(0);
    _searching = _lastPcr != null;
    _searched = 0;
    _skip = 0;
  }

  /// Rend les paquets entiers à transmettre; garde le reste pour la suite.
  Uint8List add(List<int> chunk) {
    final data = Uint8List(_rest.length + chunk.length)
      ..setAll(0, _rest)
      ..setAll(_rest.length, chunk);
    final out = BytesBuilder(copy: false);
    var i = 0;
    while (i + packetSize <= data.length) {
      if (data[i] != _sync) {
        i++;
        continue;
      }
      if (_keep(data, i)) {
        _timeline.fix(data, i);
        out.add(Uint8List.sublistView(data, i, i + packetSize));
      }
      i += packetSize;
    }
    _rest = data.sublist(i);
    return out.takeBytes();
  }

  bool _keep(Uint8List data, int at) {
    final pcr = _pcr(data, at);
    if (_searching) {
      _searched += packetSize;
      if (pcr == null) {
        if (_searched < _maxSearch) return false;
      } else {
        final behind = (_lastPcr! - pcr) % _clockWrap;
        if (behind > 0 && behind <= _maxOverlap) return false;
        // Même horloge : on saute aussi les paquets déjà transmis après elle.
        if (behind == 0) _skip = _packetsSincePcr;
      }
      _searching = false;
    }
    if (_skip > 0) {
      _skip--;
      return false;
    }
    if (pcr != null) {
      _lastPcr = pcr;
      _packetsSincePcr = 0;
    }
    _packetsSincePcr++;
    return true;
  }

  static int? _pcr(Uint8List data, int at) {
    final hasAdaptation = data[at + 3] & 0x20 != 0;
    if (!hasAdaptation || data[at + 4] < 7 || data[at + 5] & 0x10 == 0) {
      return null;
    }
    return data[at + 6] << 25 |
        data[at + 7] << 17 |
        data[at + 8] << 9 |
        data[at + 9] << 1 |
        data[at + 10] >> 7;
  }
}
