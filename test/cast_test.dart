// De la chaîne jusqu'à la télé : découpage vérifié par ffmpeg, puis un faux
// Chromecast qui parle le vrai protocole.
@Timeout(Duration(minutes: 2))
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/cast/cast_server.dart';
import 'package:iptv/cast/cast_target.dart';
import 'package:iptv/cast/caster.dart';
import 'package:iptv/cast/film_caster.dart';
import 'package:iptv/cast/film_feed.dart';
import 'package:iptv/cast/google_cast.dart';
import 'package:iptv/cast/h264.dart';
import 'package:iptv/cast/mkv.dart';
import 'package:iptv/cast/sound_mixer.dart';
import 'package:iptv/playback/file_relay.dart';
import 'package:iptv/cast/ts_segmenter.dart';

import '../tool/fake_xtream_server.dart';

Future<Uint8List> _ts(String codec, [String more = '']) async {
  final dir = Directory.systemTemp.createTempSync('cast');
  final file = '${dir.path}/a.ts';
  final result = await Process.run('ffmpeg', [
    ...'-v error -f lavfi -i testsrc=size=320x180:rate=25'.split(' '),
    ...'-f lavfi -i sine=440 -t 40 -c:v $codec -g 50 -c:a aac'.split(' '),
    ...more.split(' ').where((s) => s.isNotEmpty),
    file,
  ]);
  expect(result.exitCode, 0, reason: '${result.stderr}');
  final bytes = File(file).readAsBytesSync();
  dir.deleteSync(recursive: true);
  return bytes;
}

Future<String> _probe(String input, List<String> args) async {
  final result = await Process.run('ffprobe', [
    ...'-v error -of csv=p=0'.split(' '),
    ...args,
    input,
  ]);
  expect(result.stderr, isEmpty);
  return result.stdout as String;
}

