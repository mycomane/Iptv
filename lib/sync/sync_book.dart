import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';

import '../favorites/library_database.dart';
import 'sync_code.dart';

/// Une note reçue, déchiffrée. [body] est `null` si la chose a été retirée.
typedef SyncNote = ({String key, String? body, int at});

/// Traduit « Ma liste » et les reprises en notes, et l'inverse. Une note par
/// chaîne, par titre et par épisode. L'adresse du fournisseur n'y est jamais :
/// seulement une empreinte, pour savoir si les numéros valent aussi ici.
class SyncBook {
  SyncBook(this._db, this._server, this._code);

  static const _user = 1;

  final LibraryDatabase _db;
  final Uri _server;
  final SyncCode _code;

  late final String _source = '$_server';

  /// Note tout ce qui a changé ici depuis la dernière fois.
  Future<void> record() => _db.transaction(() async {
    final known = await _known();
    final local = await _local(known);
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final MapEntry(:key, value: note) in local.entries) {
      final last = known[key];
      if (last != null && last.body == note.body) continue;
      final before = last?.at ?? 0;
      await _write(
        key,
        note.body,
        note.at > before ? note.at : max(now, before + 1),
        dirty: true,
      );
    }
    for (final MapEntry(:key, value: last) in known.entries) {
      if (last.body == null || local.containsKey(key)) continue;
      await _write(key, null, max(now, last.at + 1), dirty: true);
    }
  });

  /// Applique ce qui vient d'un autre appareil. Un changement fait ici et pas
  /// encore envoyé reste : le serveur tranchera.
  Future<void> apply(List<SyncNote> notes) => _db.transaction(() async {
    final known = await _known();
    final applied = <String>[];
    for (final note in notes) {
      final last = known[note.key];
      if (last != null && last.dirty) {
        if (last.at <= note.at) {
          await _write(note.key, last.body, note.at + 1, dirty: true);
        }
        continue;
      }
      final json = note.body == null ? null : jsonDecode(note.body!);
      final done = switch (note.key.split('|').first) {
        'f' => await _applyFavorite(note.key.substring(2), json, known),
        's' => await _applySaved(note.key.substring(2), json),
        'p' => await _applyProgress(note.key.substring(2), json, last == null),
        // D'une version plus récente de l'appli.
        _ => null,
      };
      if (done == null) continue;
      await _write(note.key, note.body, note.at, dirty: false);
      if (done) applied.add(note.key);
    }
    await _settle(applied);
  });

  /// Retient ces notes telles qu'écrites ici : la traduction d'un numéro ou
  /// d'une adresse n'est pas un changement à renvoyer.
  Future<void> _settle(Iterable<String> keys) async {
    final local = await _local(await _known());
    for (final key in keys) {
      if (local[key] case final note?) {
        await (_db.update(_db.syncNotes)..where((n) => n.noteKey.equals(key)))
            .write(SyncNotesCompanion(body: Value(note.body)));
      }
    }
  }

  /// Rattache les chaînes reçues d'un appareil relié à un autre fournisseur.
  Future<void> relink(Future<void> Function() relink) async {
    final foreign = [
      for (final f in await _db.favoritesOf(_user).get())
        if (f.source == '') 'f|${f.syncId}',
    ];
    if (foreign.isEmpty) return;
    await relink();
    await _db.transaction(() => _settle(foreign));
  }

  /// Un appareil qui se joint : ses propres chaînes vont après celles reçues.
  Future<void> joinFavorites() => _db.transaction(() async {
    final known = await _known();
    final rows = await _db.favoritesOf(_user).get();
    bool received(FavoriteRow f) => known.containsKey('f|${f.syncId}');
    final last = rows.where(received).fold(0, (m, f) => max(m, f.rank));
    for (final (i, row) in rows.where((f) => !received(f)).indexed) {
      await _favorite(
        row.id,
        FavoriteEntriesCompanion(rank: Value(last + 1 + i)),
      );
    }
  });

  /// Oublie ce que les autres appareils savent.
  Future<void> reset() => _db.transaction(() async {
    await _db.delete(_db.syncNotes).go();
    await _db.delete(_db.syncStates).go();
  });

  Future<Map<String, SyncNoteRow>> _known() async => {
    for (final row in await _db.select(_db.syncNotes).get()) row.noteKey: row,
  };

  Future<void> _write(
    String key,
    String? body,
    int at, {
    required bool dirty,
  }) => _db
      .into(_db.syncNotes)
      .insertOnConflictUpdate(
        SyncNotesCompanion.insert(
          noteKey: key,
          body: Value(body),
          at: at,
          dirty: dirty,
        ),
      );

  /// Tout ce que l'usager a ici, en notes. `at` vaut 0 si la date du dernier
  /// changement n'est pas connue.
  Future<Map<String, ({String body, int at})>> _local(
    Map<String, SyncNoteRow> known,
  ) async {
    final notes = <String, ({String body, int at})>{};
    final random = Random.secure();
    for (final row in await _db.favoritesOf(_user).get()) {
      var id = row.syncId;
      if (id == null) {
        id = [for (var i = 0; i < 16; i++) random.nextInt(16).toRadixString(16)]
            .join();
        await _favorite(row.id, FavoriteEntriesCompanion(syncId: Value(id)));
      }
      final key = 'f|$id';
      final before = known[key]?.body;
      notes[key] = (
        body: jsonEncode({
          // Introuvable chez ce fournisseur : ailleurs, elle marche peut-être.
          if ((row.source == null || row.source == '') && before != null)
            ...jsonDecode(before) as Map<String, dynamic>
          else ...{
            'server': _print(row.source),
            'id': row.streamId,
            'name': row.name,
            'epg': row.epgChannelId,
            'category': row.category,
            'logo': _share(row.logo),
          },
          'rank': row.rank,
        }),
        at: 0,
      );
    }
    for (final row in await (_db.select(
      _db.savedTitles,
    )..where((t) => t.userProfileId.equals(_user))).get()) {
      final key = 's|${row.groupKey}';
      notes[key] = (
        body: jsonEncode({
          'server': _print(row.source, known[key]),
          'kind': row.kind,
          'added': row.addedAt,
          'id': row.titleId,
          'name': row.titleName,
          'poster': _share(row.poster),
          'year': row.year,
          'extension': row.extension,
        }),
        at: 0,
      );
    }
    for (final row in await (_db.select(
      _db.progressEntries,
    )..where((p) => p.userProfileId.equals(_user))).get()) {
      final key = 'p|${row.contentKey}';
      notes[key] = (
        body: jsonEncode({
          'server': _print(row.source, known[key]),
          'group': row.groupKey,
          'kind': row.kind,
          'position': row.position,
          'duration': row.duration,
          'finished': row.finished,
          'listed': row.listed,
          'updated': row.updatedAt,
          'id': row.titleId,
          'name': row.titleName,
          'poster': _share(row.poster),
          'year': row.year,
          'extension': row.extension,
          'episodeId': row.episodeId,
          'season': row.season,
          'episode': row.episode,
          'episodeTitle': row.episodeTitle,
        }),
        at: row.updatedAt,
      );
    }
    return notes;
  }

  Future<bool?> _applyFavorite(
    String id,
    Object? json,
    Map<String, SyncNoteRow> known,
  ) async {
    final rows = await _db.favoritesOf(_user).get();
    final mine = rows.where((f) => f.syncId == id).firstOrNull;
    if (json == null) {
      if (mine != null) await _removeFavorite(mine.id);
      return false;
    }
    if (json case {
      'server': final String? server,
      'id': final int streamId,
      'name': final String name,
      'epg': final String? epg,
      'category': final String? category,
      'logo': final String? logo,
      'rank': final int rank,
    }) {
      final here = server == _print(_source);
      // La même chaîne, ajoutée séparément sur les deux appareils.
      final twin = mine != null
          ? null
          : rows
                .where(
                  (f) => here && f.source == _source
                      ? f.streamId == streamId
                      : f.name == name,
                )
                .firstOrNull;
      // Déjà partagée sous un autre nom : le plus petit reste, partout.
      if (twin?.syncId case final other?
          when known['f|$other']?.body != null && other.compareTo(id) < 0) {
        return false;
      }
      final values = FavoriteEntriesCompanion(
        syncId: Value(id),
        rank: Value(rank),
        source: Value(here ? _source : ''),
        streamId: Value(streamId),
        name: Value(name),
        epgChannelId: Value(epg),
        category: Value(category),
        logo: Value(_unshare(logo)),
      );
      if ((mine ?? twin)?.id case final row?) {
        await _favorite(row, values);
      } else {
        await _db.into(_db.favoriteEntries).insert(values);
      }
      return true;
    }
    return null;
  }

  Future<bool?> _applySaved(String groupKey, Object? json) async {
    if (json == null) {
      await (_db.delete(_db.savedTitles)..where(
            (t) => t.userProfileId.equals(_user) & t.groupKey.equals(groupKey),
          ))
          .go();
      return false;
    }
    if (json case {
      'server': final String? server,
      'kind': final String kind,
      'added': final int added,
      'id': final int id,
      'name': final String name,
      'poster': final String? poster,
      'year': final String? year,
      'extension': final String? extension,
    }) {
      await _db
          .into(_db.savedTitles)
          .insertOnConflictUpdate(
            SavedTitlesCompanion.insert(
              userProfileId: const Value(_user),
              groupKey: groupKey,
              kind: kind,
              addedAt: added,
              source: server == _print(_source) ? _source : '',
              titleId: id,
              titleName: name,
              poster: Value(_unshare(poster)),
              year: Value(year),
              extension: Value(extension),
            ),
          );
      return true;
    }
    return null;
  }

  Future<bool?> _applyProgress(String key, Object? json, bool first) async {
    if (json == null) return false;
    if (json case {
      'server': final String? server,
      'group': final String group,
      'kind': final String kind,
      'position': final int position,
      'duration': final int duration,
      'finished': final bool finished,
      'listed': final bool listed,
      'updated': final int updated,
      'id': final int id,
      'name': final String name,
      'poster': final String? poster,
      'year': final String? year,
      'extension': final String? extension,
      'episodeId': final int? episodeId,
      'season': final int? season,
      'episode': final int? episode,
      'episodeTitle': final String? episodeTitle,
    }) {
      if (first) {
        final mine =
            await (_db.select(_db.progressEntries)..where(
                  (p) =>
                      p.userProfileId.equals(_user) & p.contentKey.equals(key),
                ))
                .getSingleOrNull();
        // Regardé ici plus récemment, avant de relier les appareils.
        if (mine != null && mine.updatedAt > updated) return false;
      }
      await _db
          .into(_db.progressEntries)
          .insertOnConflictUpdate(
            ProgressEntriesCompanion.insert(
              userProfileId: const Value(_user),
              contentKey: key,
              groupKey: group,
              kind: kind,
              position: position,
              duration: duration,
              finished: finished,
              listed: Value(listed),
              updatedAt: updated,
              source: server == _print(_source) ? _source : '',
              titleId: id,
              titleName: name,
              poster: Value(_unshare(poster)),
              year: Value(year),
              extension: Value(extension),
              episodeId: Value(episodeId),
              season: Value(season),
              episode: Value(episode),
              episodeTitle: Value(episodeTitle),
            ),
          );
      return true;
    }
    return null;
  }

  Future<void> _favorite(int id, FavoriteEntriesCompanion values) =>
      (_db.update(
        _db.favoriteEntries,
      )..where((f) => f.id.equals(id))).write(values);

  Future<void> _removeFavorite(int id) =>
      (_db.delete(_db.favoriteEntries)..where((f) => f.id.equals(id))).go();

  /// Empreinte d'un serveur. Une source vide vient d'un autre appareil : on
  /// garde l'empreinte reçue.
  String? _print(String? source, [SyncNoteRow? known]) => switch (source) {
    null => null,
    '' => switch (known?.body) {
      final body? =>
        (jsonDecode(body) as Map<String, dynamic>)['server'] as String?,
      null => null,
    },
    _ => _code.nameOf('serveur|$source').substring(0, 16),
  };

  /// Une image hébergée par le fournisseur en révélerait l'adresse.
  String? _share(String? image) {
    final uri = image == null ? null : Uri.tryParse(image);
    if (uri == null || image!.length > 1000) return null;
    if (uri.host != _server.host) return image;
    if (uri.port != _server.port) return null;
    return '$_here${uri.path}${uri.hasQuery ? '?${uri.query}' : ''}';
  }

  /// L'inverse de [_share].
  String? _unshare(String? image) => image == null || !image.startsWith(_here)
      ? image
      : '${_server.resolve('/')}${image.substring(_here.length + 1)}';

  static const _here = 'serveur:';
}
