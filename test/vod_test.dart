import 'dart:io';

import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/catalog/catalog.dart';
import 'package:iptv/catalog/database.dart';
import 'package:iptv/favorites/library_database.dart';
import 'package:iptv/vod/models.dart';
import 'package:iptv/vod/my_list.dart';
import 'package:iptv/vod/new_episodes.dart';
import 'package:iptv/vod/watching.dart';
import 'package:iptv/xtream/models.dart';

VodTitle _movie(int id, String name, {String? year, int added = 0}) => VodTitle(
  kind: TitleKind.movie,
  id: id,
  name: name,
  categoryId: '1',
  year: year,
  added: added,
);

const _categories = [LiveCategory(id: '1', name: 'Drames')];
const _hour = Duration(hours: 1);
final _old = Uri.parse('http://ancien.example');
final _new = Uri.parse('http://nouveau.example');

void main() {
  group('fiche de série', () {
    test('saisons en carte, types mélangés, remises en ordre', () {
      final details = SeriesDetails.fromJson({
        'info': <Object?>[],
        'episodes': {
          '2': [
            {'id': 30, 'episode_num': 1, 'container_extension': 'mkv'},
          ],
          '1': [
            {'id': '21', 'episode_num': '2', 'season': 1, 'info': <Object?>[]},
            {'id': '20', 'episode_num': '1', 'season': '1'},
          ],
        },
      });
      expect([for (final e in details.episodes) e.id], [20, 21, 30]);
      expect(details.seasons, [1, 2]);
      expect(details.after(1, 2)?.id, 30);
      expect(details.after(2, 1), isNull);
    });

    test('saisons en liste, ou rien du tout', () {
      final list = SeriesDetails.fromJson({
        'episodes': [
          [
            {'id': 1, 'episode_num': 1},
          ],
          [
            {'id': 2, 'episode_num': 1},
          ],
        ],
      });
      expect(list.seasons, [1, 2]);
      expect(SeriesDetails.fromJson({'episodes': []}).episodes, isEmpty);
      expect(SeriesDetails.fromJson([]).episodes, isEmpty);
    });

    test('une extension douteuse n’entre pas dans l’adresse', () {
      final movie = VodTitle.movie({
        'stream_id': 1,
        'name': 'A',
        'container_extension': '../x',
      });
      expect(movie!.extension, isNull);
    });
  });

  group('copie locale', () {
    late Catalog catalog;
    setUp(() => catalog = Catalog(CatalogDatabase(NativeDatabase.memory())));
    tearDown(() => catalog.close());

    Future<void> fill(List<VodTitle> titles, {bool Function()? cancelled}) =>
        catalog.vod.replace(
          TitleKind.movie,
          _categories,
          titles,
          DateTime.now(),
          cancelled: cancelled,
        );

    test('plus récents d’abord, recherche sans accents', () async {
      await fill([
        _movie(1, 'FR - Amélie', added: 1),
        _movie(2, 'FR - Dune (2021)', added: 2),
      ]);
      final vod = catalog.vod;
      final titles = await vod.titles(TitleKind.movie, _categories.first);
      expect([for (final t in titles) t.id], [2, 1]);
      expect((await vod.search(TitleKind.movie, 'amel')).single.id, 1);
      expect(await vod.search(TitleKind.series, 'amel'), isEmpty);
      expect((await vod.find(TitleKind.movie, 'EN - Dune (2021)')), isNull);
      expect((await vod.find(TitleKind.movie, 'Dune (2021)'))?.id, 2);
    });

    test(
      'écriture interrompue : l’ancienne liste reste, sans déchets',
      () async {
        await fill([_movie(1, 'Ancien')]);
        var checks = 0;
        await fill([
          for (var i = 0; i < 2500; i++) _movie(i, 'Nouveau $i'),
        ], cancelled: () => ++checks > 2);
        expect(await catalog.vod.count(TitleKind.movie), 1);
        expect((await catalog.vod.search(TitleKind.movie, 'nouveau')), isEmpty);
        await fill([_movie(7, 'Final')]);
        expect(await catalog.vod.count(TitleKind.movie), 1);
        expect((await catalog.vod.search(TitleKind.movie, 'fin')).single.id, 7);
        expect((await catalog.vod.search(TitleKind.movie, 'nouveau')), isEmpty);
      },
    );

    test('60 000 films : écriture par lots, recherche instantanée', () async {
      final titles = [
        for (var i = 0; i < 60000; i++) _movie(i, 'FR - Le film numéro $i'),
      ];
      final clock = Stopwatch()..start();
      await fill(titles);
      final written = clock.elapsedMilliseconds;
      clock.reset();
      final found = await catalog.vod.search(TitleKind.movie, 'film 59999');
      printOnFailure('écriture $written ms, recherche ${clock.elapsed}');
      expect(found.single.id, 59999);
      expect(clock.elapsedMilliseconds, lessThan(300));
    });
  });

  group('reprise', () {
    late Catalog catalog;
    late LibraryDatabase library;
    late Watching watching;
    const series = VodTitle(
      kind: TitleKind.series,
      id: 50,
      name: 'FR - La Série',
    );
    Episode ep(int n) => Episode(id: 100 + n, season: 1, number: n);

    setUp(() {
      catalog = Catalog(CatalogDatabase(NativeDatabase.memory()));
      library = LibraryDatabase(NativeDatabase.memory());
      watching = Watching(library, catalog.vod, _old);
    });
    tearDown(() async {
      await library.close();
      await catalog.close();
    });

    test('un film reprend un peu avant, puis sort de la liste', () async {
      final item = VodItem(_movie(1, 'FR - Dune', year: '2021'));
      await watching.save(item, const Duration(minutes: 20), _hour);
      final last = await watching.last(item);
      expect(last!.resumeAt, const Duration(minutes: 19, seconds: 55));
      expect((await watching.continuing(TitleKind.movie).first).length, 1);
      // La même œuvre en 4K reprend au même endroit; l'autre Dune, non.
      expect(
        await watching.last(VodItem(_movie(9, 'Dune 4K', year: '2021'))),
        isNotNull,
      );
      expect(
        await watching.last(VodItem(_movie(9, 'Dune', year: '1984'))),
        isNull,
      );

      await watching.save(item, const Duration(minutes: 58), _hour);
      expect((await watching.last(item))!.resumeAt, Duration.zero);
      expect(await watching.continuing(TitleKind.movie).first, isEmpty);
    });

    test('Ma liste : une œuvre une fois, et retirée au même endroit', () async {
      final list = MyList(library, catalog.vod, _old);
      final movie = _movie(1, 'FR - Dune', year: '2021');
      final other = _movie(9, 'Dune 4K', year: '2021');
      expect(await list.toggle(movie), isTrue);
      expect(await list.contains(other).first, isTrue);
      final saved = (await list.of(TitleKind.movie).first).single;
      expect(saved.title.id, 1);
      expect(await list.of(TitleKind.series).first, isEmpty);
      // Chez un autre fournisseur, le numéro ne vaut plus rien.
      final moved = MyList(library, catalog.vod, Uri.parse('http://autre'));
      expect(await moved.locate(saved), isNull);
      expect(await list.toggle(other), isFalse);
      expect(await list.of(TitleKind.movie).first, isEmpty);
    });

    test('Ma liste : ordre choisi, un nouveau passe devant', () async {
      final list = MyList(library, catalog.vod, _old);
      Future<List<int>> ids() async => [
        for (final s in await list.of(TitleKind.movie).first) s.title.id,
      ];
      // Ajoutés dans la même milliseconde, ou presque.
      for (final (id, name) in [(1, 'A'), (2, 'B'), (3, 'C')]) {
        await list.toggle(_movie(id, name));
      }
      await list.move(TitleKind.movie, 2, 0);
      final moved = await ids();
      await list.move(TitleKind.movie, 0, 1);
      expect(await ids(), [moved[1], moved[0], moved[2]]);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await list.toggle(_movie(4, 'D'));
      expect((await ids()).first, 4);
    });

    test('épisode terminé : le suivant est proposé', () async {
      await catalog.vod.saveSeriesSheet(50, {
        'episodes': {
          '1': [
            for (var n = 1; n <= 2; n++) {'id': 100 + n, 'episode_num': n},
          ],
        },
      });
      await watching.save(VodItem(series, ep(1)), _hour, _hour);
      final next = (await watching.continuing(TitleKind.series).first).single;
      expect(next.item.episode!.id, 102);
      expect(next.resumeAt, Duration.zero);

      await Future<void>.delayed(const Duration(milliseconds: 5));
      await watching.save(VodItem(series, ep(2)), _hour, _hour);
      expect(await watching.continuing(TitleKind.series).first, isEmpty);
    });

    test('marquer vu jusqu’ici, puis non vu à partir d’ici', () async {
      final all = [
        for (var s = 0; s <= 3; s++)
          for (var n = 1; n <= 4; n++)
            Episode(id: s * 10 + n, season: s, number: n),
      ];
      Episode at(int s, int n) =>
          all.singleWhere((e) => e.season == s && e.number == n);
      await catalog.vod.saveSeriesSheet(50, {
        'episodes': {
          for (var s = 0; s <= 3; s++)
            '$s': [
              for (var n = 1; n <= 4; n++) {'id': s * 10 + n, 'episode_num': n},
            ],
        },
      });
      Future<List<String>> seen() async => [
        for (final MapEntry(:key, :value)
            in (await watching.of(series).first).entries)
          if (value.finished) key.split('|').last,
      ]..sort();
      Future<String?> next() async =>
          (await watching.continuing(TitleKind.series).first)
              .firstOrNull
              ?.item
              .episode
              ?.label;

      // Commencé, puis oublié.
      await watching.save(
        VodItem(series, at(1, 2)),
        const Duration(minutes: 20),
        _hour,
      );
      expect(await watching.markSeen(series, all, at(2, 3)), 7);
      expect(await seen(), [
        for (var n = 1; n <= 4; n++) 's1e$n',
        for (var n = 1; n <= 3; n++) 's2e$n',
      ]);
      expect(await next(), at(2, 4).label);

      // Un oubli plus tôt ne ramène pas en arrière.
      expect(await watching.markSeen(series, all, at(1, 3)), 0);
      expect(await next(), at(2, 4).label);

      expect(await watching.markUnseen(series, all, at(1, 2)), 6);
      expect(await seen(), ['s1e1']);
      expect(await next(), at(1, 2).label);
      // La place d'avant est revenue.
      final kept = await watching.last(VodItem(series, at(1, 2)));
      expect(kept!.position.inMinutes, 20);

      // Un spécial ne touche que lui.
      expect(await watching.markSeen(series, all, at(0, 2)), 1);
      expect(await seen(), ['s0e2', 's1e1']);
      expect(await next(), at(1, 2).label);

      // Tout vu, puis un nouvel épisode n'est pas confondu avec les marques.
      expect(await watching.markSeen(series, all, at(3, 4)), 11);
      expect(await next(), isNull);
      expect(await watching.markUnseen(series, all, at(3, 4)), 1);
      expect(await next(), at(3, 4).label);
      expect(
        await library
            .reachedEpisode(1, VodItem(series).groupKey, 3, 4)
            .getSingle(),
        isFalse,
      );

      // Plus rien de vu : la série sort de la rangée.
      await watching.markUnseen(series, all, at(0, 2));
      await watching.markUnseen(series, all, at(1, 1));
      expect(await seen(), isEmpty);
      expect(await next(), isNull);
    });

    test('nouvel épisode : pastille, tête de liste, puis éteinte', () async {
      var now = DateTime.now();
      final news = NewEpisodes(library, catalog.vod, _old, clock: () => now);
      addTearDown(news.dispose);
      const saved = VodTitle(kind: TitleKind.series, id: 60, name: 'Autre');
      const recent = VodTitle(kind: TitleKind.series, id: 70, name: 'Récente');
      final counts = {50: 2, 60: 3, 70: 5};
      var asked = 0;
      Future<void> check() async {
        await news.check((id) async {
          asked++;
          final count = counts[id];
          if (count == null) return null;
          return {
            'episodes': {
              '0': [
                {'id': 1, 'episode_num': 99},
              ],
              '1': [
                for (var n = 1; n <= count; n++)
                  {'id': 100 + n, 'episode_num': n},
              ],
            },
          };
        }, keepGoing: () => true);
        await pumpEventQueue();
      }

      await watching.save(VodItem(series, ep(2)), _hour, _hour);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await watching.save(VodItem(recent, ep(1)), _hour ~/ 2, _hour);
      await MyList(library, catalog.vod, _old).toggle(saved);
      await check();
      // Rien de nouveau la première fois : on prend note.
      expect([series, saved, recent].where(news.has), isEmpty);
      expect(await watching.continuing(TitleKind.series).first, hasLength(1));
      counts
        ..[50] = 3
        ..[60] = 4;
      await check();
      expect(asked, 3, reason: 'pas deux fois en six heures');

      now = now.add(const Duration(hours: 7));
      await check();
      expect([series, saved, recent].where(news.has), [series, saved]);
      final started = news.first(
        await watching.continuing(TitleKind.series).first,
      );
      expect([for (final p in started) p.item.title.id], [50, 70]);
      expect(started.first.item.episode!.number, 3);

      // Une fiche écourtée puis rétablie n'annonce rien.
      for (final count in [1, 5]) {
        counts[70] = count;
        now = now.add(const Duration(hours: 7));
        await check();
      }
      expect(news.has(recent), isFalse);
      // Regardé, ici ou ailleurs.
      await library.customUpdate(
        'UPDATE progress_entries SET updated_at = ? WHERE title_id = 50',
        variables: [Variable.withInt(now.millisecondsSinceEpoch)],
        updates: {library.progressEntries},
      );
      await pumpEventQueue();
      expect([series, saved].where(news.has), [saved]);

      // Déjà commencé avant qu'on le remarque.
      counts[70] = 6;
      await watching.save(VodItem(recent, ep(6)), _hour ~/ 2, _hour);
      now = now.add(const Duration(hours: 7));
      await check();
      expect(news.has(recent), isFalse);
    });

    test('retiré de la liste, sans perdre sa place', () async {
      final item = VodItem(series, ep(1));
      await watching.save(item, const Duration(minutes: 10), _hour);
      await watching.remove(item);
      expect(await watching.continuing(TitleKind.series).first, isEmpty);
      expect((await watching.last(item))!.position.inMinutes, 10);
      await watching.save(item, const Duration(minutes: 11), _hour);
      expect((await watching.continuing(TitleKind.series).first).length, 1);
    });

    test('nouveau fournisseur : retrouvé par son nom', () async {
      final item = VodItem(_movie(1, 'FR - Dune'));
      await watching.save(item, const Duration(minutes: 10), _hour);
      await catalog.vod.replace(TitleKind.movie, _categories, [
        _movie(1, 'Autre chose'),
        _movie(77, '[FR] Dune HD'),
      ], DateTime.now());
      final elsewhere = Watching(library, catalog.vod, _new);
      final progress =
          (await elsewhere.continuing(TitleKind.movie).first).first;
      expect((await elsewhere.locate(progress))!.id, 77);
    });
  });

  test(
    'mise à niveau : favoris gardés, nouvelles tables utilisables',
    () async {
      final dir = Directory.systemTemp.createTempSync('iptv');
      addTearDown(() => dir.deleteSync(recursive: true));
      final (books, lists) = (File('${dir.path}/l'), File('${dir.path}/c'));

      // Des bases telles que la version 0.4.0 les a laissées.
      final library = LibraryDatabase(NativeDatabase(books));
      await library.customStatement(
        "INSERT INTO favorite_entries (rank, stream_id, name) "
        "VALUES (1, 42, 'TF1')",
      );
      await library.customStatement('DROP TABLE progress_entries');
      await library.customStatement('DROP TABLE home_categories');
      await library.customStatement('DROP TABLE saved_titles');
      await library.customStatement('DROP TABLE series_news');
      await library.customStatement('DROP TABLE sync_notes');
      await library.customStatement('DROP TABLE sync_states');
      await library.customStatement(
        'ALTER TABLE favorite_entries DROP COLUMN sync_id',
      );
      await library.customStatement('PRAGMA user_version = 1');
      await library.close();
      final catalog = CatalogDatabase(NativeDatabase(lists));
      for (final table in [
        'title_loads',
        'title_categories',
        'titles',
        'title_search',
        'series_sheets',
      ]) {
        await catalog.customStatement('DROP TABLE $table');
      }
      await catalog.customStatement('PRAGMA user_version = 1');
      await catalog.close();

      final after = LibraryDatabase(NativeDatabase(books));
      final afterCatalog = Catalog(CatalogDatabase(NativeDatabase(lists)));
      addTearDown(after.close);
      addTearDown(afterCatalog.close);
      final kept = await after
          .customSelect(
            'SELECT name FROM favorite_entries WHERE stream_id = ?',
            variables: [Variable.withInt(42)],
          )
          .getSingle();
      expect(kept.read<String>('name'), 'TF1');
      final watching = Watching(after, afterCatalog.vod, _old);
      await watching.save(VodItem(_movie(1, 'A')), _hour ~/ 2, _hour);
      expect((await watching.continuing(TitleKind.movie).first).length, 1);
      expect(await after.select(after.seriesNews).get(), isEmpty);
      final list = MyList(after, afterCatalog.vod, _old);
      expect(await list.toggle(_movie(1, 'A')), isTrue);
      expect((await list.of(TitleKind.movie).first).length, 1);
      await afterCatalog.vod.replace(TitleKind.movie, _categories, [
        _movie(1, 'A'),
      ], DateTime.now());
      expect((await afterCatalog.vod.search(TitleKind.movie, 'a')).length, 1);
    },
  );
}