void main() {
  final hasFfmpeg = Process.runSync('which', ['ffmpeg']).exitCode == 0;

  test(
    'morceaux : chacun commence sur une image complète, rien de perdu',
    () async {
      // Avec et sans la marque « image complète » dans les paquets.
      final marked = await _ts('libx264 -preset ultrafast');
      final bare = Uint8List.fromList(marked);
      for (var i = 0; i < bare.length; i += 188) {
        if (bare[i + 3] & 0x20 != 0 && bare[i + 4] > 0) bare[i + 5] &= 0xBF;
      }
      for (final ts in [marked, bare]) {
        final segmenter = TsSegmenter();
        final segments = <TsSegment>[];
        for (var i = 0; i < ts.length; i += 1000) {
          segments.addAll(
            segmenter.add(
              ts.sublist(i, i + 1000 > ts.length ? ts.length : i + 1000),
            ),
          );
        }
        expect(segmenter.video, TsVideo.h264);
        expect(segments, hasLength(9));
        final dir = Directory.systemTemp.createTempSync('cast');
        var frames = 0;
        for (final (i, s) in segments.indexed) {
          expect(s.seconds, closeTo(4, 0.05));
          final file = File('${dir.path}/$i.ts')..writeAsBytesSync(s.bytes);
          final types = await _probe(file.path, [
            ...'-select_streams v -show_entries frame=pict_type'.split(' '),
          ]);
          final list = types.trim().split('\n');
          expect(list.first, startsWith('I'));
          frames += list.length;
        }
        expect(frames, 9 * 100);
        dir.deleteSync(recursive: true);
      }
    },
    skip: !hasFfmpeg,
  );

  test(
    'GOP ouverts : départ propre, sur une image neuve si possible',
    () async {
      final open = await _ts(
        'libx264 -preset veryfast -bf 2',
        '-x264-params open-gop=1:scenecut=0:repeat-headers=1',
      );
      // Le flux est pris en route : son image neuve du début est passée.
      final late = Uint8List.sublistView(open, open.length ~/ 188 ~/ 20 * 188);
      final segmenter = TsSegmenter(patience: 10);
      final segments = segmenter.add(late);
      expect(segmenter.fresh, isFalse);
      expect(segments.length, inInclusiveRange(5, 7));
      final dir = Directory.systemTemp.createTempSync('cast');
      final file = File('${dir.path}/a.ts')
        ..writeAsBytesSync([for (final s in segments) ...s.bytes]);
      // Rien ne s'affiche avant la première image complète, et aucun trou.
      final times =
          (await _probe(file.path, [
                ...'-select_streams v -show_entries packet=pts_time'.split(' '),
              ]))
              .trim()
              .split('\n')
              .map((l) => double.parse(l.split(',').first))
              .toList();
      expect(times.first, times.reduce((a, b) => a < b ? a : b));
      final counts = <int>[];
      final bytes = file.readAsBytesSync();
      final pid = (bytes[188 * 2 + 1] & 0x1F) << 8 | bytes[188 * 2 + 2];
      for (var i = 0; i < bytes.length; i += 188) {
        if (((bytes[i + 1] & 0x1F) << 8 | bytes[i + 2]) != pid) continue;
        if (bytes[i + 3] & 0x10 != 0) counts.add(bytes[i + 3] & 0x0F);
      }
      for (var i = 1; i < counts.length; i++) {
        expect(counts[i], (counts[i - 1] + 1) % 16);
      }
      dir.deleteSync(recursive: true);

      // Une vraie image neuve arrive un peu plus tard : on part d'elle.
      final again = TsSegmenter(patience: 10)
        ..add(
          Uint8List.fromList([
            ...late.take(late.length ~/ 188 ~/ 9 * 188),
            ...open,
          ]),
        );
      expect(again.fresh, isTrue);
    },
    skip: !hasFfmpeg,
  );

  test('l’iPhone sert la chaîne en HLS, lisible par un vrai lecteur', () async {
    final ts = await _ts('libx264 -preset ultrafast');
    final source = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    source.listen((r) async {
      r.response.add(ts);
      await r.response.flush();
      // Un direct ne finit pas.
    });
    final server = await CastServer.start(
      Uri.parse('http://127.0.0.1:${source.port}/'),
      '127.0.0.1',
    );
    expect(await server.ready, TsVideo.h264);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final client = HttpClient();
    final response = await (await client.getUrl(server.uri)).close();
    expect(response.headers.value('access-control-allow-origin'), '*');
    final playlist = await utf8.decodeStream(response);
    // Une télé relit la liste au rythme annoncé : il doit être juste.
    expect(playlist, contains('#EXT-X-TARGETDURATION:5'));
    expect(playlist, contains('#EXT-X-MEDIA-SEQUENCE:0'));
    expect('.ts'.allMatches(playlist), hasLength(6));
    // Le lecteur de Google part ainsi sur une image propre.
    expect(playlist, contains('#EXT-X-START:TIME-OFFSET=0.1'));
    expect(playlist, contains('#EXT-X-PLAYLIST-TYPE:EVENT'));
    final wrong = await (await client.getUrl(
      server.uri.replace(path: '/autre/live.m3u8'),
    )).close();
    expect(wrong.statusCode, 404);
    final decoded = await Process.run('ffmpeg', [
      ...'-v error -i ${server.uri} -t 8 -f null -'.split(' '),
    ]);
    expect(decoded.exitCode, 0);
    expect(decoded.stderr, isEmpty);
    // Le fournisseur est muet depuis le début : la suite sort de la réserve, au
    // rythme de la lecture, et attend pendant une pause.
    Future<int> listed() async {
      final r = await (await client.getUrl(server.uri)).close();
      return '.ts'.allMatches(await utf8.decodeStream(r)).length;
    }

    final before = await listed();
    server.held = true;
    await Future<void>.delayed(const Duration(milliseconds: 4500));
    expect(await listed(), before);
    server.held = false;
    await Future<void>.delayed(const Duration(milliseconds: 4500));
    expect(await listed(), before + 1);
    client.close(force: true);
    await server.close();
    await source.close(force: true);
  }, skip: !hasFfmpeg);

  test('une image HEVC est reconnue tout de suite', () async {
    final ts = await _ts('libx265 -preset ultrafast -x265-params log-level=0');
    final segmenter = TsSegmenter()..add(ts.sublist(0, 188 * 20));
    expect(segmenter.video, TsVideo.hevc);
  }, skip: !hasFfmpeg);

  test('Chromecast : lance, charge, pause, arrêt', () async {
    final tv = await _FakeChromecast.start();
    final states = <CastState>[];
    final cast = GoogleCast('127.0.0.1', port: tv.port, name: 'Salon')
      ..onState = states.add;
    final uri = Uri.parse('http://192.168.0.9:1234/x/live.m3u8');
    await cast.load(uri, 'Chaîne été');
    await tv.until(() => states.contains(CastState.playing));
    expect(tv.loaded!['contentId'], '$uri');
    expect((tv.loaded!['metadata'] as Map)['title'], 'Chaîne été');
    cast.pause();
    await tv.until(() => states.last == CastState.paused);
    cast.play();
    await tv.until(() => states.last == CastState.playing);
    await cast.stop();
    await tv.until(() => tv.log.last == 'STOP');
    expect(tv.log, [
      'CONNECT',
      'LAUNCH',
      'CONNECT',
      'LOAD',
      'PAUSE',
      'PLAY',
      'STOP',
    ]);
    await tv.close();
  });

  test('morceaux : aucun son coupé en deux', () async {
    final ts = await _ts('libx264 -preset ultrafast');
    final whole = TsSegmenter(wholeSounds: true);
    final plain = TsSegmenter();
    final parts = whole.add(ts);
    // Le son de chaque morceau commence par un début, et rien ne se perd.
    int sound(Uint8List bytes) {
      var n = 0;
      for (var i = 0; i < bytes.length; i += 188) {
        if ((bytes[i + 1] & 0x1F) << 8 | bytes[i + 2] != 0x101) continue;
        if (n++ == 0) expect(bytes[i + 1] & 0x40, isNot(0));
      }
      return n;
    }

    final total = parts.fold(0, (sum, s) => sum + sound(s.bytes));
    expect(total + sound(whole.pending), greaterThan(500));
    expect(parts.length, greaterThan(8));
    expect(
      [for (final s in parts) s.seconds],
      [for (final s in plain.add(ts).take(parts.length)) s.seconds],
    );
  }, skip: !hasFfmpeg);

  test('Chromecast : une fausse fin relance la télé au même endroit', () async {
    final tv = await _FakeChromecast.start();
    final states = <CastState>[];
    final cast = GoogleCast('127.0.0.1', port: tv.port, name: 'Salon')
      ..onState = states.add;
    await cast.load(Uri.parse('http://192.168.0.9/x/live.m3u8'), 'a');
    await tv.until(() => states.lastOrNull == CastState.playing);
    tv.finish(24);
    await tv.until(() => tv.log.where((t) => t == 'LOAD').length == 2);
    await tv.until(() => states.last == CastState.playing);
    expect(tv.from, closeTo(24, 1));
    expect(tv.loaded!['contentId'], endsWith('/direct.m3u8'));
    expect(states, isNot(contains(CastState.ended)));
    expect(cast.detail, contains('FINISHED'));
    await cast.stop();
    await tv.close();
  });

  for (final (name, codecs) in [
    ('MP4', '-c:v libx264 -preset ultrafast -bf 2 -c:a aac -f mp4'),
    ('H.264 et AAC', '-c:v libx264 -preset ultrafast -bf 2 -c:a aac'),
    (
      'HEVC et AC-3',
      '-c:v libx265 -preset ultrafast -x265-params log-level=0 -c:a ac3',
    ),
    ('E-AC-3', '-c:v libx264 -preset ultrafast -c:a eac3'),
    (
      'HEVC aux images qui débordent',
      '-pix_fmt yuv420p10le -c:v libx265 -preset superfast -x265-params '
          'log-level=0:open-gop=1:keyint=120:min-keyint=24:bframes=4:'
          'colorprim=bt2020:transfer=smpte2084:colormatrix=bt2020nc -c:a aac',
    ),
  ]) {
    test('un film $name arrive entier, avec une seule connexion', () async {
      final film = await _mkv(codecs);
      final server = await FakeXtreamServer.start()
        ..file = film.readAsBytesSync();
      final relay = await FileRelay.start(_film(server));
      final feed = await FilmFeed.start(relay.uri, '127.0.0.1');
      expect(feed.duration, closeTo(40, 0.1));
      final all = await _run('ffmpeg', '-v warning -i ${feed.uri} -f null -');
      expect(all.stderr, isEmpty);
      Future<List<double>> times(String input, String type) async => [
        for (final line in (await _run(
          'ffprobe',
          '-v error -select_streams $type:0 '
              '-show_entries packet=pts_time -of csv=p=0 $input',
        )).stdout.toString().split('\n'))
          ?double.tryParse(line.split(',').first),
      ]..sort();
      for (final type in ['v', 'a']) {
        final got = await times('${feed.uri}', type);
        final wanted = (await times(
          film.path,
          type,
        )).where((t) => t > -0.001).toList();
        expect(got.length, wanted.length);
        for (var i = 1; i < got.length; i++) {
          final (a, b) = (got[i] - got[0], wanted[i] - wanted[0]);
          expect(a, closeTo(b, 0.002));
        }
      }
      final master = String.fromCharCodes(await _bytes(feed.uri));
      expect(master.contains('FRAME-RATE=23.976'), name != 'MP4');
      expect(master.contains('VIDEO-RANGE=PQ'), name.contains('débordent'));
      // Chaque morceau commence où finit celui d'avant.
      final starts = <int>[], ends = <int>[];
      for (var i = 0; i < feed.count; i++) {
        final (start, end) = _span(await _bytes(feed.uri.resolve('$i.m4s')));
        starts.add(start);
        ends.add(end);
      }
      for (var i = 1; i < starts.length; i++) {
        expect(starts[i], ends[i - 1]);
      }
      expect(server.peakLive, 1);
      expect(feed.opened, lessThan(16));
      await feed.close();
      await relay.close();
      await server.stop();
      film.deleteSync();
    }, skip: !hasFfmpeg);
  }

  test('un film dont le son AAC est en 5.1 prend la piste stéréo', () async {
    final film = await _mkv(
      '-map 0 -map 1 -map 1 -c:v libx264 -preset ultrafast -c:a aac '
      '-ac:a:0 6 -ac:a:1 2',
    );
    final server = await FakeXtreamServer.start()
      ..file = film.readAsBytesSync();
    final relay = await FileRelay.start(_film(server));
    final feed = await FilmFeed.start(relay.uri, '127.0.0.1');
    expect(feed.format, endsWith('2 ch'));
    await feed.close();
    await relay.close();
    await server.stop();
    film.deleteSync();
  }, skip: !hasFfmpeg);

  for (final (name, codecs) in [
    ('AAC', '-c:v libx264 -preset ultrafast -bf 3 -c:a aac'),
    ('AC-3', '-c:v libx264 -preset ultrafast -bf 3 -c:a ac3'),
    ('MP4', '-c:v libx264 -preset ultrafast -bf 3 -c:a aac -f mp4'),
  ]) {
    test('un film $name se remballe comme une chaîne en direct', () async {
      final film = await _mkv(codecs);
      final server = await FakeXtreamServer.start()
        ..file = film.readAsBytesSync();
      final relay = await FileRelay.start(_film(server));
      final feed = await FilmFeed.start(relay.uri, '127.0.0.1');
      expect(feed.canChange, isTrue);
      await _bytes(feed.uri.resolve('0.m4s'));
      feed.change();
      expect(feed.canChange, isFalse);
      final all = await _run(
        'ffmpeg',
        '-v warning -xerror -i ${feed.uri} -f null -',
      );
      expect(all.stderr, isEmpty);
      Future<List<String>> pictures(String input, String map) async =>
          '${(await _run('ffmpeg', '-v error -i $input -map 0:$map '
                  '-fps_mode passthrough -f framemd5 -')).stdout}'
              .split('\n')
              .where((l) => l.startsWith('0,'))
              .map((l) => l.split(',').last.trim())
              .toList();
      // Chaque image arrive intacte.
      expect(
        await pictures('${feed.uri}', 'v'),
        await pictures(film.path, 'v'),
      );
      // Le compte des paquets se suit, même d'un morceau à l'autre.
      final counts = <int, int>{};
      final times = <double>[];
      for (var i = 0; i < feed.count; i++) {
        final bytes = await _bytes(feed.uri.resolve('$i.ts'));
        expect(bytes.length % 188, 0);
        for (var at = 0; at < bytes.length; at += 188) {
          expect(bytes[at], 0x47);
          final pid = (bytes[at + 1] & 0x1F) << 8 | bytes[at + 2];
          final count = bytes[at + 3] & 15;
          expect(count, ((counts[pid] ?? 15) + 1) & 15);
          counts[pid] = count;
        }
      }
      expect(counts.keys, hasLength(4));
      // Le son et l'image restent ensemble.
      for (final type in ['v', 'a']) {
        final first = await _run(
          'ffprobe',
          '-v error -select_streams $type:0 -show_entries '
              'packet=pts_time -of csv=p=0 ${feed.uri}',
        );
        final all = [
          for (final l in '${first.stdout}'.split('\n'))
            ?double.tryParse(l.split(',').first),
        ]..sort();
        times.add(all.first);
      }
      expect(times[0], closeTo(times[1], 0.05));
      await feed.close();
      await relay.close();
      await server.stop();
      film.deleteSync();
    }, skip: !hasFfmpeg);
  }

  test('un vieux Chromecast reçoit le vrai niveau d’un film HD', () async {
    for (final (rate, level) in [('24000/1001', 41), ('50', 42)]) {
      final film = File(
        '${Directory.systemTemp.createTempSync('film').path}/f.mkv',
      );
      final made = await _run(
        'ffmpeg',
        '-v error -y -f lavfi -i testsrc=size=1920x1080:rate=$rate -f lavfi '
            '-i sine -t 14 -g 48 -c:v libx264 -preset ultrafast '
            '-x264-params level=4.2 -pix_fmt yuv420p '
            '-c:a aac ${film.path}',
      );
      expect(made.exitCode, 0, reason: '${made.stderr}');
      final server = await FakeXtreamServer.start()
        ..file = film.readAsBytesSync();
      final relay = await FileRelay.start(_film(server));
      final feed = await FilmFeed.start(relay.uri, '127.0.0.1');
      expect(
        feed.format,
        contains(level == 41 ? '24 i/s avc1.42c029' : '50 i/s avc1.42c02a'),
      );
      for (var pass = 0; pass < 2; pass++) {
        final seen = await _run(
          'ffprobe',
          '-v error -select_streams v -show_entries stream=level '
              '-of csv=p=0 ${feed.uri}',
        );
        expect('${seen.stdout}'.trim().split('\n').first, startsWith('$level'));
        final all = await _run(
          'ffmpeg',
          '-v warning -xerror -i ${feed.uri} -f null -',
        );
        expect(all.stderr, isEmpty);
        if (pass == 0) feed.change();
      }
      await feed.close();
      await relay.close();
      await server.stop();
      film.deleteSync();
    }
  }, skip: !hasFfmpeg);

  for (final (name, options) in [
    ('pyramide', 'bframes=3:b-adapt=0:b-pyramid=normal'),
    ('simple', 'bframes=3:b-adapt=0:b-pyramid=none'),
    ('variable', 'bframes=3:b-adapt=1:open-gop=1'),
  ]) {
    test('50 images par seconde ramenées vers 25, $name', () async {
      final film = File(
        '${Directory.systemTemp.createTempSync('film').path}/f.mkv',
      );
      final made = await _run(
        'ffmpeg',
        '-v error -y -f lavfi -i testsrc2=size=1920x1080:rate=50 -f lavfi '
            '-i sine -t 14 -g 96 -c:v libx264 -preset ultrafast -pix_fmt yuv420p '
            '-x264-params level=4.2:scenecut=0:$options -c:a aac ${film.path}',
      );
      expect(made.exitCode, 0, reason: '${made.stderr}');
      final server = await FakeXtreamServer.start()
        ..file = film.readAsBytesSync();
      final relay = await FileRelay.start(_film(server));
      final feed = await FilmFeed.start(relay.uri, '127.0.0.1', simple: true);
      expect(feed.format, contains('50 > 30 i/s avc1.'));
      expect(feed.format, contains('29 mp4a'));
      for (var pass = 0; pass < 2; pass++) {
        final all = await _run(
          'ffmpeg',
          '-v warning -xerror -i ${feed.uri} -fps_mode passthrough '
              '-enc_time_base 1:90000 -f null -',
        );
        expect(all.stderr, isEmpty);
        final seen = await _run(
          'ffprobe',
          '-v error -select_streams v:0 -show_entries packet=pts_time '
              '-of csv=p=0 ${feed.uri}',
        );
        final times = [
          for (final l in '${seen.stdout}'.split('\n'))
            ?double.tryParse(l.split(',').first),
        ]..sort();
        expect(times.length / 14, inInclusiveRange(24, 34));
        for (var i = 1; i < times.length; i++) {
          expect(times[i] - times[i - 1], inInclusiveRange(0.015, 0.065));
        }
        if (pass == 0) feed.change();
      }
      await feed.close();
      await relay.close();
      await server.stop();
      film.deleteSync();
    }, skip: !hasFfmpeg);
  }

  test('les réglages répétés dans une image sont corrigés aussi', () {
    final track = MkvTrack()
      ..codec = 'V_MPEG4/ISO/AVC'
      ..private = Uint8List.fromList([
        1,
        100,
        0,
        41,
        0xFF,
        ...List.filled(9, 0),
      ]);
    final data = Uint8List.fromList([
      0, 0, 0, 2, 9, 0xF0, //
      0, 0, 0, 5, 0x67, 100, 0, 42, 1, //
      0, 0, 0, 5, 0x65, 100, 0, 42, 1,
    ]);
    final eased = easePicture(track, data);
    expect(eased[13], 41);
    expect(eased.sublist(15), data.sublist(15));
    expect(data[13], 42);
  });

  test('un film repris au milieu y est prêt avant la télé', () async {
    final film = await _mkv('-c:v libx264 -preset ultrafast -c:a aac');
    final server = await FakeXtreamServer.start()
      ..file = film.readAsBytesSync();
    final relay = await FileRelay.start(_film(server));
    final feed = await FilmFeed.start(relay.uri, '127.0.0.1', from: 25)
      ..patient = true;
    await feed.ready(seconds: 8);
    expect(feed.taken, 0);
    expect(feed.reserve, inInclusiveRange(8, 18));
    // Rien n'a été lu du début, sauf l'en-tête du film.
    final before = feed.opened;
    final late = await _bytes(feed.uri.resolve('4.m4s'));
    expect(feed.opened, before);
    expect(_span(late).$1 / 90000, closeTo(24, 1.5));
    await feed.close();
    await relay.close();
    await server.stop();
    film.deleteSync();
  }, skip: !hasFfmpeg);

  test('la télé patiente quand le morceau tarde', () async {
    for (final ts in [false, true]) {
      final film = await _mkv('-c:v libx264 -preset ultrafast -c:a aac');
      final server = await FakeXtreamServer.start()
        ..file = film.readAsBytesSync();
      // Un fournisseur qui se tait cinq secondes au milieu du film.
      final slow = await _SlowRelay.start(_film(server));
      final feed = await FilmFeed.start(slow.uri, '127.0.0.1')
        ..patient = true;
      if (ts) feed.change();
      await feed.ready(seconds: 1);
      final clock = Stopwatch()..start();
      final client = HttpClient();
      final response = await (await client.getUrl(
        feed.uri.resolve(ts ? '5.ts' : '5.m4s'),
      )).close();
      expect(clock.elapsed, lessThan(const Duration(seconds: 3)));
      final out = BytesBuilder();
      var quiet = Duration.zero;
      var last = clock.elapsed;
      await for (final chunk in response) {
        out.add(chunk);
        if (clock.elapsed - last > quiet) quiet = clock.elapsed - last;
        last = clock.elapsed;
      }
      client.close();
      expect(clock.elapsed, greaterThan(const Duration(seconds: 4)));
      expect(quiet, lessThan(const Duration(seconds: 3)));
      final bytes = out.takeBytes();
      final file = File('${film.path}.part')
        ..writeAsBytesSync([
          if (!ts) ...await _bytes(feed.uri.resolve('debut.mp4')),
          ...bytes,
        ]);
      final all = await _run(
        'ffmpeg',
        '-v warning -xerror -i ${file.path} -f null -',
      );
      expect(all.stderr, isEmpty);
      await feed.close();
      await slow.close();
      await server.stop();
      film.deleteSync();
    }
  }, skip: !hasFfmpeg);

  test('un vieux Chromecast ne lit pas le HEVC, et on le dit', () {
    final old = GoogleCast('h', name: 'a', model: 'Chromecast');
    final tv = GoogleCast('h', name: 'b', model: 'BRAVIA 4K');
    expect(old.refuses('3840x2160 SDR hvc1.2.4.L150.90'), isTrue);
    expect(old.refuses('1920x1080 ? avc1.640029'), isFalse);
    expect(tv.refuses('3840x2160 SDR hvc1.2.4.L150.90'), isFalse);
  });

  test('un film HEVC : sans annonce d’abord, puis avec', () async {
    final film = await _mkv(
      '-pix_fmt yuv420p10le -c:v libx265 -preset ultrafast -x265-params '
      'log-level=0:colorprim=bt2020:transfer=smpte2084:colormatrix=bt2020nc '
      '-c:a aac',
    );
    final server = await FakeXtreamServer.start()
      ..file = film.readAsBytesSync();
    Future<String> list(Map<String, dynamic> media) async => utf8.decode(
      await _bytes(Uri.parse(media['contentId'] as String)),
    );
    for (final (refusals, end, told) in [
      (0, '/film-sobre.m3u8', isFalse),
      (1, '/film.m3u8', isTrue),
    ]) {
      final tv = await _FakeChromecast.start()
        ..refusals = refusals;
      final caster = FilmCaster(host: () async => '127.0.0.1');
      await caster.start(
        GoogleCast(
          '127.0.0.1',
          port: tv.port,
          name: 'HEVC $refusals',
          model: 'BRAVIA 4K',
        ),
        _film(server),
        'Film',
        from: Duration.zero,
        length: Duration.zero,
      );
      await tv.until(() => caster.state == CastState.playing);
      expect(caster.error, isNull);
      expect(tv.loaded!['contentId'], endsWith(end));
      expect((await list(tv.loaded!)).contains('VIDEO-RANGE=PQ'), told);
      await caster.stop();
      await tv.close();
    }
    await server.stop();
    film.deleteSync();
  }, skip: !hasFfmpeg);

  test('un Chromecast qui refuse le Dolby reçoit un son converti', () async {
    final film = await _mkv('-c:v libx264 -preset ultrafast -c:a eac3 -ac 6');
    final server = await FakeXtreamServer.start()
      ..file = film.readAsBytesSync();
    for (final (model, loads) in [('BRAVIA', 2), ('Chromecast', 1)]) {
      final tv = await _FakeChromecast.start()
        ..refusals = loads - 1;
      final mixer = _FakeMixer();
      final caster = FilmCaster(host: () async => '127.0.0.1', mixer: mixer);
      await caster.start(
        GoogleCast(
          '127.0.0.1',
          port: tv.port,
          name: 'Dolby $model',
          model: model,
        ),
        _film(server),
        'Film',
        from: const Duration(seconds: 12),
        length: Duration.zero,
      );
      await tv.until(() => caster.state == CastState.playing);
      expect(caster.error, isNull);
      expect(mixer.opened, greaterThan(0));
      expect(tv.from, 12);
      expect(tv.loaded!['contentId'], endsWith('/film.m3u8'));
      expect(tv.log.where((t) => t == 'LOAD'), hasLength(loads));
      await caster.stop();
      await tv.close();
    }
    await server.stop();
    film.deleteSync();
  }, skip: !hasFfmpeg);

  test('un Chromecast qui refuse le film le reçoit autrement', () async {
    final film = await _mkv('-c:v libx264 -preset ultrafast -c:a aac');
    final server = await FakeXtreamServer.start()
      ..file = film.readAsBytesSync();
    final tv = await _FakeChromecast.start()
      ..onlyTs = true;
    final caster = FilmCaster(host: () async => '127.0.0.1');
    final target = GoogleCast('127.0.0.1', port: tv.port, name: 'Sous-sol');
    await caster.start(
      target,
      _film(server),
      'Film',
      from: const Duration(seconds: 12),
      length: Duration.zero,
    );
    await tv.until(() => caster.state == CastState.playing);
    expect(caster.error, isNull);
    expect(tv.from, 12);
    expect(tv.loaded!['contentId'], endsWith('/film-ts.m3u8'));
    expect(tv.loaded!['streamType'], 'BUFFERED');
    expect(tv.log.where((t) => t == 'LOAD'), hasLength(2));
    await caster.stop();
    await tv.close();
    await server.stop();
    film.deleteSync();
  }, skip: !hasFfmpeg);

  for (final (name, kind) in [
    ('aac', ''),
    ('ac3', 'ac-3 '),
    ('eac3', 'ec-3 '),
  ]) {
    test('un film en $name 5.1 part en stéréo, sans trou', () async {
      final film = await _mkv(
        '-c:v libx264 -preset ultrafast -bf 2 -c:a $name -ac 6',
      );
      final server = await FakeXtreamServer.start()
        ..file = film.readAsBytesSync();
      final relay = await FileRelay.start(_film(server));
      final mixer = _FakeMixer();
      final feed = await FilmFeed.start(
        relay.uri,
        '127.0.0.1',
        simple: true,
        mixer: mixer,
      );
      expect(feed.format, endsWith('mp4a.40.2 ${kind}6 > 2 ch'));
      final all = await _run('ffmpeg', '-v warning -i ${feed.uri} -f null -');
      expect(all.stderr, isEmpty);
      final sounds = await _run(
        'ffprobe',
        '-v error -select_streams a:0 -show_entries stream=channels'
            ':packet=pts_time -of csv=p=0 ${feed.uri}',
      );
      final lines = '${sounds.stdout}'.trim().split('\n');
      expect(lines.last.trim(), '2');
      final times = [
        for (final line in lines.where((l) => l.contains('.')))
          ?double.tryParse(line.split(',').first),
      ];
      expect(times.length, closeTo(40 * 48000 / 1024, 8));
      for (var i = 1; i < times.length; i++) {
        expect(times[i] - times[i - 1], closeTo(1024 / 48000, 0.0001));
      }
      expect(mixer.opened, lessThan(5));
      // Un saut recommence la conversion au bon endroit.
      final before = mixer.opened;
      await _bytes(feed.uri.resolve('5.m4s'));
      await _bytes(feed.uri.resolve('1.m4s'));
      expect(mixer.opened, greaterThan(before));
      await feed.close();
      await relay.close();
      await server.stop();
      film.deleteSync();
    }, skip: !hasFfmpeg);
  }

  test('un film sur la télé : reprise, saut, fausse fin, suite', () async {
    final film = await _mkv('-c:v libx264 -preset ultrafast -c:a aac');
    final server = await FakeXtreamServer.start()
      ..file = film.readAsBytesSync();
    final tv = await _FakeChromecast.start();
    var finished = 0;
    final caster = FilmCaster(
      host: () async => '127.0.0.1',
      onFinished: () => finished++,
    );
    final target = GoogleCast('127.0.0.1', port: tv.port, name: 'Salon');
    Future<void> start(double from) => caster.start(
      target,
      _film(server),
      'Film',
      from: Duration(milliseconds: (from * 1000).round()),
      length: Duration.zero,
    );
    await start(12);
    await tv.until(() => caster.state == CastState.playing);
    expect(tv.from, 12);
    expect(tv.loaded!['streamType'], 'BUFFERED');
    expect(tv.loaded!['hlsVideoSegmentFormat'], 'fmp4');
    expect('${tv.loaded}', isNot(contains('secret')));
    expect(caster.duration.inSeconds, 40);

    caster.seekTo(const Duration(seconds: 25));
    await tv.until(() => tv.log.last == 'SEEK');
    expect(tv.from, 25);
    await tv.until(() => caster.state == CastState.playing);
    expect(caster.position.inSeconds, greaterThanOrEqualTo(25));

    tv.finish(39.5);
    await tv.until(() => finished == 1);
    expect(caster.position, caster.duration);

    // L'épisode suivant prend la place, sans rendre la télé.
    await start(0);
    await tv.until(() => caster.started);
    expect(tv.log.where((t) => t == 'LAUNCH').length, 1);
    expect(tv.log, isNot(contains('STOP')));
    expect(caster.active, isTrue);

    await caster.stop();
    await tv.until(() => tv.log.last == 'STOP');
    expect(server.peakLive, 1);
    await tv.until(() => server.openLive == 0);
    caster.dispose();
    await tv.close();
    await server.stop();
    film.deleteSync();
  }, skip: !hasFfmpeg);

  test('un son que la télé ne lit pas est dit clairement', () async {
    final film = await _mkv('-c:v libx264 -preset ultrafast -c:a flac');
    final server = await FakeXtreamServer.start()
      ..file = film.readAsBytesSync();
    final tv = await _FakeChromecast.start();
    final caster = FilmCaster(host: () async => '127.0.0.1');
    await caster.start(
      GoogleCast('127.0.0.1', port: tv.port, name: 'Salon'),
      _film(server),
      'Film',
      from: Duration.zero,
      length: Duration.zero,
    );
    expect(caster.error, contains('A_FLAC'));
    expect(tv.log, isEmpty);
    caster.dispose();
    await tv.close();
    await server.stop();
    film.deleteSync();
  }, skip: !hasFfmpeg);

  test('Chromecast : vidéo refusée, télé débranchée, télé absente', () async {
    final tv = await _FakeChromecast.start()
      ..refuses = true;
    final states = <CastState>[];
    var cast = GoogleCast('127.0.0.1', port: tv.port, name: 'Salon')
      ..onState = states.add;
    final uri = Uri.parse('http://192.168.0.9/x');
    await cast.load(uri, 'a');
    await tv.until(() => states.lastOrNull == CastState.failed);
    await cast.stop();

    tv.refuses = false;
    states.clear();
    cast = GoogleCast('127.0.0.1', port: tv.port, name: 'Salon')
      ..onState = states.add;
    await cast.load(uri, 'a');
    await tv.until(() => states.lastOrNull == CastState.playing);
    await tv.close();
    await tv.until(() => states.last == CastState.ended);

    states.clear();
    cast = GoogleCast('127.0.0.1', port: tv.port, name: 'Salon')
      ..onState = states.add;
    await cast.load(uri, 'a');
    expect(states, [CastState.failed]);
  });

  test(
    'de la chaîne à la télé : passe la version HEVC, une connexion',
    () async {
      final hevc = await _ts(
        'libx265 -preset ultrafast -x265-params log-level=0',
      );
      final h264 = await _ts('libx264 -preset ultrafast');
      final uhd = await FakeXtreamServer.start(
        ts: hevc,
        bytesPerSecond: hevc.length ~/ 40,
      );
      // Un vrai fournisseur donne quelques secondes d'avance.
      final hd = await FakeXtreamServer.start(
        ts: h264,
        bytesPerSecond: h264.length ~/ 4,
      );
      CastSource source(FakeXtreamServer s, String label) => (
        uri: Uri.parse('http://127.0.0.1:${s.port}/live/demo/secret/1.ts'),
        label: label,
      );
      final tv = await _FakeChromecast.start();
      final awake = <bool>[];
      final caster = Caster(
        host: () async => '127.0.0.1',
        awake: (on) async => awake.add(on),
      );
      GoogleCast target() =>
          GoogleCast('127.0.0.1', port: tv.port, name: 'Salon');
      await caster.start(target(), [
        source(uhd, '4K'),
        source(hd, 'HD'),
      ], 'Sports');
      await tv.until(() => caster.state == CastState.playing);
      expect(caster.label, 'HD');
      expect(caster.message, matches(r'^Sur Salon\nEn réserve : \d+ s$'));
      expect(caster.diagnosis, contains('Morceaux pris 0 sur'));
      expect(uhd.openLive, 0);
      expect(hd.peakLive, 1);
      // La télé ne voit jamais l'abonnement.
      final given = tv.loaded!['contentId'] as String;
      expect(given, isNot(contains('secret')));
      final decoded = await Process.run('ffmpeg', [
        ...'-v error -i $given -t 6 -f null -'.split(' '),
      ]);
      expect(
        // Le faux fournisseur rejoue sa vidéo de 40 s : une image s'y répète.
        '${decoded.stderr}'
            .split('\n')
            .where((l) => l.isNotEmpty && !l.contains('non monotonically')),
        isEmpty,
      );
      caster.togglePause();
      await tv.until(() => caster.state == CastState.paused);
      await caster.stop();
      expect(caster.active, isFalse);
      expect(awake, [true, false]);
      await tv.until(() => hd.openLive == 0);

      // Rien que du HEVC : on le dit.
      await caster.start(target(), [source(uhd, '4K')], 'Sports');
      expect(caster.error, contains('HEVC'));
      await caster.stop();
      caster.dispose();
      await tv.close();
      await uhd.stop();
      await hd.stop();
    },
    skip: !hasFfmpeg,
  );
}

