import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../favorites/library_database.dart';
import 'models.dart';
import 'vod_catalog.dart';
import 'watching.dart';

/// Remarque les épisodes qui s'ajoutent aux séries suivies : celles de Ma liste
/// et de « Continuer à regarder ». Demande la fiche de chacune plutôt que la
/// liste complète du fournisseur, énorme, et dont les dates changent aussi pour
/// une simple affiche.
class NewEpisodes extends ChangeNotifier {
  NewEpisodes(this._db, this._catalog, Uri server, {DateTime Function()? clock})
    : _server = '$server',
      _clock = clock ?? DateTime.now {
    final since = _clock().subtract(_freshFor).millisecondsSinceEpoch;
    _watch = _db.freshSeries(_user, since).watch().listen((keys) {
      _fresh = keys.toSet();
      notifyListeners();
    });
  }

  static const _user = 1;
  static const _every = Duration(hours: 6);

  /// Après, ce n'est plus une nouvelle.
  static const _freshFor = Duration(days: 14);
  static const _maxStarted = 20;
  static const _maxSaved = 40;

  final LibraryDatabase _db;
  final VodCatalog _catalog;
  final String _server;
  final DateTime Function() _clock;
  late final StreamSubscription<List<String>> _watch;
  Set<String> _fresh = const {};
  bool _checking = false;

  /// Fiches qui ne sont pas venues : on ne les redemande pas chaque minute.
  final _failed = <String, DateTime>{};

  bool has(VodTitle title) => _fresh.contains(VodItem.groupKeyOf(title));

  /// Les séries avec un nouvel épisode devant, sans changer l'ordre du reste.
  List<Progress> first(List<Progress> started) => [
    ...started.where((p) => has(p.item.title)),
    ...started.where((p) => !has(p.item.title)),
  ];

  /// Revoit une à une les séries qui ne l'ont pas été depuis six heures.
  /// [fetch] rend `null` si la fiche ne vient pas; [keepGoing] arrête tout,
  /// par exemple quand une lecture commence.
  Future<void> check(
    Future<Object?> Function(int id) fetch, {
    required bool Function() keepGoing,
  }) async {
    if (_checking) return;
    _checking = true;
    try {
      final known = {
        for (final row in await _db.select(_db.seriesNews).get())
          row.groupKey: row,
      };
      for (final (:key, :id, :name, :source) in await _followed()) {
        if (!keepGoing()) return;
        final now = _clock();
        final row = known[key];
        final last = row == null
            ? _failed[key]
            : DateTime.fromMillisecondsSinceEpoch(row.checkedAt);
        if (last != null && now.difference(last) < _every) continue;
        if (_failed[key] case final at? when now.difference(at) < _every) {
          continue;
        }
        final here = source == _server
            ? id
            : (await _catalog.find(TitleKind.series, name))?.id;
        final sheet = here == null ? null : await fetch(here);
        final latest = sheet == null
            ? null
            : _latest(SeriesDetails.fromJson(sheet));
        if (here == null || latest == null) {
          _failed[key] = now;
          continue;
        }
        _failed.remove(key);
        await _note(key, row, await _before(row, here), latest, now);
        await _catalog.saveSeriesSheet(here, sheet);
        // L'épisode suivant proposé vient de la fiche.
        _db.markTablesUpdated([_db.progressEntries]);
      }
    } finally {
      _checking = false;
    }
  }

  /// Ce qu'on connaissait jusqu'ici : à la première fois, la fiche déjà gardée.
  Future<Episode?> _before(SeriesNewsRow? row, int id) async {
    if (row != null) {
      return Episode(id: 0, season: row.season, number: row.episode);
    }
    final sheet = await _catalog.seriesSheet(id);
    return sheet == null ? null : _latest(sheet);
  }

  Future<void> _note(
    String key,
    SeriesNewsRow? row,
    Episode? before,
    Episode latest,
    DateTime now,
  ) async {
    final newer = before != null && _after(latest, before);
    final news =
        newer &&
        !await _db
            .reachedEpisode(_user, key, latest.season, latest.number)
            .getSingle();
    // Une fiche écourtée un moment ne doit pas faire de fausse nouvelle après.
    final top = before == null || newer ? latest : before;
    await _db
        .into(_db.seriesNews)
        .insertOnConflictUpdate(
          SeriesNewsCompanion.insert(
            userProfileId: const Value(_user),
            groupKey: key,
            season: top.season,
            episode: top.number,
            foundAt: Value(news ? now.millisecondsSinceEpoch : row?.foundAt),
            checkedAt: now.millisecondsSinceEpoch,
          ),
        );
  }

  /// Les épisodes spéciaux (saison 0) ne comptent pas.
  static Episode? _latest(SeriesDetails details) =>
      details.episodes.where((e) => e.season > 0).lastOrNull;

  static bool _after(Episode a, Episode b) =>
      a.season > b.season || a.season == b.season && a.number > b.number;

  /// Chaque série une seule fois, dans la version qu'on regarde.
  Future<List<({String key, int id, String name, String source})>>
  _followed() async {
    final kind = TitleKind.series.name;
    final started = await _db.latestProgress(_user, kind, _maxStarted).get();
    final saved = await _db.savedOf(_user, kind).get();
    final seen = <String>{};
    return [
      for (final r in started)
        if (seen.add(r.groupKey))
          (key: r.groupKey, id: r.titleId, name: r.titleName, source: r.source),
      for (final r in saved.take(_maxSaved))
        if (seen.add(r.groupKey))
          (key: r.groupKey, id: r.titleId, name: r.titleName, source: r.source),
    ];
  }

  @override
  void dispose() {
    unawaited(_watch.cancel());
    super.dispose();
  }
}
