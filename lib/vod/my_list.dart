import 'dart:math';

import 'package:drift/drift.dart';

import '../favorites/library_database.dart';
import 'models.dart';
import 'vod_catalog.dart';
import 'watching.dart';

/// Un titre gardé, et le serveur auquel appartient son numéro.
typedef SavedTitle = ({VodTitle title, String source});

/// « Ma liste » : les films et les séries gardés pour plus tard. Toutes les
/// versions d'une même œuvre comptent pour une.
class MyList {
  MyList(this._db, this._catalog, Uri server) : _server = '$server';

  static const _user = 1;

  final LibraryDatabase _db;
  final VodCatalog _catalog;
  final String _server;

  /// Le dernier ajouté d'abord, sauf ceux que l'usager a déplacés.
  Stream<List<SavedTitle>> of(TitleKind kind) => _db
      .savedOf(_user, kind.name)
      .watch()
      .map((rows) => [for (final row in rows) _saved(kind, row)]);

  Stream<bool> contains(VodTitle title) =>
      _db.isSaved(_user, VodItem.groupKeyOf(title)).watchSingle();

  /// Ajoute le titre, ou le retire s'il y est. Rend vrai s'il y est.
  Future<bool> toggle(VodTitle title) => _db.transaction(() async {
    final key = VodItem.groupKeyOf(title);
    final removed =
        await (_db.delete(_db.savedTitles)..where(
              (t) => t.userProfileId.equals(_user) & t.groupKey.equals(key),
            ))
            .go();
    if (removed > 0) return false;
    await _db
        .into(_db.savedTitles)
        .insert(
          SavedTitlesCompanion.insert(
            userProfileId: const Value(_user),
            groupKey: key,
            kind: title.kind.name,
            addedAt: DateTime.now().millisecondsSinceEpoch,
            source: _server,
            titleId: title.id,
            titleName: title.name,
            poster: Value(title.poster),
            year: Value(title.year),
            extension: Value(title.extension),
          ),
        );
    return true;
  });

  /// Déplace un titre dans la liste de son genre. L'ordre tient dans les dates
  /// d'ajout : on les redistribue, et un nouvel ajout passe encore devant.
  Future<void> move(TitleKind kind, int from, int to) =>
      _db.transaction(() async {
        final rows = await _db.savedOf(_user, kind.name).get();
        final order = [for (final row in rows) row.groupKey];
        order.insert(to, order.removeAt(from));
        var last = rows.first.addedAt + 1;
        for (final (i, key) in order.indexed) {
          last = min(rows[i].addedAt, last - 1);
          await (_db.update(_db.savedTitles)..where(
                (t) => t.userProfileId.equals(_user) & t.groupKey.equals(key),
              ))
              .write(SavedTitlesCompanion(addedAt: Value(last)));
        }
      });

  /// Le même titre chez le fournisseur actuel, ou `null` s'il ne l'a pas.
  Future<VodTitle?> locate(SavedTitle saved) async => saved.source == _server
      ? saved.title
      : _catalog.find(saved.title.kind, saved.title.name);

  static SavedTitle _saved(TitleKind kind, SavedRow row) => (
    title: VodTitle(
      kind: kind,
      id: row.titleId,
      name: row.titleName,
      poster: row.poster,
      year: row.year,
      extension: row.extension,
    ),
    source: row.source,
  );
}
