import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/playback/journal.dart';

void main() {
  test('gardé d’une ouverture à l’autre, sans grossir sans fin', () async {
    final dir = Directory.systemTemp.createTempSync('journal');
    addTearDown(() => dir.deleteSync(recursive: true));
    Future<File> file() async => File('${dir.path}/journal.json');
    final first = Journal(file: file);
    for (var i = 0; i < 310; i++) {
      first.add('Chaîne', 'n° $i');
    }
    await first.flush();
    final second = Journal(file: file);
    await second.flush();
    expect(second.entries.length, 300);
    expect(second.entries.last.message, 'n° 309');
  });

  test('cause d’un gel', () {
    String cause(double received, {int? code}) =>
        freezeCause(receivedMbps: received, streamMbps: 16, refusedCode: code);
    expect(cause(0.2), contains('coupure'));
    expect(cause(5), contains('débit trop faible'));
    expect(cause(18), contains('malgré'));
    expect(cause(0, code: 403), contains('403'));
  });
}
