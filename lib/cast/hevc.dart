import 'dart:typed_data';

/// Les couleurs écrites dans l'image elle-même : primaires, courbe, matrice,
/// et si tout l'éventail sert. Les fichiers oublient souvent de les répéter.
/// Nul si l'image n'en dit rien.
(List<int>, bool)? hevcColors(Uint8List config) {
  try {
    final sps = _sps(config);
    return sps == null ? null : _colors(_Reader(sps));
  } on RangeError {
    return null;
  }
}

/// La description de l'image, sans les octets de protection.
Uint8List? _sps(Uint8List config) {
  var at = 23;
  for (var i = 0; i < config[22]; i++) {
    final type = config[at] & 0x3F;
    final count = config[at + 1] << 8 | config[at + 2];
    at += 3;
    for (var j = 0; j < count; j++) {
      final size = config[at] << 8 | config[at + 1];
      at += 2;
      if (type == 33) {
        final nal = Uint8List.sublistView(config, at + 2, at + size);
        final out = BytesBuilder();
        var zeros = 0;
        for (final byte in nal) {
          if (zeros >= 2 && byte == 3) {
            zeros = 0;
            continue;
          }
          zeros = byte == 0 ? zeros + 1 : 0;
          out.addByte(byte);
        }
        return out.takeBytes();
      }
      at += size;
    }
  }
  return null;
}

/// Suit la norme H.265, 7.3.2.2 : tout ce qui vient avant les couleurs.
(List<int>, bool)? _colors(_Reader r) {
  r.skip(4);
  final layers = r.bits(3);
  r.skip(1 + 88 + 8);
  final present = [for (var i = 0; i < layers; i++) (r.flag(), r.flag())];
  if (layers > 0) r.skip((8 - layers) * 2);
  for (final (profile, level) in present) {
    r.skip((profile ? 88 : 0) + (level ? 8 : 0));
  }
  r.number();
  if (r.number() == 3) r.skip(1);
  r
    ..number()
    ..number();
  if (r.flag()) {
    for (var i = 0; i < 4; i++) {
      r.number();
    }
  }
  r
    ..number()
    ..number();
  final orderBits = r.number() + 4;
  for (var i = r.flag() ? 0 : layers; i <= layers; i++) {
    r
      ..number()
      ..number()
      ..number();
  }
  for (var i = 0; i < 6; i++) {
    r.number();
  }
  if (r.flag() && r.flag()) _skipScaling(r);
  r.skip(2);
  if (r.flag()) {
    r
      ..skip(8)
      ..number()
      ..number()
      ..skip(1);
  }
  final sets = r.number();
  var pictures = 0;
  for (var i = 0; i < sets; i++) {
    if (i > 0 && r.flag()) {
      r
        ..skip(1)
        ..number();
      var kept = 0;
      for (var j = 0; j <= pictures; j++) {
        if (r.flag() || r.flag()) kept++;
      }
      pictures = kept;
    } else {
      pictures = r.number() + r.number();
      for (var j = 0; j < pictures; j++) {
        r
          ..number()
          ..skip(1);
      }
    }
  }
  if (r.flag()) {
    final count = r.number();
    for (var i = 0; i < count; i++) {
      r.skip(orderBits + 1);
    }
  }
  r.skip(2);
  if (!r.flag()) return null;
  if (r.flag() && r.bits(8) == 255) r.skip(32);
  if (r.flag()) r.skip(1);
  if (!r.flag()) return null;
  r.skip(3);
  final full = r.flag();
  if (!r.flag()) return null;
  return ([r.bits(8), r.bits(8), r.bits(8)], full);
}

void _skipScaling(_Reader r) {
  for (var size = 0; size < 4; size++) {
    for (var matrix = 0; matrix < 6; matrix += size == 3 ? 3 : 1) {
      if (!r.flag()) {
        r.number();
        continue;
      }
      if (size > 1) r.number();
      for (var i = 0; i < (size == 0 ? 16 : 64); i++) {
        r.number();
      }
    }
  }
}

class _Reader {
  _Reader(this._data);

  final Uint8List _data;
  int _at = 0;

  bool flag() {
    final bit = _data[_at >> 3] >> (7 - _at % 8) & 1;
    _at++;
    return bit == 1;
  }

  int bits(int count) {
    var value = 0;
    for (var i = 0; i < count; i++) {
      value = value << 1 | (flag() ? 1 : 0);
    }
    return value;
  }

  void skip(int count) => _at += count;

  /// Un nombre de longueur variable. Avec signe ou non, la longueur est la même.
  int number() {
    var zeros = 0;
    while (!flag()) {
      zeros++;
    }
    return (1 << zeros) - 1 + bits(zeros);
  }
}
