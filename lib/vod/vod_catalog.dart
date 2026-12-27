import 'dart:convert';

import 'package:drift/drift.dart';

import '../catalog/channel_name.dart';
import '../catalog/database.dart';
import '../trends/trend.dart';
import '../xtream/models.dart';
import 'models.dart';

typedef AvailableTrend = ({int id, String name, List<VodTitle> versions});

/// Copie locale des films et des séries.
class VodCatalog {
  VodCatalog(this._db);

  static const _maxResults = 200;
  static const _batch = 1000;

  final CatalogDatabase _db;

  Future<int?> _load(TitleKind kind) async =>
      (await _db.currentLoad(kind.name).getSingleOrNull())?.id;

  Future<DateTime?> refreshedAt(TitleKind kind) async {
    final at = (await _db.currentLoad(kind.name).getSingleOrNull())?.finishedAt;
    return at == null ? null : DateTime.fromMillisecondsSinceEpoch(at);
  }

  Future<int> count(TitleKind kind) async => switch (await _load(kind)) {
    final load? => _db.titleCount(load).getSingle(),
    null => 0,
  };

  Future<List<LiveCategory>> categories(TitleKind kind) async => [
    if (await _load(kind) case final load?)
      for (final r in await _db.usedTitleCategories(load).get())
        LiveCategory(id: r.id, name: r.name),
  ];

  /// Du plus récemment ajouté au plus ancien.
  Future<List<VodTitle>> titles(
    TitleKind kind,
    LiveCategory category, {
    int? limit,
  }) async => [
    if (await _load(kind) case final load?)
      for (final r in await _db.titlesIn(load, category.id, limit ?? -1).get())
        _title(kind, r),
  ];

  Future<List<VodTitle>> search(TitleKind kind, String text) async {
    final name = ChannelName.parse(text);
    final load = await _load(kind);
    if (name.words.isEmpty || load == null) return const [];
    final all = name.words.map((w) => '"$w"*').join(' AND ');
    final rows = await _db
        .searchTitles(all, load, name.base, _maxResults)
        .get();
    return [for (final r in rows) _title(kind, r)];
  }

  /// Le même titre dans la liste actuelle, par exemple après un changement de
  /// fournisseur.
  Future<VodTitle?> find(TitleKind kind, String name) async {
    final wanted = ChannelName.parse(name);
    final load = await _load(kind);
    if (load == null) return null;
    final rows = [
      for (final r in await _db.titlesNamed(load, wanted.base).get())
        if (ChannelName.parse(r.name).fitsCountry(wanted)) r,
    ];
    return rows.isEmpty ? null : _title(kind, rows.first);
  }

  /// Les [trends] que la liste contient, dans leur ordre, avec leurs
  /// versions en français et en anglais.
  Future<List<AvailableTrend>> available(
    TitleKind kind,
    List<Trend> trends, {
    required int limit,
  }) async {
    final load = await _load(kind);
    final found = <AvailableTrend>[];
    if (load == null) return found;
    final used = <int>{};
    final categories = {
      for (final c in await _db.usedTitleCategories(load).get()) c.id: c.name,
    };
    for (final trend in trends) {
      if (found.length == limit) break;
      // Un même titre peut être rangé dans plusieurs catégories.
      final versions = <String, VodTitle>{};
      for (final base in trend.bases) {
        for (final row in await _db.titlesStarting(load, base).get()) {
          final title = _title(kind, row);
          if (trend.matches(title, base) && used.add(title.id)) {
            versions.putIfAbsent(title.name, () => title);
          }
        }
      }
      final kept = trend.versionsFrom(versions.values, categories);
      if (kept.isNotEmpty) {
        found.add((id: trend.id, name: trend.name, versions: kept));
      }
    }
    return found;
  }

  Future<SeriesDetails?> seriesSheet(int id) async {
    final row = await (_db.select(
      _db.seriesSheets,
    )..where((s) => s.id.equals(id))).getSingleOrNull();
    return row == null ? null : SeriesDetails.fromJson(jsonDecode(row.body));
  }

  Future<void> saveSeriesSheet(int id, Object? json) => _db
      .into(_db.seriesSheets)
      .insertOnConflictUpdate(
        SeriesSheetsCompanion.insert(id: Value(id), body: jsonEncode(json)),
      );

  /// Écrit la nouvelle liste, puis efface l'ancienne. [cancelled] arrête tout
  /// sans toucher à la liste en place.
  Future<void> replace(
    TitleKind kind,
    List<LiveCategory> categories,
    List<VodTitle> titles,
    DateTime at, {
    bool Function()? cancelled,
  }) async {
    await _clean(kind, keep: await _load(kind) ?? -1);
    final load = await _db
        .into(_db.titleLoads)
        .insert(TitleLoadsCompanion.insert(kind: kind.name));
    await _db.batch(
      (batch) => batch.insertAll(_db.titleCategories, [
        for (final (i, c) in categories.indexed)
          TitleCategoriesCompanion.insert(
            load: load,
            position: i,
            id: c.id,
            name: c.name,
          ),
      ]),
    );
    for (var i = 0; i < titles.length; i += _batch) {
      if (cancelled?.call() ?? false) return;
      final end = i + _batch < titles.length ? i + _batch : titles.length;
      await _db.batch((batch) {
        for (final t in titles.getRange(i, end)) {
          final name = ChannelName.parse(t.name);
          batch
            ..insert(
              _db.titles,
              TitlesCompanion.insert(
                load: load,
                id: t.id,
                name: t.name,
                baseName: name.base,
                categoryId: Value(t.categoryId),
                poster: Value(t.poster),
                year: Value(t.year),
                extension: Value(t.extension),
                added: t.added,
              ),
            )
            ..customStatement(
              'INSERT INTO title_search (rowid, words) '
              'VALUES (last_insert_rowid(), ?)',
              [name.words.join(' ')],
            );
        }
      });
      // Laisse l'interface dessiner entre deux lots.
      await Future<void>.delayed(Duration.zero);
    }
    if (cancelled?.call() ?? false) return;
    await (_db.update(_db.titleLoads)..where((l) => l.id.equals(load))).write(
      TitleLoadsCompanion(finishedAt: Value(at.millisecondsSinceEpoch)),
    );
    await _clean(kind, keep: load);
  }

  Future<void> _clean(TitleKind kind, {required int keep}) async {
    while (true) {
      final stale = await _db.staleTitles(kind.name, keep, _batch).get();
      if (stale.isEmpty) break;
      await _db.batch((batch) {
        batch.deleteWhere(_db.titles, (t) => t.number.isIn(stale));
        batch.customStatement(
          'DELETE FROM title_search WHERE rowid IN (${stale.join(',')})',
        );
      });
    }
    final old = await (_db.select(
      _db.titleLoads,
    )..where((l) => l.kind.equals(kind.name) & l.id.isNotValue(keep))).get();
    for (final load in old) {
      await (_db.delete(
        _db.titleCategories,
      )..where((c) => c.load.equals(load.id))).go();
      await (_db.delete(
        _db.titleLoads,
      )..where((l) => l.id.equals(load.id))).go();
    }
  }

  static VodTitle _title(TitleKind kind, TitleRow r) => VodTitle(
    kind: kind,
    id: r.id,
    name: r.name,
    categoryId: r.categoryId,
    poster: r.poster,
    year: r.year,
    extension: r.extension,
    added: r.added,
  );
}
