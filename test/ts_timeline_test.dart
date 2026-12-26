import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/playback/ts_timeline.dart';

const _wrap = 1 << 33;
const _second = 90000;

Uint8List _clock(int pcr) {
  final v = pcr % _wrap;
  return Uint8List(188)
    ..setAll(0, [0x47, 0x01, 0x00, 0x20, 183, 0x10])
    ..setAll(6, [
      v >> 25 & 0xFF,
      v >> 17 & 0xFF,
      v >> 9 & 0xFF,
      v >> 1 & 0xFF,
      (v & 1) << 7,
    ]);
}

List<int> _time(int mark, int value) {
  final v = value % _wrap;
  return [
    mark << 4 | v >> 29 & 0x0E | 1,
    v >> 22 & 0xFF,
    v >> 14 & 0xFE | 1,
    v >> 7 & 0xFF,
    v << 1 & 0xFE | 1,
  ];
}

Uint8List _image(int pts, int dts) => Uint8List(188)
  ..setAll(0, [0x47, 0x41, 0x00, 0x10, 0, 0, 1, 0xE0, 0, 0, 0x80, 0xC0, 10])
  ..setAll(13, _time(3, pts))
  ..setAll(18, _time(1, dts));

Uint8List _sound(int pts) => Uint8List(188)
  ..setAll(0, [0x47, 0x41, 0x01, 0x10, 0, 0, 1, 0xC0, 0, 0, 0x80, 0x80, 5])
  ..setAll(13, _time(2, pts));

int _readTime(Uint8List d, int i) =>
    (d[i] >> 1 & 7) << 30 |
    d[i + 1] << 22 |
    d[i + 2] >> 1 << 15 |
    d[i + 3] << 7 |
    d[i + 4] >> 1;

int _readClock(Uint8List d) =>
    d[6] << 25 | d[7] << 17 | d[8] << 9 | d[9] << 1 | d[10] >> 7;

void main() {
  late TsTimeline timeline;
  setUp(() => timeline = TsTimeline());

  int clock(int pcr) {
    final p = _clock(pcr);
    timeline.fix(p, 0);
    return _readClock(p);
  }

  (int, int) image(int pts, int dts) {
    final p = _image(pts, dts);
    timeline.fix(p, 0);
    return (_readTime(p, 13), _readTime(p, 18));
  }

  int sound(int pts) {
    final p = _sound(pts);
    timeline.fix(p, 0);
    return _readTime(p, 13);
  }

  test('un flux normal passe intact, même au retour à zéro des 33 bits', () {
    for (var i = 0; i < 100; i++) {
      final t = (_wrap - 2 * _second + i * 3600) % _wrap;
      expect(clock(t), t);
      final dts = (t + _second) % _wrap;
      final pts = (dts + 7200) % _wrap;
      expect(image(pts, dts), (pts, dts));
      expect(sound(dts), dts);
    }
  });

  test('saut en arrière de 45 min : image et son suivent sans trou', () {
    const start = 2760 * _second;
    var t = start;
    for (var i = 0; i < 50; i++, t += 3600) {
      clock(t);
      image(t + _second + 7200, t + _second);
      sound(t + _second ~/ 2);
    }
    // La boucle repart; un dernier son de l'ancienne horloge traîne derrière.
    final before = t - 3600;
    final joined = clock(0);
    expect(joined - before, 3600);
    expect(sound(t + _second ~/ 2), t + _second ~/ 2);
    expect(image(_second + 7200, _second), (
      joined + _second + 7200,
      joined + _second,
    ));
    expect(sound(_second ~/ 2), joined + _second ~/ 2);
    expect(clock(3600), joined + 3600);
  });

  test('l’image change d’heure avant l’horloge', () {
    for (var i = 0; i < 50; i++) {
      clock(500 * _second + i * 3600);
      image(501 * _second + i * 3600, 501 * _second + i * 3600);
      sound(501 * _second + i * 3600);
    }
    const last = 500 * _second + 49 * 3600;
    final (_, dts) = image(_second, _second);
    expect(dts, inInclusiveRange(last + _second, last + _second + 7200));
    expect(sound(last + _second + 1920), last + _second + 1920);
    final joined = clock(1800);
    expect(joined, inInclusiveRange(last, last + 7200));
    final (_, next) = image(_second + 3600, _second + 3600);
    expect(next - dts, 3600);
  });

  test('un trou de 14 s se referme', () {
    clock(0);
    expect(clock(3600), 3600);
    expect(clock(3600 + 14 * _second), 7200);
    expect(clock(7200 + 14 * _second), 10800);
  });
}
