import 'dart:typed_data';

/// Formats d'image qu'on peut trouver dans un flux MPEG-TS.
enum TsVideo { h264, hevc, other }

typedef TsSegment = ({Uint8List bytes, double seconds});

/// Découpe un flux MPEG-TS en morceaux qui commencent chacun sur une image
/// complète, pour en faire du HLS. Rien n'est recompressé.
class TsSegmenter {
  TsSegmenter({
    this.minSeconds = 4,
    this.patience = 0,
    this.wholeSounds = false,
  });

  static const _packet = 188;
  static const _wrap = 1 << 33;

  /// L'heure de décodage varie un peu d'une image complète à l'autre.
  static const _jitter = 0.2;

  /// Aucun morceau n'est plus long : au pire, on coupe au milieu.
  int maxSeconds = 12;

  /// On coupe à la première image complète après cette durée.
  final double minSeconds;

  /// Secondes laissées au flux pour donner une image complète qui remet le
  /// décodeur à neuf (IDR). Bien des chaînes n'en envoient que rarement; partir
  /// sur une autre peut arrêter le lecteur d'une télé.
  final double patience;

  /// Chaque morceau contient des bouts de son entiers. L'image suivante arrive
  /// toujours au milieu de l'un d'eux; une télé qui lit les morceaux un à un
  /// perdrait le bout coupé.
  final bool wholeSounds;
  final _sounds = <int>{};

  /// Le morceau qui attend la fin de ses sons, et ceux qui manquent.
  BytesBuilder? _closing;
  double _closingSeconds = 0;
  final _unfinished = <int>{};

  /// Au-delà, un son s'est arrêté : on n'attend plus.
  static const _soundWait = 0.7;

  /// Le premier morceau commence sur une telle image. Nul si on ne sait pas.
  bool? fresh;
  int? _firstKey;
  int _zeros = 0;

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

  /// Heure d'affichage de la toute première image complète. Celles qui la
  /// suivent dans le flux mais s'affichent avant dépendent d'images qu'on n'a
  /// pas : on les enlève.
  int? _opening;
  bool _skipping = false;
  int _removed = 0;

  /// Trous de la chaîne elle-même, tels que reçus : des paquets manquent, ou
  /// l'heure des images saute. La télé les montre comme de petits à-coups.
  int gaps = 0;
  int? _counter;
  int? _lastTime;

  /// Un trou fait souvent les deux; on ne le compte qu'une fois.
  bool _gap = false;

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
    if (pid == _videoPid && p[3] & 0x10 != 0) {
      final counter = p[3] & 0x0F;
      if (_counter case final last? when counter != last) {
        if (counter != (last + 1) & 0x0F) _gap = true;
      }
      _counter = counter;
    }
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
    if (_opening != null && pid == _videoPid && readable && !_skipping) {
      _findSlice(p, payload);
    }
    // Avant la première image complète, rien n'est montrable.
    if (_current case final current?) {
      if (pid != _videoPid) {
        if (starts && readable) {
          if (_isSound(p, payload)) _sounds.add(pid);
          _unfinished.remove(pid);
        }
        (_unfinished.contains(pid) ? _closing! : current).add(p);
      } else if (_skipping) {
        if (p[3] & 0x10 != 0) _removed++;
      } else if (_removed % 16 == 0) {
        current.add(p);
      } else {
        // Les paquets sont numérotés de 0 à 15 : aucun trou ne doit paraître.
        current.add(
          Uint8List.fromList(p)
            ..[3] = p[3] & 0xF0 | (p[3] & 0x0F) - _removed & 0x0F,
        );
      }
    }
    if (_closing != null && _unfinished.isEmpty) done ??= _close();
    return done;
  }

  static bool _isSound(Uint8List p, int at) =>
      at + 4 <= _packet &&
      p[at] == 0 &&
      p[at + 1] == 0 &&
      p[at + 2] == 1 &&
      (p[at + 3] & 0xE0 == 0xC0 || p[at + 3] == 0xBD);

  TsSegment _close() {
    final bytes = _closing!.takeBytes();
    _closing = null;
    _unfinished.clear();
    return (bytes: bytes, seconds: _closingSeconds);
  }

  TsSegment? _onImage(Uint8List p, int at) {
    final time = _time(p, at);
    if (time == null) return null;
    _firstTime ??= time;
    if (_lastTime case final last?) {
      final step = _signed(time - last) / 90000;
      if (step < 0 || step > 0.3) _gap = true;
    }
    _lastTime = time;
    if (_gap && _current != null) gaps++;
    _gap = false;
    final key = _isKey(p, at);
    final current = _current;
    if (current == null) {
      if (key) {
        lead = _signed(time - _firstTime!) / 90000;
        _open(p, at, time);
      }
      return null;
    }
    if (_opening case final opening?) {
      _skipping = _signed(_stamp(p, at + 9) - opening) < 0;
      if (_skipping) return null;
      _opening = null;
    }
    if (fresh == false && _signed(time - _firstKey!) < patience * 90000) {
      if (key) _open(p, at, time);
      return null;
    }
    final seconds = _signed(time - _start) / 90000;
    if (_closing != null && seconds.abs() > _soundWait) return _close();
    // Un recul viendrait d'images dans le désordre : on attend la suivante.
    if (seconds < 0) return null;
    if (seconds < (key ? minSeconds - _jitter : maxSeconds)) return null;
    if (wholeSounds && _sounds.isNotEmpty) {
      _closing = current;
      _closingSeconds = seconds;
      _unfinished.addAll(_sounds);
      _begin(time);
      return null;
    }
    final bytes = current.takeBytes();
    _begin(time);
    return (bytes: bytes, seconds: seconds);
  }

  void _open(Uint8List p, int at, int time) {
    _begin(time);
    _firstKey ??= time;
    _opening = _stamp(p, at + 9);
    _skipping = false;
    fresh = null;
    _zeros = 0;
  }

  /// Lit la nature de la première image : 5, elle ne dépend de rien; 1, les
  /// suivantes peuvent se servir d'images d'avant.
  void _findSlice(Uint8List p, int payload) {
    if (video != TsVideo.h264) return;
    for (var i = payload; fresh == null && i < _packet; i++) {
      if (_zeros == 3) {
        final type = p[i] & 0x1F;
        if (type == 5 || type == 1) fresh = type == 5;
        _zeros = 0;
      } else if (p[i] == 0) {
        _zeros = _zeros < 2 ? _zeros + 1 : 2;
      } else {
        // Trois, c'est « 0 0 1 » : l'octet suivant dit la nature.
        _zeros = _zeros == 2 && p[i] == 1 ? 3 : 0;
      }
    }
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
    return _stamp(p, i);
  }

  static int _stamp(Uint8List p, int i) =>
      (p[i] >> 1 & 0x07) << 30 |
      p[i + 1] << 22 |
      p[i + 2] >> 1 << 15 |
      p[i + 3] << 7 |
      p[i + 4] >> 1;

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
