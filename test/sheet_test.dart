import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iptv/sheet/title_sheet.dart';
import 'package:iptv/sheet/title_sheets.dart';
import 'package:iptv/trends/trends.dart';
import 'package:iptv/vod/models.dart';

import '../tool/fake_xtream_server.dart';

class _Key implements TrendsKey {
  const _Key(this.key);

  final String? key;

  @override
  Future<String?> load() async => key;

  @override
  Future<void> save(String? key) async {}
}

void main() {
  test('fiche TMDB : résumé, classement et images choisis', () {
    final sheet = TitleSheet.fromTmdb(TitleKind.movie, {
      'id': 5,
      'title': 'Le Film',
      'release_date': '2022-11-13',
      'overview': '',
      'vote_average': 8.27,
      'vote_count': 300,
      'origin_country': ['US', 'XX'],
      'translations': {
        'translations': [
          {
            'iso_639_1': 'en',
            'iso_3166_1': 'US',
            'data': {'overview': 'English'},
          },
          {
            'iso_639_1': 'fr',
            'iso_3166_1': 'FR',
            'data': {'overview': 'En français'},
          },
        ],
      },
      'release_dates': {
        'results': [
          {
            'iso_3166_1': 'US',
            'release_dates': [
              {'certification': ''},
              {'certification': 'R'},
            ],
          },
          {
            'iso_3166_1': 'CA',
            'release_dates': [
              {'certification': '14A'},
            ],
          },
        ],
      },
      'images': {
        'logos': [
          {'file_path': '/a.svg', 'iso_639_1': 'fr'},
          {'file_path': '/b.png', 'iso_639_1': 'en'},
        ],
        'posters': [
          {'file_path': '/texte.jpg', 'iso_639_1': 'en'},
          {'file_path': '/nu.jpg', 'iso_639_1': null},
        ],
      },
    })!;
    expect(sheet.plot, 'En français');
    expect(sheet.score, 83);
    expect(sheet.certificate, '14A');
    expect(sheet.countries, ['États-Unis']);
    expect(sheet.logo?.path, '/b.png');
    expect(sheet.poster?.path, '/nu.jpg');
    expect(sheet.cast, isEmpty);
    expect(SheetImage.parse('/../secret.png'), isNull);
    // Une réponse sans rapport ne casse rien.
    expect(TitleSheet.fromTmdb(TitleKind.movie, {'results': []}), isNull);
    expect(TitleSheet.fromTmdb(TitleKind.series, null), isNull);
    expect(EpisodeSheet.season([]), isEmpty);
    final episodes = EpisodeSheet.season({
      'episodes': [
        {'episode_number': 1, 'name': 'Épisode 1', 'overview': ''},
        {'episode_number': 2, 'name': 'Le départ', 'runtime': 41},
      ],
    });
    expect(episodes[1]!.name, isNull);
    expect(episodes[2]!.name, 'Le départ');
  });

  group('trouver le bon titre', () {
    final asked = <Uri>[];
    Future<TitleSheets> open({String? key = 'k', bool broken = false}) async {
      asked.clear();
      final trends = Trends(
        store: _Key(key),
        file: () async => throw const FileSystemException(),
        httpClient: MockClient((request) async {
          asked.add(request.url);
          if (broken) return http.Response('<html>', 200);
          if (request.url.path == '/3/search/movie') {
            return http.Response(
              jsonEncode({
                'results': [
                  {'id': 1, 'title': 'Dune', 'release_date': '1984-12-14'},
                  {'id': 2, 'title': 'Dune', 'release_date': '2021-09-15'},
                ],
              }),
              200,
            );
          }
          return http.Response.bytes(
            utf8.encode(jsonEncode(FakeXtreamServer.tmdb(request.url))),
            200,
          );
        }),
      );
      await trends.refreshIfOld();
      asked.clear();
      return TitleSheets(trends);
    }

    VodTitle movie(String name, {String? year}) =>
        VodTitle(kind: TitleKind.movie, id: 9, name: name, year: year);

    test('par le nom et l’année, puis gardé', () async {
      final sheets = await open();
      final dune = movie('EN - Dune 4K (2021) MULTI');
      expect((await sheets.of(dune))!.id, 2);
      expect(asked.first.queryParameters['query'], 'dune');
      final calls = asked.length;
      await sheets.of(dune);
      expect(asked, hasLength(calls));
      expect((await sheets.of(movie('Dune', year: '1984')))!.id, 1);
      expect(await sheets.of(movie('Dune', year: '2000')), isNull);
      expect(await sheets.of(movie('Dune Drifter')), isNull);
    });

    test('directement avec le numéro', () async {
      final sheets = await open();
      expect((await sheets.of(movie('Autre chose'), id: 44))!.id, 44);
      expect(asked.single.path, '/3/movie/44');
    });

    test('sans clé ou avec une réponse illisible : rien', () async {
      expect(await (await open(key: null)).of(movie('Dune')), isNull);
      expect(asked, isEmpty);
      expect(await (await open(broken: true)).of(movie('Dune')), isNull);
    });
  });

  test('ce que dit le fournisseur', () {
    final info = TitleInfo.fromJson({
      'info': {
        'plot': 'Un résumé.',
        'rating': '7.4',
        'tmdb_id': '153312',
        'backdrop_path': ['', 'https://image.tmdb.org/t/p/w1280/x.jpg'],
        'video': {'codec_name': 'hevc', 'width': 3840},
        'audio': {
          'codec_name': 'eac3',
          'channels': 6,
          'tags': {'language': 'eng'},
        },
      },
    });
    expect(info.score, 74);
    expect(info.tmdbId, 153312);
    expect(info.backdrop, endsWith('x.jpg'));
    expect(info.video, '4K, HEVC');
    expect(info.audio, 'Anglais, Dolby Digital Plus 5.1');
    expect(TitleInfo.fromJson({'info': []}).backdrop, isNull);

    final series = SeriesDetails.fromJson({
      'episodes': {
        '1': [
          {'id': '1', 'title': 'EN - Tulsa 4K (2022) - S01E01 - Go West'},
          {'id': '2', 'title': 'EN - Tulsa - S01E02'},
          {'id': '3', 'title': 'Un vrai titre'},
        ],
      },
    });
    expect(series.episodes.map((e) => e.title), [
      'Go West',
      null,
      'Un vrai titre',
    ]);
  });
}
