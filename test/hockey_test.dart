import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iptv/catalog/catalog.dart';
import 'package:iptv/catalog/database.dart';
import 'package:iptv/favorites/favorites.dart';
import 'package:iptv/favorites/library_database.dart';
import 'package:iptv/hockey/game.dart';
import 'package:iptv/hockey/hockey.dart';
import 'package:iptv/ui/hockey_card.dart';
import 'package:iptv/xtream/models.dart';

Map<String, Object?> _match(
  DateTime start,
  List<(String, String)> networks, {
  bool home = true,
  String state = 'OK',
}) {
  const montreal = {
    'abbrev': 'MTL',
    'commonName': {'default': 'Canadiens'},
  };
  const boston = {
    'abbrev': 'BOS',
    'commonName': {'default': 'Bruins'},
  };
  return {
    'startTimeUTC': start.toIso8601String(),
    'gameScheduleState': state,
    'homeTeam': home ? montreal : boston,
    'awayTeam': home ? boston : montreal,
    'tvBroadcasts': [
      for (final (country, network) in networks)
        {'countryCode': country, 'network': network},
    ],
  };
}

void main() {
  final first = DateTime.utc(2026, 12, 29);
  final second = DateTime.utc(2027, 1, 1, 0, 30);
  late DateTime now;
  late Directory dir;
  late int calls;
  late http.Response Function() answer;

  setUp(() {
    now = DateTime.utc(2026, 12, 27);
    dir = Directory.systemTemp.createTempSync('hockey');
    calls = 0;
    answer = () => http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'games': [
            _match(second, [('CA', 'SN'), ('CA', 'TVAS')], home: false),
            _match(first, [('US', 'NESN'), ('CA', 'TSN2'), ('CA', 'RDS')]),
            _match(DateTime.utc(2026, 12, 28), const [], state: 'PPD'),
            {'startTimeUTC': 'bizarre'},
          ],
        }),
      ),
      200,
    );
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Hockey open() => Hockey(
    httpClient: MockClient((_) async {
      calls++;
      return answer();
    }),
    file: () async => File('${dir.path}/hockey.json'),
    clock: () => now,
  );

  test('prochain match, diffuseurs français d’abord', () async {
    final hockey = open();
    await hockey.refreshIfOld();
    final game = hockey.next!;
    expect(game.start, first);
    expect(game.opponent, 'Bruins');
    expect(game.networks, ['RDS', 'TSN2']);
    now = first.add(const Duration(hours: 3));
    expect(hockey.next!.start, first);
    now = first.add(const Duration(hours: 4));
    expect(hockey.next!.start, second);
    expect(hockey.next!.atHome, isFalse);
    hockey.dispose();
  });

  test('le site casse : le dernier horaire reste', () async {
    final before = open();
    await before.refreshIfOld();
    await before.refreshIfOld();
    expect(calls, 1);
    before.dispose();

    now = now.add(const Duration(hours: 7));
    for (final broken in [
      http.Response('', 500),
      http.Response('<html>', 200),
      http.Response('{"games": [{"date": "autre format"}]}', 200),
    ]) {
      answer = () => broken;
      final after = open();
      await after.refreshIfOld();
      expect(after.next!.networks, ['RDS', 'TSN2']);
      after.dispose();
    }
    expect(calls, 4);
  });

  test('chaîne : choix de l’usager, favori, liste, autre diffuseur', () async {
    DatabaseConnection memory() => DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    );
    final catalog = Catalog(CatalogDatabase(memory()));
    final library = LibraryDatabase(memory());
    final favorites = Favorites(library, catalog, Uri.parse('http://a.com'));
    const hd = LiveChannel(streamId: 1, name: 'CA| RDS HD', categoryId: '1');
    const best = LiveChannel(streamId: 2, name: 'CA| RDS 4K', categoryId: '1');
    const other = LiveChannel(streamId: 3, name: 'FR| RDS 4K', categoryId: '1');
    const tsn = LiveChannel(streamId: 4, name: 'CA: TSN 2', categoryId: '1');
    const mine = LiveChannel(streamId: 5, name: 'Mon RDS', categoryId: '1');
    Future<void> list(List<LiveChannel> channels) => catalog.replace(
      const [LiveCategory(id: '1', name: 'Sports')],
      channels,
      DateTime.now(),
    );

    final hockey = open();
    await hockey.refreshIfOld();
    final game = hockey.next!;
    Future<int?> found() async =>
        (await hockey.channelFor(game, catalog, favorites))?.streamId;
    await list([other]);
    expect(await found(), isNull);
    await list([other, tsn]);
    expect(await found(), 4);
    await list([other, hd, best, tsn, mine]);
    expect(await found(), 2);
    await favorites.toggle(hd);
    await pumpEventQueue();
    expect(await found(), 1);
    await hockey.choose(game, mine);
    expect(await found(), 5);
    hockey.dispose();

    final reopened = open();
    await reopened.refreshIfOld();
    expect((await reopened.channelFor(game, catalog, favorites))?.streamId, 5);
    reopened.dispose();
    favorites.dispose();
    await catalog.close();
    await library.close();
  });

  test('l’heure en mots', () {
    Game at(DateTime start) =>
        Game(start: start, opponent: 'B', atHome: true, networks: const []);
    final noon = DateTime(2026, 12, 31, 12);
    String when(DateTime start) => whenOf(at(start), noon);
    expect(when(DateTime(2026, 12, 31, 19)), 'Ce soir à 19 h');
    expect(when(DateTime(2026, 12, 31, 13)), 'Aujourd’hui à 13 h');
    expect(when(DateTime(2026, 12, 31, 12, 12)), 'Dans 12 min');
    expect(when(DateTime(2026, 12, 31, 11)), 'En cours');
    expect(when(DateTime(2027, 1, 1, 19, 5)), 'Demain à 19 h 05');
    expect(when(DateTime(2027, 2, 1, 19, 30)), 'Lundi 1er février à 19 h 30');
  });
}
