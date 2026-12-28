import '../lang.dart';

import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../favorites/library_database.dart';
import 'sync_code.dart';
import 'sync_book.dart';
import 'sync_server.dart';

/// Le code de synchro, avec les autres secrets de l'appareil.
class SyncKey {
  const SyncKey([this._storage = const FlutterSecureStorage()]);

  static const _name = 'sync_code';

  final FlutterSecureStorage _storage;

  Future<String?> load() => _storage.read(key: _name);

  Future<void> save(String? code) => code == null
      ? _storage.delete(key: _name)
      : _storage.write(key: _name, value: code);
}

/// Garde « Ma liste » et les reprises pareilles sur les appareils reliés. Sans
/// réseau ou sans service, l'appli marche comme avant.
class Sync extends ChangeNotifier {
  Sync(
    this._db,
    this._profileServer, {
    SyncServer? server,
    this._store = const SyncKey(),
  }) : _server = server ?? SyncServer();

  final LibraryDatabase _db;
  final Uri _profileServer;
  final SyncServer _server;
  final SyncKey _store;

  /// Rattache les chaînes venues d'un autre fournisseur. Voir `Favorites`.
  Future<void> Function() relink = () async {};

  SyncCode? _code;
  StreamSubscription<Object?>? _changes;
  Timer? _due;
  Future<void> _turn = Future.value();
  bool _queued = false;
  bool _disposed = false;

  /// Vrai pendant une lecture : on espace les envois.
  bool Function() busy = () => false;

  /// Faux si l'appli n'a pas de service de synchro.
  bool get available => _server.configured;

  /// À recopier sur l'autre appareil. `null` : pas relié.
  String? get code => _code?.text;

  DateTime? syncedAt;
  String? error;

  Future<void> start() async {
    if (!available) return;
    try {
      _code = SyncCode.parse(await _store.load() ?? '');
    } on Exception {
      // Stockage sécurisé illisible : comme si l'appareil n'était pas relié.
    }
    if (_disposed || _code == null) return;
    _listen();
    _notify();
    await run();
  }

  /// Ouvre un carnet neuf avec ce que contient cet appareil. Rend l'erreur.
  Future<String?> create() => _connect(SyncCode.create(), create: true);

  /// Relie cet appareil à un autre. Rend l'erreur.
  Future<String?> join(String text) async {
    final code = SyncCode.parse(text);
    if (code == null) {
      return tr(
        'Le code a 20 lettres et chiffres. Vérifie-le.',
        'The code has 20 letters and digits. Check it.',
      );
    }
    return _connect(code, create: false);
  }

  /// Suit le code du compte Trivue; le carnet est créé au besoin.
  Future<String?> adopt(String text) async {
    final code = SyncCode.parse(text);
    if (code == null || code.text == _code?.text) return null;
    return _connect(code, create: true);
  }

  Future<String?> _connect(SyncCode code, {required bool create}) => _alone(
    () async {
      try {
        final answer = await _server.sync(code.token, since: 0, create: create);
        if (answer == null) {
          return tr(
            'Ce code n’existe pas. Vérifie-le sur l’autre appareil.',
            'This code doesn’t exist. Check it on the other device.',
          );
        }
        await _notes(code).reset();
        await _store.save(code.text);
      } on SyncException catch (e) {
        return e.message;
      } on Exception {
        return tr(
          'Impossible d’enregistrer le code sur cet appareil.',
          'The code couldn’t be saved on this device.',
        );
      }
      _code = code;
      _listen();
      _notify();
      await _exchange();
      return null;
    },
  );

  /// Délie cet appareil. Il garde ses listes. Avec [everywhere], efface aussi
  /// le carnet du serveur. Rend l'erreur.
  Future<String?> leave({bool everywhere = false}) => _alone(() async {
    final code = _code;
    if (code == null) return null;
    try {
      if (everywhere) await _server.erase(code.token);
      await _forget(code);
    } on SyncException catch (e) {
      return e.message;
    } on Exception {
      return tr(
        'Impossible de modifier les réglages de cet appareil.',
        'This device’s settings couldn’t be changed.',
      );
    }
    return null;
  });