Uri _film(FakeXtreamServer server) => Uri.parse(
  'http://127.0.0.1:${server.port}/movie/'
  '${FakeXtreamServer.username}/${FakeXtreamServer.password}/1.mkv',
);

Future<ProcessResult> _run(String program, String args) =>
    Process.run(program, args.split(' '));

Future<Uint8List> _bytes(Uri uri) async {
  final client = HttpClient();
  final response = await (await client.getUrl(uri)).close();
  final out = BytesBuilder();
  await response.forEach(out.add);
  client.close();
  return out.takeBytes();
}

/// Début et fin de l'image d'un morceau, selon ses boîtes.
(int, int) _span(Uint8List bytes) {
  final view = ByteData.sublistView(bytes);
  final text = String.fromCharCodes(bytes.take(4096));
  final start = view.getUint64(text.indexOf('tfdt') + 8);
  final table = text.indexOf('trun');
  var end = start;
  for (var i = 0; i < view.getUint32(table + 8); i++) {
    end += view.getUint32(table + 16 + i * 16);
  }
  return (start, end);
}

Future<File> _mkv(String codecs) async {
  final file = File(
    '${Directory.systemTemp.createTempSync('film').path}/f.mkv',
  );
  final made = await _run(
    'ffmpeg',
    '-v error -y -f lavfi -i testsrc=size=320x180:rate=24000/1001 '
        '-f lavfi -i sine=440:r=48000 -t 40 -g 48 $codecs ${file.path}',
  );
  expect(made.exitCode, 0, reason: '${made.stderr}');
  return file;
}

