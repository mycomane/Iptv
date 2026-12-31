import 'dart:typed_data';

import 'mkv.dart';

/// Bien des films en 1080p se disent de niveau 4.2, fait pour 60 images par
/// seconde, et n'en ont que 24 ou 25. Un vieux Chromecast s'arrête à 4.1 et les
/// refuse sur ce seul chiffre : on dit le vrai niveau.
const _said = 42, _real = 41;

/// Ce que le niveau 4.1 permet, en carrés de 16 points.
const _maxPicture = 8192, _maxPerSecond = 245760;

/// Corrige [track] s'il le faut; [pace] est son nombre d'images par seconde.
bool easeLevel(MkvTrack track, double pace) {
  final old = track.private;
  if (track.codec != 'V_MPEG4/ISO/AVC' || old.length < 13) return false;
  if (old[3] != _said || pace <= 0) return false;
  final squares = ((track.width + 15) >> 4) * ((track.height + 15) >> 4);
  if (squares > _maxPicture || squares * pace > _maxPerSecond * 1.01) {
    return false;
  }
  final config = Uint8List.fromList(old);
  config[3] = _real;
  var at = 6;
  for (var i = 0; i < (config[5] & 0x1F); i++) {
    if (at + 6 > config.length) return false;
    final size = config[at] << 8 | config[at + 1];
    _fix(config, at + 2, size);
    at += 2 + size;
  }
  track.private = config;
  return true;
}

/// Certaines images répètent les réglages : même correction.
Uint8List easePicture(MkvTrack track, Uint8List data) {
  final sizes = (track.private[4] & 3) + 1;
  Uint8List? out;
  for (var at = 0; at + sizes < data.length;) {
    var size = 0;
    for (var i = 0; i < sizes; i++) {
      size = size << 8 | data[at + i];
    }
    at += sizes;
    final kind = data[at] & 0x1F;
    // L'image elle-même : les réglages sont toujours devant.
    if (kind >= 1 && kind <= 5) break;
    if (kind == 7) _fix(out ??= Uint8List.fromList(data), at, size);
    at += size;
  }
  return out ?? data;
}

void _fix(Uint8List bytes, int at, int size) {
  if (size > 3 && at + 3 < bytes.length && bytes[at + 3] == _said) {
    bytes[at + 3] = _real;
  }
}
