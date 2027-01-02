import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iptv/catalog/catalog.dart';
import 'package:iptv/catalog/database.dart';
import 'package:iptv/trends/trend.dart';
import 'package:iptv/trends/trend_window.dart';
import 'package:iptv/trends/trends.dart';
import 'package:iptv/vod/models.dart';
import 'package:iptv/xtream/models.dart';

class _MemoryKey implements TrendsKey {
  String? key;

  @override
  Future<String?> load() async => key;

  @override
  Future<void> save(String? key) async => this.key = key;
}

void main() {
  final good = 'a1' * 16;
  late Directory dir;
  late _MemoryKey store;
  late DateTime now;
  late int calls;
  late List<Uri> asked;
  late bool broken;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('trends');
    store = _MemoryKey();
    now = DateTime(2026, 12, 26);
    calls = 0;
    asked = [];
    broken = false;
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Trends open() => Trends(
    httpClient: MockClient((request) async {
      calls++;
      asked.add(request.url);
      final query = request.url.queryParameters;
      if (query['api_key'] != good) return http.Response('{}', 401);
      if (broken) return http.Response('', 500);
      final french = query['language'] == 'fr-CA';
      final page = int.parse(query['page']!);
      final movie = request.url.path.contains('/movie');
      return http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'results': [
              if (movie)
                {
                  'id': page,
                  'title': french ? 'Le Film $page' : 'The Movie $page',
                  'original_title': 'The Movie $page',
                  'release_date': '2026-12-01',
                }
              else
                {
                  'id': page,
                  'name': french ? 'Eshref Tek' : 'Dreams of Eshref',
                  'original_name': 'Eşref Rüya',
                  'first_air_date': '',
                },
            ],
          }),
        ),
        200,
      );
    }),
    file: () async => File('${dir.path}/trends.json'),
    store: store,
    clock: () => now,
  );

  test('sans clé rien, mauvaise clé refusée, bonne clé gardée', () async {
    final trends = open();
    await trends.refreshIfOld();
    expect(calls, 0);
    expect(await trends.use('abc'), contains('32'));
    expect(await trends.use('b2' * 16), contains('refuse'));
    expect(store.key, isNull);
    expect(await trends.use(good), isNull);
    expect(store.key, good);
    expect(trends.of(TitleKind.movie).map((t) => t.id), [1, 2, 3, 4, 5]);
    expect(trends.of(TitleKind.movie).first.names, [
      'Le Film 1',
      'The Movie 1',
    ]);
    expect(trends.of(TitleKind.series).first.names, [
      'Eshref Tek',
      'Eşref Rüya',
      'Dreams of Eshref',
    ]);
    trends.dispose();

    // Relu sans rien demander, puis gardé si TMDB tombe.
    final before = calls;
    final reopened = open();
    await reopened.refreshIfOld();
    expect(calls, before);
    now = now.add(const Duration(hours: 13));
    broken = true;
    await reopened.refreshIfOld();
    expect(calls, greaterThan(before));
    expect(reopened.of(TitleKind.movie), hasLength(5));
    await reopened.forget();
    expect(reopened.of(TitleKind.movie), isEmpty);
    expect(store.key, isNull);
    reopened.dispose();
  });

  test('jour, semaine, mois : demandés quand on les regarde', () async {
    store.key = good;
    final trends = open();
    await trends.refreshIfOld();
    expect(trends.window, TrendWindow.week);
    expect(asked.map((u) => u.path).toSet(), {
      '/3/trending/movie/week',
      '/3/trending/tv/week',
    });
    asked.clear();
    trends.choose(TrendWindow.month);
    expect(trends.loading, isTrue);
    expect(trends.of(TitleKind.movie), isEmpty);
    while (trends.loading) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(trends.of(TitleKind.movie), hasLength(5));
    final movies = asked.firstWhere((u) => u.path == '/3/discover/movie');
    expect(movies.queryParameters['sort_by'], 'popularity.desc');
    expect(movies.queryParameters['release_date.gte'], '2026-11-26');
    expect(movies.queryParameters['release_date.lte'], '2026-12-26');
    final series = asked.firstWhere((u) => u.path == '/3/discover/tv');
    expect(series.queryParameters['air_date.gte'], '2026-11-26');
    await pumpEventQueue();
    await trends.flush();
    trends.dispose();

    // La période choisie et son classement reviennent à l'ouverture.
    asked.clear();
    final reopened = open();
    await reopened.refreshIfOld();
    expect(reopened.window, TrendWindow.month);
    expect(reopened.of(TitleKind.movie), hasLength(5));
    // La semaine est encore là : rien à redemander.
    reopened.choose(TrendWindow.week);
    await pumpEventQueue();
    expect(reopened.of(TitleKind.movie), hasLength(5));
    expect(asked, isEmpty);
    await reopened.flush();
    reopened.dispose();
  });

  test('le classement gardé avant la 0.22 sert encore', () async {
    store.key = good;
    File('${dir.path}/trends.json').writeAsStringSync(
      jsonEncode({
        'at': now.millisecondsSinceEpoch,
        'movie': [
          {
            'id': 7,
            'names': ['Ancien'],
            'released': null,
          },
        ],
        'series': <Object>[],
      }),
    );
    final trends = open();
    await trends.refreshIfOld();
    expect(calls, 0);
    expect(trends.of(TitleKind.movie).single.name, 'Ancien');
    trends.dispose();
  });

  test('seulement les titres offerts, avec leurs versions', () async {
    final catalog = Catalog(
      CatalogDatabase(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      ),
    );
    var id = 0;
    VodTitle title(String name, {String? year, int added = 0}) => VodTitle(
      kind: TitleKind.movie,
      id: ++id,
      name: name,
      categoryId: '1',
      year: year,
      added: added,
    );
    int at(int year) => DateTime(year).millisecondsSinceEpoch ~/ 1000;
    await catalog.vod.replace(
      TitleKind.movie,
      const [LiveCategory(id: '1', name: 'Films')],
      [
        title('EN - Dune: Part Three (2026)'),
        title('FR - Dune : Troisième partie 4K - 2026 MULTI'),
        title('EN - Dune: Part Three (2026)'),
        title('EN - Dune: Part Three Making Of (2026)'),
        title('EN - Supergirl (1984)'),
        title('EN - Supergirl', year: '1984'),
        title('EN - Supergirl', added: at(2024)),
        title('EN - Saw: Origins', added: at(2027)),
      ],
      DateTime.now(),
    );
    Trend trend(int id, List<String> names, DateTime? released) =>
        Trend(id: id, names: names, released: released);
    final found = await catalog.vod.available(TitleKind.movie, [
      trend(1, ['Avengers: Doomsday'], DateTime(2026, 12, 16)),
      trend(2, ['Saw: Origins'], DateTime(2026, 11)),
      trend(3, [
        'Dune : Troisième partie',
        'Dune: Part Three',
      ], DateTime(2026, 12, 15)),
      trend(4, ['Supergirl'], DateTime(2026, 6)),
      trend(5, ['???'], null),
    ], limit: 20);
    expect(found.map((f) => f.name), [
      'Saw: Origins',
      'Dune : Troisième partie',
    ]);
    expect(found.last.versions.map((v) => v.name), [
      'FR - Dune : Troisième partie 4K - 2026 MULTI',
      'EN - Dune: Part Three (2026)',
    ]);
    await catalog.close();
  });

  test('nom lisible, seulement le français et l’anglais', () {
    String shown(List<String> names) => Trend(id: 1, names: names).name;
    expect(shown(['ブラッククローバー', 'Black Clover']), 'Black Clover');
    expect(shown(['Eşref Rüya', 'Dreams']), 'Eşref Rüya');
    expect(shown(['12 12 12']), '12 12 12');
    expect(shown(['ブラック']), 'ブラック');

    final trend = Trend(
      id: 1,
      names: const ['Emily à Paris', 'Emily in Paris'],
    );
    VodTitle title(int id, String name, [String? category]) => VodTitle(
      kind: TitleKind.series,
      id: id,
      name: name,
      categoryId: category,
    );
    final versions = trend.versionsFrom(
      [
        title(1, 'AR - Emily in Paris', 'us'),
        title(2, 'Emily in Paris', 'ar'),
        title(3, 'Emily in Paris', 'tr'),
        title(4, 'Emily in Paris'),
        title(5, 'EN - Emily in Paris'),
        title(6, 'Emily in Paris (US) 4K'),
        title(7, 'NF - Emily in Paris', 'multi'),
        title(8, 'FR - Emily in Paris'),
        title(9, 'Emily in Paris 4K', 'fr'),
        title(10, 'DE| Emily in Paris'),
      ],
      const {
        'us': 'US SERIES',
        'ar': 'مسلسلات',
        'tr': 'Turkish Series',
        'multi': 'NETFLIX SERIES 4K [MULTI]',
        'fr': 'FR | SÉRIES',
      },
    );
    expect(versions.map((v) => v.id), [9, 8, 7, 6, 5, 4]);
  });
}