/// Rend du silence en stéréo, avec le retard d'un vrai encodeur.
class _FakeMixer implements SoundMixer {
  int opened = 0;
  int _late = 0;
  int _left = 0;
  late SoundKind sound;

  @override
  Future<bool> open(SoundKind sound) async {
    expect((sound.rate, sound.channels), (48000, 6));
    if (sound.kind == 'aac') {
      expect((sound.setup.first, sound.frames), (3, 1024));
    } else {
      expect((sound.setup.length, sound.frames), (0, 1536));
    }
    this.sound = sound;
    opened++;
    _late = 1;
    _left = 0;
    return true;
  }

  @override
  Future<List<Uint8List>?> mix(List<Uint8List> sounds) async {
    if (sounds.length < 2) return [];
    final all = _left + sounds.length * sound.frames;
    _left = all % 1024;
    final count = all ~/ 1024 - _late;
    _late = 0;
    return List.filled(
      count,
      Uint8List.fromList([0x21, 0x10, 0x04, 0x60, 0x8C, 0x1C]),
    );
  }
}

/// Passe le film tel quel, mais se tait un moment sur demande.
class _SlowRelay {
  _SlowRelay._(this._server, this._source);

  final HttpServer _server;
  final Uri _source;

  Uri get uri => Uri.parse('http://127.0.0.1:${_server.port}/film');

