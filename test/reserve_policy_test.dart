import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/playback/reserve_policy.dart';
import 'package:iptv/version.dart';

void main() {
  int restart(double received, double stream, {int mib = 300}) =>
      const FilePolicy().restartFor(
        receivedMbps: received,
        streamMbps: stream,
        maxBytes: mib << 20,
      );

  test('film : la réserve de reprise suit la connexion', () {
    expect(restart(30, 10), 10);
    expect(restart(3, 10), 60);
    // Peu de mémoire, vidéo lourde : la cible doit rester atteignable.
    expect(restart(3, 25, mib: 48), 10);
    expect(restart(3, 10, mib: 48), 24);
    // Débit de la vidéo encore inconnu.
    expect(restart(3, 0), 10);
  });

  test('la version affichée est celle du paquet', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('version: $appVersion+'));
  });
}
