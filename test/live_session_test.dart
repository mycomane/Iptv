// Fait jouer un faux direct par le vrai libmpv, sans écran, avec des coupures.
// Demande ffmpeg et libmpv sur la machine; sauté sinon.
@Timeout(Duration(minutes: 3))
library;

import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/playback/live_session.dart';
import 'package:iptv/playback/reserve_policy.dart';
import 'package:media_kit/media_kit.dart';

import '../tool/fake_xtream_server.dart';

const _bytesPerSecond = 50000;

String? _missingTool() {
  try {
    Process.runSync('ffmpeg', ['-version']);
    MediaKit.ensureInitialized();
    return null;
  } on Object {
    return 'ffmpeg ou libmpv absent';
  }
}

Future<FakeXtreamServer> _server({required int burst, int length = 240}) async {
  final dir = Directory.systemTemp.createTempSync('iptv');
  final file = File('${dir.path}/live.ts');
  final result = await Process.run('ffmpeg', [
    ...'-v error -f lavfi -i testsrc=size=320x180:rate=25'.split(' '),
    ...'-f lavfi -i sine=440 -t $length -c:v libx264 -preset ultrafast'.split(
      ' ',
    ),
    ...'-g 25 -b:v 200k -maxrate 200k -bufsize 200k'.split(' '),
    ...'-c:a aac -b:a 64k -muxrate 400k -f mpegts'.split(' '),
    file.path,
  ]);
  expect(result.exitCode, 0, reason: '${result.stderr}');
  final server =
      await FakeXtreamServer.start(
          ts: file.readAsBytesSync(),
          bytesPerSecond: _bytesPerSecond,
        )
        ..burstSeconds = burst;
  dir.deleteSync(recursive: true);
  return server;
}

Future<LiveSession> _play(FakeXtreamServer server) async {
  final session = LiveSession(
    source: Uri.parse(
      'http://127.0.0.1:${server.port}/live/${FakeXtreamServer.username}'
      '/${FakeXtreamServer.password}/101.ts',
    ),
    maxBytes: ReservePolicy.maxBytes(null),
    showVideo: false,
  );
  // Ni carte son ni écran ici, mais on décode quand même l'image.
  final mpv = session.player.platform! as NativePlayer;
  await mpv.setProperty('ao', 'null');
  await mpv.setProperty('vid', 'auto');
  await session.start();
  return session;
}

Future<void> _seconds(int n) => Future<void>.delayed(Duration(seconds: n));

void main() {
  final missing = _missingTool();

  for (final (mode, outage, burst) in [('close', 34, 42), ('stall', 14, 25)]) {
    test(
      'panne « $mode » de $outage s : aucun gel, une seule connexion',
      () async {
        final server = await _server(burst: burst);
        await _seconds(burst);
        final session = await _play(server);
        await _seconds(6);
        expect(session.waiting, isFalse);
        expect(session.stats.reserve, greaterThan(outage));
        server.burstSeconds = 10;
        server.outage(mode, outage);
        await _seconds(outage + 8);
        printOnFailure('réserve finale ${session.stats.reserve}');
        expect(session.reconnections, greaterThan(0));
        expect(session.freezes, 0);
        expect(session.waiting, isFalse);
        expect(session.stats.reserve, greaterThan(5));
        expect(server.peakLive, 1);
        session.dispose();
        await _seconds(1);
        expect(server.openLive, 0);
        await server.stop();
      },
      skip: missing,
    );
  }

  test('boucle : l’horloge repart à zéro sans vider la réserve', () async {
    final server = await _server(burst: 12, length: 30);
    await _seconds(12);
    final session = await _play(server);
    var lowest = double.infinity;
    var highest = 0.0;
    await _seconds(6);
    for (var i = 0; i < 50; i++) {
      await _seconds(1);
      lowest = min(lowest, session.stats.reserve);
      highest = max(highest, session.stats.reserve);
    }
    printOnFailure('réserve entre $lowest et $highest');
    expect(session.freezes, 0);
    expect(lowest, greaterThan(6));
    expect(highest, lessThan(20));
    session.dispose();
    await server.stop();
  }, skip: missing);

  test('rattrapage après 4 s de coupure : l’image ne recule pas', () async {
    final server = await _server(burst: 20);
    await _seconds(20);
    final session = await _play(server);
    await _seconds(5);
    final before = session.stats.reserve;
    final position = session.player.state.position;
    server.outage('close', 4);
    await _seconds(8);
    expect(session.reconnections, greaterThan(0));
    expect(session.freezes, 0);
    expect(session.stats.reserve, closeTo(before, 1.5));
    final played = session.player.state.position - position;
    expect(played.inMilliseconds, inInclusiveRange(6500, 9000));
    session.dispose();
    await server.stop();
  }, skip: missing);

  test(
    'la réserve grossit toute seule sur un direct à vitesse réelle',
    () async {
      final server = await _server(burst: 0);
      final session = await _play(server);
      await _seconds(12);
      expect(session.waiting, isFalse);
      final before = session.stats.reserve;
      await _seconds(30);
      expect(session.stats.speed, 0.95);
      expect(session.stats.size, '320 × 180');
      expect(session.stats.streamMbps, greaterThan(0));
      expect(session.stats.reserve - before, inInclusiveRange(1.0, 2.2));
      expect(session.freezes, 0);
      session.dispose();
      await server.stop();
    },
    skip: missing,
  );
}