  static Future<_SlowRelay> start(Uri source) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final slow = _SlowRelay._(server, source);
    server.listen((r) => unawaited(slow._serve(r).catchError((Object _) {})));
    return slow;
  }

  Future<void> _serve(HttpRequest request) async {
    final client = HttpClient();
    final asked = await client.getUrl(_source);
    final range = request.headers.value('range');
    if (range != null) asked.headers.set('range', range);
    final from = await asked.close();
    request.response.statusCode = from.statusCode;
    for (final name in ['content-range', 'content-length', 'content-type']) {
      final value = from.headers.value(name);
      if (value != null) request.response.headers.set(name, value);
    }
    final start = int.parse(
      RegExp(r'bytes=(\d+)').firstMatch(range ?? '')?[1] ?? '0',
    );
    final half =
        int.parse(from.headers.value('content-range')!.split('/').last) ~/ 2;
    final all = BytesBuilder();
    await from.forEach(all.add);
    final bytes = all.takeBytes();
    final first = start < half ? half - start : bytes.length;
    request.response.add(bytes.sublist(0, first));
    if (first < bytes.length) {
      await request.response.flush();
      await Future<void>.delayed(const Duration(seconds: 6));
      request.response.add(bytes.sublist(first));
    }
    await request.response.close();
    client.close();
  }

  Future<void> close() => _server.close(force: true);
}

