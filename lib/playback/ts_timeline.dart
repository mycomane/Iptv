import 'dart:typed_data';

/// Garde l'horloge d'un flux MPEG-TS continue.
///
/// Une chaîne qui tourne en boucle, un changement d'émetteur ou un trou après
/// une coupure font sauter l'horloge. mpv se croit alors des heures d'avance,
/// cesse de télécharger et finit par geler. On décale donc les heures écrites
/// dans le flux pour que la suite s'enchaîne sans saut.
class TsTimeline {
  /// Les heures comptent à 90 kHz sur 33 bits, puis recommencent à zéro.
  static const _wrap = 1 << 33;
  static const _second = 90000;

  /// Écart normal entre deux PCR : au plus 0,1 s selon la norme.
  static const _maxClockStep = 2 * _second;

  /// Petit recul toléré : le décalage a pu être estimé juste avant ce PCR.
  static const _maxClockBack = _second;

  /// Une image ou un son arrive un peu avant l'heure où il doit jouer.
  static const _maxLate = 2 * _second;
  static const _maxEarly = 10 * _second;

  /// Écart donné à l'horloge au moment de recoudre un saut.
  static const _joinStep = _second ~/ 25;

  int _played = 0;

  /// Durée du flux passé jusqu'ici, en secondes.
  double get seconds => _played / _second;

  int? _clockPid;
  int? _clock;

  /// Décalage en cours, puis le précédent : autour d'un saut, l'image et le son
  /// ne changent pas d'heure au même paquet.
  int _offset = 0;
  int? _previousOffset;

  /// Avance habituelle de chaque piste sur l'horloge.
  final Map<int, int> _lead = {};

  /// À appeler avant les premiers octets d'une nouvelle connexion : les pistes
  /// peuvent y porter d'autres numéros.
  void reconnected() => _clockPid = null;

  /// Corrige sur place le paquet de 188 octets qui commence à [at].
  void fix(Uint8List data, int at) {
    final pid = (data[at + 1] & 0x1F) << 8 | data[at + 2];
    final flags = data[at + 3];
    var payload = at + 4;
    if (flags & 0x20 != 0) {
      final length = data[at + 4];
      if (length >= 7 && data[at + 5] & 0x10 != 0) _fixClock(data, at + 6, pid);
      payload += 1 + length;
    }
    final startsUnit = data[at + 1] & 0x40 != 0;
    final readable = flags & 0x10 != 0 && flags & 0xC0 == 0;
    if (startsUnit && readable && payload + 14 <= at + 188) {
      _fixUnit(data, payload, at + 188, pid);
    }
  }

  void _fixClock(Uint8List data, int i, int pid) {
    _clockPid ??= pid;
    if (pid != _clockPid) return;
    final raw =
        data[i] << 25 |
        data[i + 1] << 17 |
        data[i + 2] << 9 |
        data[i + 3] << 1 |
        data[i + 4] >> 7;
    final clock = _clock;
    if (clock != null) {
      final step = _signed(raw + _offset - clock);
      if (step < -_maxClockBack || step > _maxClockStep) {
        _shift(clock + _joinStep - raw);
      }
    }
    final value = _clock = (raw + _offset) % _wrap;
    if (clock != null) _played += _signed(value - clock);
    data[i] = value >> 25 & 0xFF;
    data[i + 1] = value >> 17 & 0xFF;
    data[i + 2] = value >> 9 & 0xFF;
    data[i + 3] = value >> 1 & 0xFF;
    data[i + 4] = (value & 1) << 7 | data[i + 4] & 0x7F;
  }

  void _fixUnit(Uint8List data, int i, int end, int pid) {
    if (data[i] != 0 || data[i + 1] != 0 || data[i + 2] != 1) return;
    final id = data[i + 3];
    // Son, image, ou flux privé (AC-3, sous-titres).
    final timed = id == 0xBD || id == 0xFD || id >= 0xC0 && id <= 0xEF;
    final fields = data[i + 7] >> 6;
    if (!timed || fields < 2 || _clock == null) return;
    final hasDts = fields == 3 && i + 19 <= end;
    // Le décalage se choisit sur l'heure de décodage, qui ne recule jamais.
    final reference = _read(data, hasDts ? i + 14 : i + 9);
    final offset = _offsetFor(reference, pid);
    _write(data, i + 9, _read(data, i + 9) + offset);
    if (hasDts) _write(data, i + 14, reference + offset);
  }

  int _offsetFor(int raw, int pid) {
    for (final offset in [_offset, ?_previousOffset]) {
      final lead = _signed(raw + offset - _clock!);
      if (lead >= -_maxLate && lead <= _maxEarly) {
        _lead[pid] = lead;
        return offset;
      }
    }
    // L'horloge a sauté, mais son prochain PCR n'est pas encore passé.
    _shift(_clock! + (_lead[pid] ?? _second) - raw);
    return _offset;
  }

  void _shift(int offset) {
    _previousOffset = _offset;
    _offset = offset % _wrap;
  }

  static int _signed(int value) {
    final v = value % _wrap;
    return v >= _wrap ~/ 2 ? v - _wrap : v;
  }

  static int _read(Uint8List d, int i) =>
      (d[i] >> 1 & 0x07) << 30 |
      d[i + 1] << 22 |
      d[i + 2] >> 1 << 15 |
      d[i + 3] << 7 |
      d[i + 4] >> 1;

  static void _write(Uint8List d, int i, int value) {
    final v = value % _wrap;
    d[i] = d[i] & 0xF0 | v >> 29 & 0x0E | 1;
    d[i + 1] = v >> 22 & 0xFF;
    d[i + 2] = v >> 14 & 0xFE | 1;
    d[i + 3] = v >> 7 & 0xFF;
    d[i + 4] = v << 1 & 0xFE | 1;
  }
}
