import '../lang.dart';

import 'package:flutter/foundation.dart';

import '../favorites/favorites.dart';
import '../xtream/client.dart';
import 'catalog.dart';

/// Tient la copie locale à jour, sans jamais faire attendre l'écran.
class CatalogSync extends ChangeNotifier {
  CatalogSync(this._catalog, this._client, this._favorites);

  static const _maxAge = Duration(hours: 12);

  final Catalog _catalog;
  final XtreamClient _client;
  final Favorites _favorites;
  bool _disposed = false;

  /// Faux tant qu'on n'a pas regardé ce que contient la copie.
  bool ready = false;
  bool refreshing = false;
  String? error;
  DateTime? refreshedAt;
  int channelCount = 0;

  /// La copie contient au moins une liste reçue au complet.
  bool get hasCatalog => refreshedAt != null;

  /// Met la copie à jour seulement si elle est vide ou trop vieille.
  Future<void> refreshIfOld() async {
    if (!ready) {
      try {
        await _readState();
        // L'appli a pu être fermée entre la mise à jour et le rattachement.
        if (hasCatalog && await _favorites.needsRelink()) {
          await _favorites.relink();
        }
      } on Exception {
        // Copie illisible : on fait comme si elle était vide.
      }
      ready = true;
      _notify();
    }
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
      final categories = await _client.liveCategories();
      final channels = await _client.liveChannels();
      if (_disposed) return;
      if (channels.isEmpty) {
        // Un serveur en panne répond parfois une liste vide : on garde la copie.
        throw XtreamException(
          tr(
            'Le serveur n’a envoyé aucune chaîne.',
            'The server sent no channels.',
          ),
        );
      }
      await _catalog.replace(categories, channels, DateTime.now());
      await _favorites.relink();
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
    refreshedAt = await _catalog.refreshedAt();
    channelCount = await _catalog.channelCount();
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
