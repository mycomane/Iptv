import 'package:drift/drift.dart';

import '../catalog/channel_name.dart';
import '../favorites/library_database.dart';
import 'models.dart';
import 'vod_catalog.dart';

/// Un film, ou un épisode précis d'une série.
class VodItem {
  VodItem(this.title, [this.episode]);

  final VodTitle title;
  final Episode? episode;

  late final String groupKey = groupKeyOf(title);
  late final String key = switch (episode) {
    final e? => '$groupKey|s${e.season}e${e.number}',
    null => groupKey,
  };

  String get label => switch (episode) {
    final e? => '${title.name} · ${e.label}',
    null => title.name,
  };

  static String groupKeyOf(VodTitle title) {
    final base = ChannelName.parse(title.name).base;
    final year = title.year;
    // L'année distingue deux films du même nom.
    return title.kind == TitleKind.series || year == null || base.contains(year)
        ? '${title.kind.name}|$base'
        : '${title.kind.name}|$base $year';
  }
}

class Progress {
  const Progress({
    required this.item,
    required this.position,
    required this.duration,
    required this.finished,
    required this.source,
  });

  final VodItem item;
  final Duration position;
  final Duration duration;
  final bool finished;

  /// Serveur auquel appartiennent les numéros de [item].
  final String source;

  double get share => duration == Duration.zero
      ? 0
      : (position.inSeconds / duration.inSeconds).clamp(0, 1);

  /// Où reprendre : quelques secondes plus tôt, pour se remettre dedans.
  Duration get resumeAt => finished || position < _tooEarly
      ? Duration.zero
      : position - const Duration(seconds: 5);

  static const _tooEarly = Duration(seconds: 15);
}

/// Se souvient d'où l'usager est rendu dans ses films et ses séries.
class Watching {
  Watching(this._db, this._catalog, Uri server) : _server = '$server';

  static const _user = 1;
  static const _maxListed = 60;

  /// Au-delà, il ne reste que le générique.
  static const _finishedShare = 0.95;

  final LibraryDatabase _db;
  final VodCatalog _catalog;
  final String _server;

  /// À continuer, le plus récent d'abord. Après un épisode terminé, c'est le
  /// suivant qui est proposé.
  Stream<List<Progress>> continuing(TitleKind kind) => _db
      .latestProgress(_user, kind.name, _maxListed)
      .watch()
      .asyncMap(
        (rows) async => [
          for (final row in rows) ?await _toContinue(_progress(row)),
        ],
      );

  Future<Progress?> _toContinue(Progress last) async {
    final episode = last.item.episode;
    if (!last.finished) return last;
    if (episode == null) return null;
    final sheet = await _catalog.seriesSheet(last.item.title.id);
    final next = sheet?.after(episode.season, episode.number);
    return next == null
        ? null
        : Progress(
            item: VodItem(last.item.title, next),
            position: Duration.zero,
            duration: Duration.zero,
            finished: false,
            source: last.source,
          );
  }

  /// Va chercher les épisodes des séries dont le dernier regardé est terminé,
  /// quand cet appareil ne les a jamais ouvertes.
  Future<void> loadSheets(Future<Object?> Function(int id) fetch) async {
    var found = false;
    final kind = TitleKind.series.name;
    for (final row in await _db.latestProgress(_user, kind, 20).get()) {
      if (!row.finished || row.source != _server) continue;
      if (_missing.contains(row.titleId)) continue;
      if (await _catalog.seriesSheet(row.titleId) != null) continue;
      final sheet = await fetch(row.titleId);
      if (sheet == null) {
        _missing.add(row.titleId);
        continue;
      }
      await _catalog.saveSeriesSheet(row.titleId, sheet);
      found = true;
    }
    if (found) _db.markTablesUpdated([_db.progressEntries]);
  }

  /// Séries sans réponse : on ne redemande pas avant la prochaine ouverture.
  final _missing = <int>{};

  /// Progression par [VodItem.key], la plus récente d'abord.
  Stream<Map<String, Progress>> of(VodTitle title) => _db
      .progressOf(_user, VodItem.groupKeyOf(title))
      .watch()
      .map((rows) => {for (final row in rows) row.contentKey: _progress(row)});

  Future<Progress?> last(VodItem item) async => _progressOrNull(
    await (_db.select(_db.progressEntries)..where(
          (p) => p.userProfileId.equals(_user) & p.contentKey.equals(item.key),
        ))
        .getSingleOrNull(),
  );

  Future<void> save(VodItem item, Duration position, Duration duration) {
    final VodItem(:title, :episode) = item;
    return _db
        .into(_db.progressEntries)
        .insertOnConflictUpdate(
          ProgressEntriesCompanion.insert(
            userProfileId: const Value(_user),
            contentKey: item.key,
            groupKey: item.groupKey,
            kind: title.kind.name,
            position: position.inSeconds,
            duration: duration.inSeconds,
            finished:
                duration > Duration.zero &&
                position.inSeconds >= duration.inSeconds * _finishedShare,
            listed: const Value(true),
            updatedAt: DateTime.now().millisecondsSinceEpoch,
            source: _server,
            titleId: title.id,
            titleName: title.name,
            poster: Value(title.poster),
            year: Value(title.year),
            extension: Value(episode?.extension ?? title.extension),
            episodeId: Value(episode?.id),
            season: Value(episode?.season),
            episode: Value(episode?.number),
            episodeTitle: Value(episode?.title),
          ),
        );
  }

  /// Nom de la dernière catégorie ouverte, montrée à l'accueil.
  Future<String?> homeCategory(TitleKind kind) =>
      _db.homeCategory(_user, kind.name).getSingleOrNull();

  Future<void> setHomeCategory(TitleKind kind, String category) => _db
      .into(_db.homeCategories)
      .insertOnConflictUpdate(
        HomeCategoriesCompanion.insert(
          userProfileId: const Value(_user),
          kind: kind.name,
          category: category,
        ),
      );

  /// Retire de « Continuer à regarder », sans oublier la progression.
  Future<void> remove(VodItem item) => _db.unlist(_user, item.groupKey);

  /// Le même titre chez le fournisseur actuel, ou `null` s'il ne l'a pas.
  Future<VodTitle?> locate(Progress progress) async =>
      progress.source == _server
      ? progress.item.title
      : _catalog.find(progress.item.title.kind, progress.item.title.name);

  static Progress? _progressOrNull(ProgressRow? row) =>
      row == null ? null : _progress(row);

  static Progress _progress(ProgressRow r) {
    final kind = TitleKind.values.byName(r.kind);
    return Progress(
      item: VodItem(
        VodTitle(
          kind: kind,
          id: r.titleId,
          name: r.titleName,
          poster: r.poster,
          year: r.year,
          extension: kind == TitleKind.movie ? r.extension : null,
        ),
        r.episodeId == null
            ? null
            : Episode(
                id: r.episodeId!,
                season: r.season!,
                number: r.episode!,
                title: r.episodeTitle,
                extension: r.extension,
              ),
      ),
      position: Duration(seconds: r.position),
      duration: Duration(seconds: r.duration),
      finished: r.finished,
      source: r.source,
    );
  }
}
