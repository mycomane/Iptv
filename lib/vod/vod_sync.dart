import '../lang.dart';

import 'package:flutter/foundation.dart';

import '../xtream/client.dart';
import 'models.dart';
import 'vod_catalog.dart';

/// Tient à jour la liste des films, ou celle des séries. Demandée seulement
/// quand on ouvre la section : elle pèse trop pour la charger d'office.
class VodSync extends ChangeNotifier {
  VodSync(this.kind, this._catalog, this._client);

  static const _maxAge = Duration(hours: 24);

  final TitleKind kind;
  final VodCatalog _catalog;
  final XtreamClient _client;
  bool _disposed = false;

  bool ready = false;
  bool refreshing = false;
  String? error;
  DateTime? refreshedAt;
  int count = 0;

  /// Lit l'état de la copie locale, sans rien demander au serveur.
  Future<void> read() async {
    if (ready) return;
    await _readState();
    ready = true;
    _notify();
  }

  Future<void> refreshIfOld() async {
    await read();
    final last = refreshedAt;
    if (last == null || DateTime.now().difference(last) > _maxAge) {
      await refresh();
    }
  }

  Future<void> refresh() async {
    if (refreshing || _disposed) return;
    refreshing = true;
    error = null;
    _notify();
    try {
      final categories = await _client.titleCategories(kind);
      final titles = await _client.titles(kind);
      if (_disposed) return;
      if (titles.isEmpty) {
        throw XtreamException(
          tr(
            'Le serveur n’a envoyé aucun titre.',
            'The server sent no titles.',
          ),
        );
      }
      await _catalog.replace(
        kind,
        categories,
        titles,
        DateTime.now(),
        cancelled: () => _disposed,
      );
      await _readState();
    } on XtreamException catch (e) {
      error = e.message;
    } on Exception {
      error = tr(
        'La liste n’a pas pu être enregistrée sur cet appareil.',
        'The list couldn’t be saved on this device.',
      );
    } finally {
      refreshing = false;
      _notify();
    }
  }

  Future<void> _readState() async {
    refreshedAt = await _catalog.refreshedAt(kind);
    count = await _catalog.count(kind);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
