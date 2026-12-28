import 'dart:typed_data';

/// Formats d'image qu'on peut trouver dans un flux MPEG-TS.
enum TsVideo { h264, hevc, other }

typedef TsSegment = ({Uint8List bytes, double seconds});

/// Découpe un flux MPEG-TS en morceaux qui commencent chacun sur une image
/// complète, pour en faire du HLS. Rien n'est recompressé.
class TsSegmenter {
  TsSegmenter({this.minSeconds = 4});

  static const _packet = 188;
  static const _wrap = 1 << 33;

  /// Aucun morceau n'est plus long : au pire, on coupe au milieu.
  static const maxSeconds = 12;

  /// On coupe à la première image complète après cette durée.
  final double minSeconds;

  /// Connu dès que la table du flux est lue.
  TsVideo? video;

  Uint8List _rest = Uint8List(0);
  Uint8List? _pat;
  Uint8List? _pmt;
  int? _pmtPid;
  int? _videoPid;
  BytesBuilder? _current;
  int _start = 0;
  int? _firstTime;

  /// Durée passée avant le premier morceau, faute d'image complète.
  double lead = 0;

  /// Le morceau en cours, pas encore terminé.
  Uint8List get pending => _current?.toBytes() ?? Uint8List(0);

  /// Rend les morceaux terminés par ces octets.
  List<TsSegment> add(List<int> chunk) {
    final data = Uint8List(_rest.length + chunk.length)
      ..setAll(0, _rest)
      ..setAll(_rest.length, chunk);
    final done = <TsSegment>[];
    var at = 0;
    while (at + _packet <= data.length) {
      if (data[at] != 0x47) {
        at++;
        continue;
      }
      final packet = Uint8List.sublistView(data, at, at + _packet);
      if (_take(packet) case final segment?) done.add(segment);
      at += _packet;
    }
    _rest = data.sublist(at);
    return done;
  }

  TsSegment? _take(Uint8List p) {
    final pid = (p[1] & 0x1F) << 8 | p[2];
    final starts = p[1] & 0x40 != 0;
    var payload = 4;
    if (p[3] & 0x20 != 0) payload += 1 + p[4];
    final readable = p[3] & 0x10 != 0 && p[3] & 0xC0 == 0 && payload < _packet;
    TsSegment? done;
    if (starts && readable) {
      if (pid == 0) {
        _readPat(p, payload);
      } else if (pid == _pmtPid) {
        _readPmt(p, payload);
      } else if (pid == _videoPid) {
        done = _onImage(p, payload);
      }
    }
    // Avant la première image complète, rien n'est montrable.
    _current?.add(p);
    return done;
  }

  TsSegment? _onImage(Uint8List p, int at) {
    final time = _time(p, at);
    if (time == null) return null;
    _firstTime ??= time;
    final key = _isKey(p, at);
    final current = _current;
    if (current == null) {
      if (key) {
        lead = _signed(time - _firstTime!) / 90000;
        _begin(time);
      }
      return null;
    }
    final seconds = _signed(time - _start) / 90000;
    // Un recul viendrait d'images dans le désordre : on attend la suivante.
    if (seconds < 0) return null;
    if (seconds < (key ? minSeconds : maxSeconds)) return null;
    final bytes = current.takeBytes();
    _begin(time);
    return (bytes: bytes, seconds: seconds);
  }

  void _begin(int time) {
    _start = time;
    _current = BytesBuilder()
      ..add(_pat!)
      ..add(_pmt!);
  }

  void _readPat(Uint8List p, int payload) {
    final table = payload + 1 + p[payload];
    if (table + 12 > _packet || p[table] != 0) return;
    final end = table + 3 + ((p[table + 1] & 0x0F) << 8 | p[table + 2]) - 4;
    for (var i = table + 8; i + 4 <= end && i + 4 <= _packet; i += 4) {
      if (p[i] << 8 | p[i + 1] == 0) continue;
      _pmtPid = (p[i + 2] & 0x1F) << 8 | p[i + 3];
      _pat = Uint8List.fromList(p);
      return;
    }
  }

  void _readPmt(Uint8List p, int payload) {
    final table = payload + 1 + p[payload];
    if (table + 12 > _packet || p[table] != 2) return;
    final end = table + 3 + ((p[table + 1] & 0x0F) << 8 | p[table + 2]) - 4;
    var i = table + 12 + ((p[table + 10] & 0x0F) << 8 | p[table + 11]);
    while (i + 5 <= end && i + 5 <= _packet) {
      final format = switch (p[i]) {
        0x1B => TsVideo.h264,
        0x24 => TsVideo.hevc,
        0x01 || 0x02 || 0x10 => TsVideo.other,
        _ => null,
      };
      if (format != null) {
        _videoPid = (p[i + 1] & 0x1F) << 8 | p[i + 2];
        video = format;
        _pmt = Uint8List.fromList(p);
        return;
      }
      i += 5 + ((p[i + 3] & 0x0F) << 8 | p[i + 4]);
    }
  }

  /// Heure de décodage, sinon d'affichage.
  static int? _time(Uint8List p, int at) {
    if (at + 14 > _packet || p[at] != 0 || p[at + 1] != 0 || p[at + 2] != 1) {
      return null;
    }
    final fields = p[at + 7] >> 6;
    if (fields < 2) return null;
    final i = fields == 3 && at + 19 <= _packet ? at + 14 : at + 9;
    return (p[i] >> 1 & 0x07) << 30 |
        p[i + 1] << 22 |
        p[i + 2] >> 1 << 15 |
        p[i + 3] << 7 |
        p[i + 4] >> 1;
  }

  bool _isKey(Uint8List p, int at) {
    final marked = p[3] & 0x20 != 0 && p[4] > 0 && p[5] & 0x40 != 0;
    if (marked) return true;
    // Beaucoup d'émetteurs oublient la marque : une image complète est alors
    // précédée des réglages de l'image (SPS).
    for (var i = at + 9 + p[at + 8]; i + 3 < _packet; i++) {
      if (p[i] != 0 || p[i + 1] != 0 || p[i + 2] != 1) continue;
      if (video == TsVideo.hevc) {
        final type = p[i + 3] >> 1 & 0x3F;
        if (type >= 16 && type <= 21 || type == 32) return true;
      } else if (video == TsVideo.h264) {
        final type = p[i + 3] & 0x1F;
        if (type == 5 || type == 7) return true;
      }
    }
    return false;
  }

  static int _signed(int value) {
    final v = value % _wrap;
    return v >= _wrap ~/ 2 ? v - _wrap : v;
  }
}