  Future<void> _forget(SyncCode code) async {
    await _store.save(null);
    _code = null;
    syncedAt = error = null;
    _due?.cancel();
    _due = null;
    await _changes?.cancel();
    await _notes(code).reset();
    _notify();
  }

  /// Échange maintenant. Un seul échange à la fois, et un seul en attente.
  Future<void> run() async {
    if (_code == null || _queued || _disposed) return;
    _queued = true;
    await _alone(() {
      _queued = false;
      return _exchange();
    });
  }

  Future<T> _alone<T>(Future<T> Function() work) {
    final done = _turn.then((_) => work());
    _turn = done.then((_) {}, onError: (_) {});
    return done;
  }

  void _listen() {
    unawaited(_changes?.cancel());
    _changes = _db
        .tableUpdates(
          TableUpdateQuery.onAllTables([
            _db.favoriteEntries,
            _db.savedTitles,
            _db.progressEntries,
          ]),
        )
        .listen((_) {
          _due ??= Timer(Duration(seconds: busy() ? 60 : 2), run);
        });
  }

  Future<void> _exchange() async {
    final code = _code;
    if (code == null || _disposed) return;
    _due?.cancel();
    _due = null;
    final notes = _notes(code);
    try {
      var seen = await _db.syncSeen().getSingleOrNull();
      // Un appareil qui se joint prend d'abord ce que les autres ont.
      var joining = seen == null;
      if (!joining) await notes.record();
      while (true) {
        final dirty = seen == null
            ? const <SyncNoteRow>[]
            : await _db.dirtyNotes(SyncServer.batch).get();
        final answer = await _server.sync(
          code.token,
          since: seen ?? 0,
          notes: [for (final note in dirty) await _seal(code, note)],
        );
        if (_disposed) return;
        if (answer == null) {
          await _forget(code);
          error = tr(
            'La synchro a été effacée à partir d’un autre appareil.',
            'Sync was erased from another device.',
          );
          return _notify();
        }
        final received = [
          for (final sealed in answer.notes) ?await _open(code, sealed),
        ];
        // Ce qui a changé ici pendant l'échange ne doit pas être écrasé.
        if (!joining) await notes.record();
        await _db.transaction(() async {
          for (final note in dirty) {
            await _db.clean(note.noteKey, note.at);
          }
          await notes.apply(received);
          await _see(answer.seen);
        });
        seen = answer.seen;
        if (answer.more) continue;
        if (joining) {
          joining = false;
          await notes.joinFavorites();
          await notes.record();
        }
        if ((await _db.dirtyNotes(1).get()).isEmpty) break;
      }
      await notes.relink(relink);
      syncedAt = DateTime.now();
      error = null;
    } on SyncException catch (e) {
      error = e.message;
    } on Exception {
      error = tr(
        'La synchro a échoué. Je réessaierai.',
        'Sync failed. It will be tried again.',
      );
    }
    _notify();
  }

  SyncBook _notes(SyncCode code) => SyncBook(_db, _profileServer, code);

  Future<void> _see(int seen) => _db
      .into(_db.syncStates)
      .insertOnConflictUpdate(
        SyncStatesCompanion.insert(id: const Value(1), seen: seen),
      );

  static Future<SealedNote> _seal(SyncCode code, SyncNoteRow note) async {
    final name = code.nameOf(note.noteKey);
    final text = jsonEncode({'key': note.noteKey, 'body': note.body});
    return (name: name, body: await code.seal(name, text), at: note.at);
  }

  static Future<SyncNote?> _open(SyncCode code, SealedNote sealed) async {
    final text = await code.open(sealed.name, sealed.body);
    if (text == null) return null;
    if (jsonDecode(text) case {
      'key': final String key,
      'body': final String? body,
    }) {
      return (key: key, body: body, at: sealed.at);
    }
    return null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _due?.cancel();
    unawaited(_changes?.cancel());
    _server.close();
    super.dispose();
  }
}
