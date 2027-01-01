import 'dart:typed_data';

import 'mkv.dart';

/// Bien des films en 1080p se disent de niveau 4.2, fait pour 60 images par
/// seconde, et n'en ont que 24 ou 25. Un vieux Chromecast s'arrête à 4.1 et les
/// refuse sur ce seul chiffre : on dit le vrai niveau.
const _said = 42, _real = 41;

/// Ce que le niveau 4.1 permet, en carrés de 16 points.
const _maxPicture = 8192, _maxPerSecond = 245760;

/// Trop d'images par seconde pour le niveau 4.1, mais pas trop grandes.
bool tooFast(MkvTrack track, double pace) {
  final squares = _squares(track);
  return track.codec == 'V_MPEG4/ISO/AVC' &&
      squares <= _maxPicture &&
      squares * pace > _maxPerSecond * 1.01;
}

int _squares(MkvTrack track) =>
    ((track.width + 15) >> 4) * ((track.height + 15) >> 4);

/// Images par seconde qu'un vieux Chromecast accepte en 1080p.
const _slow = 1 / 30.5;

/// Quelles images garder pour descendre vers 30 par seconde. On ne retire que
/// celles dont aucune autre ne dépend : rien à recompresser. [pictures] est dans
/// l'ordre du fichier.
List<(double, bool, Uint8List)> thinOut(
  MkvTrack track,
  List<(double, bool, Uint8List)> pictures,
) {
  final shown = [...pictures]..sort((a, b) => a.$1.compareTo(b.$1));
  final dropped = <(double, bool, Uint8List)>{};
  var last = double.negativeInfinity;
  for (final p in shown) {
    if (p.$1 - last < _slow && _spare(track, p.$3)) {
      dropped.add(p);
    } else {
      last = p.$1;
    }
  }
  return [
    for (final p in pictures)
      if (!dropped.contains(p)) p,
  ];
}

/// Vrai si aucune autre image ne dépend de celle-ci.
bool _spare(MkvTrack track, Uint8List data) {
  final sizes = (track.private[4] & 3) + 1;
  for (var at = 0; at + sizes < data.length;) {
    var size = 0;
    for (var i = 0; i < sizes; i++) {
      size = size << 8 | data[at + i];
    }
    at += sizes;
    final kind = data[at] & 0x1F;
    if (kind >= 1 && kind <= 5) return data[at] & 0x60 == 0;
    at += size;
  }
  return false;
}

/// Corrige [track] s'il le faut; [pace] est son nombre d'images par seconde.
/// Avec [thinned], la cadence aura été réduite.
bool easeLevel(MkvTrack track, double pace, {bool thinned = false}) {
  final old = track.private;
  if (track.codec != 'V_MPEG4/ISO/AVC' || old.length < 13) return false;
  if (old[3] != _said || pace <= 0) return false;
  if (_squares(track) > _maxPicture || !thinned && tooFast(track, pace)) {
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
