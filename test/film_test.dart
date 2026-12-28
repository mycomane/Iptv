// Relais des fichiers, puis un vrai film dans le vrai libmpv, sans écran.
@Timeout(Duration(minutes: 3))
library;

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/playback/file_relay.dart';
import 'package:iptv/playback/film_player.dart';
import 'package:iptv/playback/playback_session.dart';
import 'package:media_kit/media_kit.dart';

import '../tool/fake_xtream_server.dart';

String? _missingTool() {
  try {
    Process.runSync('ffmpeg', ['-version']);
    MediaKit.ensureInitialized();
    return null;
  } on Object {
    return 'ffmpeg ou libmpv absent';
  }
}

Uri _film(FakeXtreamServer server) => Uri.parse(
  'http://127.0.0.1:${server.port}/movie/${FakeXtreamServer.username}'
  '/${FakeXtreamServer.password}/1.mkv',
);

Future<Uint8List> _read(Uri uri, {String? range}) async {
  final client = HttpClient();
  final request = await client.getUrl(uri);
  if (range != null) request.headers.set('range', range);
  final response = await request.close();
  final out = BytesBuilder();
  await response.forEach(out.add);
  client.close();
  return out.takeBytes();
}

Future<void> _seconds(int n) => Future<void>.delayed(Duration(seconds: n));

Future<void> _until(bool Function() done, int limit) async {
  for (var i = 0; i < limit * 5 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
}

void main() {
  final missing = _missingTool();

  test('relais : à l’octet près malgré une coupure', () async {
    final random = Random(1);
    final bytes = Uint8List.fromList(
      List.generate(3000000, (_) => random.nextInt(256)),
    );
    final server = await FakeXtreamServer.start()
      ..file = bytes
      ..fileRate = 600000;
    final relay = await FileRelay.start(_film(server));
    Future<void>.delayed(
      const Duration(seconds: 2),
      () => server.outage('close', 2),
    );
    expect(await _read(relay.uri), bytes);
    expect(relay.reconnections, greaterThan(0));
    expect(server.peakLive, 1);
    server.fileRate = 0;
    expect(
      await _read(relay.uri, range: 'bytes=2999000-'),
      bytes.sublist(2999000),
    );
    expect(
      await _read(relay.uri, range: 'bytes=100-199'),
      bytes.sublist(100, 200),
    );
    await relay.close();
    await server.stop();
  });

  group('film', () {
    late FakeXtreamServer server;
    setUp(() async {
      final dir = Directory.systemTemp.createTempSync('iptv');
      final file = File('${dir.path}/film.mkv');
      final subtitles = File('${dir.path}/film.srt')
        ..writeAsStringSync('1\n00:00:00,000 --> 00:01:50,000\nBonjour\n');
      final result = await Process.run('ffmpeg', [
        ...'-v error -f lavfi -i testsrc=size=320x180:rate=25'.split(' '),
        ...'-f lavfi -i sine=440 -i ${subtitles.path} -t 120'.split(' '),
        ...'-map 0 -map 1 -map 2 -disposition:s:0 default'.split(' '),
        ...'-c:v libx264 -preset ultrafast'.split(' '),
        ...'-g 50 -b:v 400k -c:a aac'.split(' '),
        file.path,
      ]);
      expect(result.exitCode, 0, reason: '${result.stderr}');
      server = await FakeXtreamServer.start()
        ..file = file.readAsBytesSync();
      dir.deleteSync(recursive: true);
    });
    tearDown(() => server.stop());

    test('reprend, saute, survit à une panne, puis finit', () async {
      var finished = 0;
      final player = FilmPlayer(
        output: VideoOutput.standard,
        showVideo: false,
        onFinished: () => finished++,
      );
      // À peine plus vite que la lecture : la réserve reste courte.
      server.fileRate = server.file!.length ~/ 120 * 3;
      await player.open(_film(server), const Duration(seconds: 40), 50 << 20);
      await _until(() => player.started, 20);
      await _seconds(2);
      expect(player.position.inSeconds, inInclusiveRange(39, 46));
      expect(player.duration.inSeconds, inInclusiveRange(118, 122));

      // Des sous-titres « par défaut » ne se montrent pas tout seuls.
      final mpv = player.session!.player;
      expect(mpv.state.tracks.subtitle, hasLength(3));
      expect(await (mpv.platform! as NativePlayer).getProperty('sid'), 'no');

      // Trois appuis rapprochés font un seul saut.
      final before = player.position.inSeconds;
      for (var i = 0; i < 3; i++) {
        player.seekBy(const Duration(seconds: 10));
      }
      expect(player.position.inSeconds, before + 30);
      await _seconds(4);
      expect(
        player.position.inSeconds,
        inInclusiveRange(before + 29, before + 36),
      );

      expect(player.session!.stats.reserve, greaterThan(4));
      server.outage('close', 3);
      await _seconds(7);
      expect(player.freezes, 0);
      expect(player.session!.waiting, isFalse);
      expect(server.peakLive, 1);

      player.seekTo(const Duration(hours: 9));
      expect(player.position.inSeconds, inInclusiveRange(113, 117));
      await _until(() => finished > 0, 20);
      expect(finished, 1);
      player.dispose();
      await _seconds(1);
      expect(server.openLive, 0);
    });

    test('petite fenêtre : le film reprend au même endroit', () async {
      final player = FilmPlayer(output: VideoOutput.standard, showVideo: false);
      server.fileRate = server.file!.length ~/ 120 * 6;
      await player.open(_film(server), const Duration(seconds: 20), 50 << 20);
      await _until(() => player.started, 20);
      await _seconds(4);
      final mpv = player.session!.player.platform! as NativePlayer;
      final at = double.parse(await mpv.getProperty('time-pos'));
      // Ce que fait VideoOutput.swift.
      await mpv.setProperty('vid', 'no');
      await mpv.setProperty('vid', '1');
      player.redrawn(at);
      await _seconds(12);
      expect(player.freezes, 0);
      expect(player.position.inSeconds, inInclusiveRange(at + 6, at + 13));
      player.dispose();
      await _seconds(1);
    });

    test('connexion trop lente : un seul long arrêt, puis ça repart', () async {
      final player = FilmPlayer(output: VideoOutput.standard, showVideo: false);
      final rate = server.file!.length ~/ 120;
      server.fileRate = rate * 3;
      await player.open(_film(server), Duration.zero, 50 << 20);
      await _until(() => player.started, 20);
      server.fileRate = rate ~/ 3;
      await _until(() => player.freezes > 0, 40);
      await _until(() => player.session!.tooSlow, 5);
      expect(player.session!.restartAt, 60);
      await _seconds(10);
      expect(player.session!.waiting, isTrue);
      // La connexion revient : on n'attend pas la grosse réserve pour rien.
      server.fileRate = rate * 6;
      await _until(() => !player.session!.waiting, 20);
      expect(player.session!.waiting, isFalse);
      expect(player.freezes, 1);
      player.dispose();
      await _seconds(1);
    });
  }, skip: missing);
}