class _FakeChromecast {
  _FakeChromecast._(this._server, this._dir);

  final SecureServerSocket _server;
  final Directory _dir;
  final _sockets = <SecureSocket>[];
  final log = <String>[];
  Map<String, dynamic>? loaded;
  bool refuses = false;
  bool onlyTs = false;
  int refusals = 0;
  num? from;
  int media = 6;
  late void Function(num at) finish;

  int get port => _server.port;

  static Future<_FakeChromecast> start() async {
    final dir = Directory.systemTemp.createTempSync('tv');
    final made = await Process.run('openssl', [
      ...'req -x509 -newkey rsa:2048 -nodes -days 2 -subj /CN=tv'.split(' '),
      ...'-keyout ${dir.path}/k.pem -out ${dir.path}/c.pem'.split(' '),
    ]);
    expect(made.exitCode, 0);
    final server = await SecureServerSocket.bind(
      InternetAddress.loopbackIPv4,
      0,
      SecurityContext()
        ..useCertificateChain('${dir.path}/c.pem')
        ..usePrivateKey('${dir.path}/k.pem'),
    );
    final tv = _FakeChromecast._(server, dir);
    server.listen(tv._serve);
    return tv;
  }

  Future<void> until(bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(done(), isTrue, reason: '$log');
  }

