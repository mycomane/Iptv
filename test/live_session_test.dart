// Fait jouer un faux direct par le vrai libmpv, sans écran, avec des coupures.
// Demande ffmpeg et libmpv sur la machine; sauté sinon.
@Timeout(Duration(minutes: 3))
library;

import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/playback/live_player.dart';
import 'package:iptv/playback/live_relay.dart';
import 'package:iptv/playback/playback_session.dart';
import 'package:iptv/playback/quality_policy.dart';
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

Future<PlaybackSession> _play(FakeXtreamServer server) async {
  final session = PlaybackSession(
    openRelay: () => LiveRelay.start(_channel(server, 101)),
    maxBytes: ReservePolicy.maxBytes(null),
    showVideo: false,
  );
  await session.start();
  return session;
}

Uri _channel(FakeXtreamServer server, int id) => Uri.parse(
  'http://127.0.0.1:${server.port}/live/${FakeXtreamServer.username}'
  '/${FakeXtreamServer.password}/$id.ts',
);

/// Ouvre la chaîne 101 (« 4K »), qui a une version 102 (« HD »).
Future<LivePlayer> _playVersions(
  FakeXtreamServer server,
  QualityPolicy quality,
) async {
  final player = LivePlayer(
    source: _channel(server, 101),
    output: VideoOutput.standard,
    showVideo: false,
    quality: quality,
  );
  await player.open(ReservePolicy.maxBytes(null));
  player.setVersions([_channel(server, 101), _channel(server, 102)], 0);
  return player;
}

/// Attend [done], au plus [limit] secondes. Rend le temps passé.
Future<int> _until(bool Function() done, int limit) async {
  var waited = 0;
  while (!done() && waited < limit) {
    await _seconds(1);
    waited++;
  }
  return waited;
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

  test('bascule : 4K trop lourde, puis retour, sans gel', () async {
    final server = await _server(burst: 18);
    await _seconds(18);
    final player = await _playVersions(
      server,
      QualityPolicy(firstRetry: 5, comfortable: 8),
    );
    await _seconds(3);
    server.throughput[101] = 0.3;
    await _until(() => player.current == 1, 60);
    expect(player.current, 1);
    expect(player.freezes, 0);
    server.throughput.clear();
    await _until(() => player.current == 0, 60);
    await _seconds(8);
    expect(player.current, 0);
    expect(player.switches, 2);
    expect(player.freezes, 0);
    expect(player.session!.waiting, isFalse);
    expect(server.peakLive, 1);
    player.dispose();
    await _seconds(1);
    expect(server.openLive, 0);
    await server.stop();
  }, skip: missing);

  test('remontée ratée : la HD continue, sans gel', () async {
    final server = await _server(burst: 25);
    await _seconds(25);
    final player = await _playVersions(
      server,
      QualityPolicy(firstRetry: 5, comfortable: 8),
    );
    await _seconds(3);
    server.throughput[101] = 0.3;
    await _until(() => player.current == 1, 60);
    server.requests.clear();
    // La remontée est tentée, jugée trop lente, puis on revient à la HD.
    await _until(() => server.requests.length >= 2, 60);
    await _seconds(12);
    expect(server.requests.first, endsWith('/101.ts'));
    expect(server.requests.last, endsWith('/102.ts'));
    expect(player.current, 1);
    expect(player.switches, 1);
    expect(player.freezes, 0);
    expect(server.peakLive, 1);
    player.dispose();
    await server.stop();
  }, skip: missing);

  test(
    'petite fenêtre : l’image garde sa réserve, sans rouvrir la chaîne',
    () async {
      final server = await _server(burst: 20, length: 90);
      await _seconds(20);
      final session = PlaybackSession(
        openRelay: () => LiveRelay.start(_channel(server, 101), replays: true),
        maxBytes: ReservePolicy.maxBytes(null),
        showVideo: false,
      );
      await session.start();
      await Future<void>.delayed(const Duration(seconds: 8));
      final mpv = session.player.platform! as NativePlayer;
      Future<double> position() async =>
          double.tryParse(await mpv.getProperty('time-pos')) ?? 0;
      expect(session.started, isTrue);
      // Aller, puis retour en grand.
      for (var i = 0; i < 2; i++) {
        final before = session.stats.reserve;
        expect(before, greaterThan(10));
        // Ce que fait VideoOutput.swift.
        final at = await position();
        await mpv.setProperty('vid', 'no');
        await mpv.setProperty('vid', '1');
        final clock = Stopwatch()..start();
        await session.redrawn(at);
        while (await position() <= 0 && clock.elapsed.inSeconds < 10) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        expect(clock.elapsedMilliseconds, lessThan(1500));
        await Future<void>.delayed(const Duration(seconds: 6));
        expect(session.waiting, isFalse);
        expect(session.stats.reserve, closeTo(before, 3));
        expect(await position(), greaterThan(4));
        expect(
          double.parse(await mpv.getProperty('estimated-vf-fps')),
          closeTo(25, 1),
        );
      }
      expect(session.freezes, 0);
      expect(session.reconnections, 0);
      expect(server.peakLive, 1);
      expect(server.requests.where((r) => r.contains('/live/')), hasLength(1));
      session.dispose();
      await server.stop();
    },
    skip: _missingTool(),
  );

  test('version refusée : on garde celle qui joue', () async {
    final server = await _server(burst: 12);
    await _seconds(12);
    server.dead.add(102);
    final player = await _playVersions(server, QualityPolicy());
    await _seconds(3);
    server.throughput[101] = 0.3;
    await _until(() => server.requests.last.endsWith('/102.ts'), 40);
    server.throughput.clear();
    server.burstSeconds = 10;
    await _until(() => server.requests.last.endsWith('/101.ts'), 40);
    await _seconds(5);
    expect(player.current, 0);
    expect(player.switches, 0);
    expect(player.session!.waiting, isFalse);
    player.dispose();
    await server.stop();
  }, skip: missing);
}
