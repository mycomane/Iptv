import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iptv/favorites/now_playing.dart';
import 'package:iptv/xtream/client.dart';
import 'package:iptv/xtream/models.dart';

void main() {
  test('émission en cours, redemandée seulement quand il le faut', () async {
    var now = DateTime.utc(2026, 1, 1, 20, 30);
    var calls = 0;
    int at(int hour) =>
        DateTime.utc(2026, 1, 1, hour).millisecondsSinceEpoch ~/ 1000;
    final client = XtreamClient(
      XtreamProfile(
        name: '',
        server: Uri.parse('http://exemple.com'),
        username: 'moi',
        password: 'secret',
      ),
      httpClient: MockClient((request) async {
        calls++;
        if (request.url.queryParameters['stream_id'] == '2') {
          return http.Response('', 500);
        }
        return http.Response(
          jsonEncode({
            'epg_listings': [
              for (final (title, hour) in [
                ('Le téléjournal', 20),
                ('Film', 21),
              ])
                {
                  'title': base64.encode(utf8.encode(title)),
                  'start_timestamp': '${at(hour)}',
                  'stop_timestamp': '${at(hour + 1)}',
                },
              {'title': 'sans heure'},
            ],
          }),
          200,
        );
      }),
    );
    final guide = NowPlaying(client, clock: () => now);
    await guide.refresh([1, 2], () => true);
    expect(guide.of(1), 'Le téléjournal');
    expect(guide.of(2), isNull);
    now = now.add(const Duration(hours: 1));
    expect(guide.of(1), 'Film');
    await guide.refresh([1], () => true);
    expect(calls, 2);
    now = now.add(const Duration(hours: 1));
    expect(guide.of(1), isNull);
    await guide.refresh([1], () => false);
    expect(calls, 2);
    await guide.refresh([1], () => true);
    expect(calls, 3);
    guide.dispose();
  });
}
