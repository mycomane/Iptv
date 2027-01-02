import 'dart:async';

import 'package:flutter/foundation.dart';

import '../vod/models.dart';
import '../vod/vod_catalog.dart';
import 'trend_window.dart';
import 'trends.dart';

/// Les tendances, moins ce que le fournisseur n'offre pas. L'accueil et les
/// sections montrent les mêmes.
class Trending extends ChangeNotifier {
  Trending(this.trends, this._catalog) {
    trends.addListener(_onTrends);
  }

  static const _limit = 20;

  final Trends trends;
  final VodCatalog _catalog;
  final _offered =
      <TitleKind, ({TrendWindow window, List<AvailableTrend> titles})>{};
  final _listed = <TitleKind>{};
  bool _disposed = false;

  List<AvailableTrend> of(TitleKind kind) => _offered[kind]?.titles ?? const [];

  /// La période des titres montrés : celle d'avant, tant que la nouvelle est en
  /// route.
  TrendWindow? windowOf(TitleKind kind) => _offered[kind]?.window;

  /// Le classement se compare à une liste : sans elle, rien à en dire encore.
  bool shows(TitleKind kind) => trends.enabled && _listed.contains(kind);

  void _onTrends() {
    notifyListeners();
    for (final kind in TitleKind.values) {
      unawaited(reload(kind));
    }
  }

  /// À appeler aussi quand la liste du fournisseur change.
  Future<void> reload(TitleKind kind) async {
    final window = trends.window;
    final wanted = trends.of(kind);
    if (await _catalog.refreshedAt(kind) != null) _listed.add(kind);
    if (_disposed) return;
    if (wanted.isEmpty && trends.loading) return notifyListeners();
    final titles = await _catalog.available(kind, wanted, limit: _limit);
    // Un classement plus récent est arrivé entre-temps.
    if (_disposed ||
        window != trends.window ||
        !identical(wanted, trends.of(kind))) {
      return;
    }
    _offered[kind] = (window: window, titles: titles);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    trends.removeListener(_onTrends);
    super.dispose();
  }
}