  Future<void> close() async {
    for (final s in _sockets) {
      s.destroy();
    }
    await _server.close();
    if (_dir.existsSync()) _dir.deleteSync(recursive: true);
  }

  void _serve(SecureSocket socket) {
    _sockets.add(socket);
    var rest = Uint8List(0);
    void send(String space, Map<String, Object?> message) => socket.add(
      GoogleCast.encode(
        'tv',
        '*',
        'urn:x-cast:com.google.cast.$space',
        jsonEncode(message),
      ),
    );
    void status(String state) => send('media', {
      'type': 'MEDIA_STATUS',
      'status': [
        {'mediaSessionId': media, 'playerState': state},
      ],
    });
    finish = (at) {
      void send2(Map<String, Object?> status) => send('media', {
        'type': 'MEDIA_STATUS',
        'status': [
          {'mediaSessionId': media, ...status},
        ],
      });
      send2({'playerState': 'PLAYING', 'currentTime': at});
      send2({'playerState': 'IDLE', 'idleReason': 'FINISHED'});
    };
    socket.listen((data) {
      final (messages, left) = GoogleCast.decode(
        Uint8List.fromList([...rest, ...data]),
      );
      rest = left;
      for (final (_, text) in messages) {
        final m = jsonDecode(text) as Map<String, dynamic>;
        final type = m['type'] as String;
        if (type == 'PING') continue;
        log.add(type);
        switch (type) {
          case 'LAUNCH':
            send('receiver', {
              'type': 'RECEIVER_STATUS',
              'status': {
                'applications': [
                  {'appId': m['appId'], 'transportId': 't1', 'sessionId': 's1'},
                ],
              },
            });
          case 'LOAD' when refuses || refusals-- > 0:
            send('media', {'type': 'LOAD_FAILED'});
          case 'LOAD'
              when onlyTs && m['media']['hlsVideoSegmentFormat'] != 'mpeg2_ts':
            // Comme un vrai : deux messages pour un seul refus.
            send('media', {'type': 'LOAD_FAILED'});
            send('media', {
              'type': 'MEDIA_STATUS',
              'status': [
                {
                  'mediaSessionId': media,
                  'playerState': 'IDLE',
                  'idleReason': 'ERROR',
                },
              ],
            });
          case 'LOAD':
            loaded = m['media'] as Map<String, dynamic>;
            from = m['currentTime'] as num;
            if (media++ > 6) {
              send('media', {
                'type': 'MEDIA_STATUS',
                'status': [
                  {
                    'mediaSessionId': media - 1,
                    'playerState': 'IDLE',
                    'idleReason': 'INTERRUPTED',
                  },
                ],
              });
            }
            status('BUFFERING');
            status('PLAYING');
          case 'PAUSE':
            expect(m['mediaSessionId'], media);
            status('PAUSED');
          case 'SEEK':
            from = m['currentTime'] as num;
            status('PLAYING');
          case 'PLAY':
            status('PLAYING');
        }
      }
    }, onError: (_) {});
  }
}
