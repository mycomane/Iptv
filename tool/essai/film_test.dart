import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/cast/film_feed.dart';
import 'package:iptv/cast/sound_mixer.dart';

class Outside implements SoundMixer {
  Outside(this.p) : it = StreamIterator(p.stdout) {
    p.stderr.listen((d) => print(String.fromCharCodes(d)));
  }
  final Process p;
  final StreamIterator<List<int>> it;
  var buf = <int>[];
  Future<Uint8List> read(int n) async {
    while (buf.length < n) {
      if (!await it.moveNext()) throw 'fini';
      buf.addAll(it.current);
    }
    final out = Uint8List.fromList(buf.sublist(0, n));
    buf = buf.sublist(n);
    return out;
  }
  Future<int> number() async => ByteData.sublistView(await read(4)).getUint32(0);
  void w(int v) => p.stdin.add(Uint8List(4)..buffer.asByteData().setUint32(0, v));
  @override
  Future<bool> open(SoundKind k) async {
    w(0); w(['aac', 'ac-3', 'ec-3'].indexOf(k.kind)); w(k.frames); w(k.rate); w(k.channels); w(k.setup.length); p.stdin.add(k.setup);
    return await number() == 1;
  }
  @override
  Future<List<Uint8List>?> mix(List<Uint8List> s) async {
    w(1); w(s.length);
    for (final x in s) { w(x.length); p.stdin.add(x); }
    final n = await number();
    if (n == 0) { print('MIX NUL'); return null; }
    final out = [for (var i = 1; i < n; i++) await read(await number())];
    print('entres ${s.length} sortis ${out.length}');
    return out;
  }
}

void main() => test('x', () async {
  final d = Platform.environment['D']!;
  final m = Platform.environment['M'];
  final p = m == null ? null : await Process.start(m, []);
  final s = await HttpServer.bind('127.0.0.1', 0);
  final b = File(Platform.environment['F']!).readAsBytesSync();
  s.listen((r) async {
    final m = RegExp(r'bytes=(\d+)-').firstMatch(r.headers.value('range') ?? '');
    r.response.statusCode = 206;
    try { r.response.add(b.sublist(m == null ? 0 : int.parse(m[1]!))); await r.response.close(); } catch (_) {}
  });
  final f = await FilmFeed.start(Uri.parse('http://127.0.0.1:${s.port}/'), '127.0.0.1', simple: p != null, mixer: p == null ? null : Outside(p));
  print(f.format);
  Directory(d).createSync(recursive: true);
  // Le milieu d'abord : comme un film repris, puis revu du début.
  final names = ['film.m3u8', 'morceaux.m3u8', 'debut.mp4', for (var i = 0; i < f.count; i++) '$i.m4s'];
  if (Platform.environment['SAUT'] != null) names.insert(3, '2.m4s');
  for (final n in names) {
    final r = await (await HttpClient().getUrl(f.uri.resolve(n))).close();
    await r.pipe(File('$d/$n').openWrite());
  }
  p?.kill(); await f.close(); await s.close(force: true);
}, timeout: const Timeout(Duration(seconds: 60)));
