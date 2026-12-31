import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/cast/film_feed.dart';
void main() => test('x', () async {
  final d = Platform.environment['D']!;
  final s = await HttpServer.bind('127.0.0.1', 0);
  final b = File(Platform.environment['F']!).readAsBytesSync();
  s.listen((r) async {
    final m = RegExp(r'bytes=(\d+)-').firstMatch(r.headers.value('range') ?? '');
    final a = m == null ? 0 : int.parse(m[1]!);
    r.response.statusCode = 206;
    try { r.response.add(b.sublist(a)); await r.response.close(); } catch (_) {}
  });
  final f = await FilmFeed.start(Uri.parse('http://127.0.0.1:${s.port}/'), '127.0.0.1');
  Future<void> get(String n) async {
    final r = await (await HttpClient().getUrl(f.uri.resolve(n))).close();
    await r.pipe(File('$d/$n').openWrite());
  }
  Directory(d).createSync();
  for (final n in ['film.m3u8', 'morceaux.m3u8', 'debut.mp4', for (var i = 0; i < f.count; i++) '$i.m4s']) { await get(n); }
  await f.close(); await s.close(force: true);
});
