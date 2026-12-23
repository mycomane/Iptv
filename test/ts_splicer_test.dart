import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/playback/ts_splicer.dart';

const _size = TsSplicer.packetSize;

/// Flux fictif : un PCR aux 5 paquets, 0,1 s entre deux PCR. L'octet 20 porte
/// le numéro du paquet.
Uint8List _stream(int from, int to, {int clockStart = 0}) {
  final out = BytesBuilder();
  for (var n = from; n < to; n++) {
    final p = Uint8List(_size)
      ..[0] = 0x47
      ..[3] = 0x10
      ..[20] = n;
    if (n % 5 == 0) {
      final pcr = (clockStart + n ~/ 5 * 9000) % (1 << 33);
      p[3] = 0x30;
      p[4] = 7;
      p[5] = 0x10;
      p[6] = pcr >> 25 & 0xFF;
      p[7] = pcr >> 17 & 0xFF;
      p[8] = pcr >> 9 & 0xFF;
      p[9] = pcr >> 1 & 0xFF;
      p[10] = (pcr & 1) << 7;
    }
    out.add(p);
  }
  return out.takeBytes();
}

List<int> _numbers(Uint8List bytes) => [
  for (var i = 0; i < bytes.length; i += _size) bytes[i + 20],
];

List<int> _range(int from, int to) => [for (var n = from; n < to; n++) n];

void main() {
  test('des morceaux de toute taille donnent des paquets entiers', () {
    final splicer = TsSplicer();
    final data = _stream(0, 40);
    final out = BytesBuilder();
    for (var i = 0; i < data.length; i += 77) {
      out.add(
        splicer.add(data.sublist(i, i + 77 < data.length ? i + 77 : null)),
      );
    }
    expect(out.takeBytes(), data);
  });

  test('rattrapage : ni trou ni doublon, même coupé entre deux PCR', () {
    final splicer = TsSplicer();
    expect(_numbers(splicer.add(_stream(0, 33))), _range(0, 33));
    splicer.reconnected();
    expect(_numbers(splicer.add(_stream(12, 60))), _range(33, 60));
  });

  test('rattrapage à cheval sur le retour à zéro de l’horloge', () {
    final splicer = TsSplicer();
    const start = (1 << 33) - 4 * 9000;
    splicer.add(_stream(0, 33, clockStart: start));
    splicer.reconnected();
    expect(
      _numbers(splicer.add(_stream(10, 60, clockStart: start))),
      _range(33, 60),
    );
  });

  test('vrai trou : on reprend au premier PCR reçu', () {
    final splicer = TsSplicer();
    splicer.add(_stream(0, 33));
    splicer.reconnected();
    expect(_numbers(splicer.add(_stream(48, 60))), _range(50, 60));
  });

  test('horloge repartie de zéro : le flux passe quand même', () {
    final splicer = TsSplicer();
    splicer.add(_stream(0, 33, clockStart: 3600 * 90000));
    splicer.reconnected();
    expect(_numbers(splicer.add(_stream(0, 20))), _range(0, 20));
  });

  test('deux reconnexions de suite dans le rattrapage', () {
    final splicer = TsSplicer();
    splicer.add(_stream(0, 33));
    splicer.reconnected();
    expect(splicer.add(_stream(10, 20)), isEmpty);
    splicer.reconnected();
    expect(_numbers(splicer.add(_stream(10, 60))), _range(33, 60));
  });
}
