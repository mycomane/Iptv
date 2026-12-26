import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../catalog/catalog.dart';
import '../catalog/channel_name.dart';
import '../xtream/models.dart';
import 'library_database.dart';

class Favorite {
  const Favorite._(this.id, this.channel, this.category, this.state);

  final int id;
  final LiveChannel channel;
  final String? category;
  final FavoriteState state;
}

enum FavoriteState {
  ready,

  /// Le fournisseur a changé : la nouvelle liste n'est pas encore arrivée.
  waiting,

  /// Introuvable dans la nouvelle liste : l'usager choisit la remplaçante.
  lost,
}

/// Les favoris de l'usager. Ils suivent la chaîne, pas son numéro : quand le
/// fournisseur change, [relink] les rattache à la nouvelle liste.
class Favorites extends ChangeNotifier {
  Favorites(this._db, this._catalog, Uri server) : _source = '$server' {
    _rows = _db.favoritesOf(_user).watch().listen((rows) {
      items = [for (final row in rows) _favorite(row)];
      ready = true;
      notifyListeners();
    });
  }

  /// Un seul usager pour l'instant.
  static const _user = 1;

  final LibraryDatabase _db;
  final Catalog _catalog;
  final String _source;
  late final StreamSubscription<List<FavoriteRow>> _rows;

  /// Faux tant que les favoris n'ont pas été lus.
  bool ready = false;
  List<Favorite> items = const [];

  bool contains(LiveChannel channel) => _find(channel) != null;

  Favorite? _find(LiveChannel channel) => items
      .where(
        (f) =>
            f.state == FavoriteState.ready &&
            f.channel.streamId == channel.streamId,
      )
      .firstOrNull;

  /// Ajoute la chaîne, ou la retire si elle y est. Rend vrai si elle y est.
  Future<bool> toggle(LiveChannel channel) async {
    if (_find(channel) case final favorite?) {
      await remove(favorite);
      return false;
    }
    final last = await _db.lastRank(_user).getSingle();
    await _db
        .into(_db.favoriteEntries)
        .insert(
          (await _describe(channel)).copyWith(rank: Value((last ?? 0) + 1)),
        );
    return true;
  }

  Future<void> remove(Favorite favorite) => (_db.delete(
    _db.favoriteEntries,
  )..where((f) => f.id.equals(favorite.id))).go();

  /// Déplace le favori à la position [index] de la liste.
  Future<void> move(Favorite favorite, int index) {
    final order = [for (final f in items) f.id]..remove(favorite.id);
    order.insert(index.clamp(0, order.length), favorite.id);
    return _db.batch((batch) {
      for (final (rank, id) in order.indexed) {
        batch.update(
          _db.favoriteEntries,
          FavoriteEntriesCompanion(rank: Value(rank)),
          where: (f) => f.id.equals(id),
        );
      }
    });
  }

  /// Rattache le favori à la chaîne choisie par l'usager.
  Future<void> replace(Favorite favorite, LiveChannel channel) async =>
      _update(favorite.id, await _describe(channel));

  /// À appeler quand la liste du fournisseur a changé.
  Future<void> relink() async {
    for (final row in await _db.favoritesOf(_user).get()) {
      final found = await _search(row);
      if (found != null) {
        await _update(row.id, await _describe(found.channel));
      } else if (row.source != null) {
        // On garde le nom : la chaîne reviendra peut-être.
        await _update(
          row.id,
          const FavoriteEntriesCompanion(source: Value(null)),
        );
      }
    }
  }

  /// Vrai si un favori vient d'un autre serveur que l'actuel.
  Future<bool> needsRelink() async => (await _db.favoritesOf(_user).get()).any(
    (row) => row.source != null && row.source != _source,
  );

  Future<FoundChannel?> _search(FavoriteRow row) async {
    final wanted = ChannelName.parse(row.name);
    bool sameName(FoundChannel f) {
      final name = ChannelName.parse(f.channel.name);
      return name.base == wanted.base && name.fitsCountry(wanted);
    }

    // Un numéro peut désigner une tout autre chaîne chez un autre fournisseur :
    // il ne suffit pas, le nom doit concorder aussi.
    final numbered = await _catalog.byStreamId(row.streamId);
    for (final f in numbered) {
      if (sameName(f)) return f;
    }
    final epg = row.epgChannelId;
    final sameGuide = epg == null
        ? const <FoundChannel>[]
        : await _catalog.byEpgChannelId(epg);
    final named = (await _catalog.byBaseName(wanted.base)).where(sameName);
    for (final candidates in [sameGuide, named]) {
      if (candidates.isNotEmpty) return _closest(row, wanted, candidates);
    }
    // Même fournisseur, chaîne renommée.
    return row.source == _source ? numbered.firstOrNull : null;
  }

  static FoundChannel _closest(
    FavoriteRow row,
    ChannelName wanted,
    Iterable<FoundChannel> candidates,
  ) {
    int score(FoundChannel f) {
      final name = ChannelName.parse(f.channel.name);
      return (name.base == wanted.base ? 1000 : 0) +
          (name.fitsCountry(wanted) ? 500 : 0) +
          (name.quality == wanted.quality ? 100 : 0) +
          (f.category == row.category ? 50 : 0) +
          name.quality;
    }

    return candidates.reduce((a, b) => score(b) > score(a) ? b : a);
  }

  Future<void> _update(int id, FavoriteEntriesCompanion values) => (_db.update(
    _db.favoriteEntries,
  )..where((f) => f.id.equals(id))).write(values);

  Future<FavoriteEntriesCompanion> _describe(LiveChannel channel) async =>
      FavoriteEntriesCompanion(
        source: Value(_source),
        streamId: Value(channel.streamId),
        name: Value(channel.name),
        epgChannelId: Value(channel.epgChannelId),
        category: Value(await _catalog.categoryName(channel.categoryId)),
        logo: Value(channel.logo),
      );

  Favorite _favorite(FavoriteRow row) => Favorite._(
    row.id,
    LiveChannel(
      streamId: row.streamId,
      name: row.name,
      logo: row.logo,
      epgChannelId: row.epgChannelId,
    ),
    row.category,
    row.source == null
        ? FavoriteState.lost
        : row.source == _source
        ? FavoriteState.ready
        : FavoriteState.waiting,
  );

  @override
  void dispose() {
    unawaited(_rows.cancel());
    super.dispose();
  }
}
