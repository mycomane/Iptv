import 'dart:collection';

enum QualityMove { stay, down, up }

/// Décide quand changer de version d'une chaîne (4K, FHD, HD).
///
/// Un direct arrive au mieux à la vitesse où il est diffusé : comparer les
/// débits ne dit rien. C'est la réserve qui fond qui trahit une connexion trop
/// lente pour la version en cours.
class QualityPolicy {
  QualityPolicy({this.firstRetry = 300, this.comfortable = 30});

  static const _window = 20;
  static const _minSamples = 10;

  /// Fonte sur la fenêtre, en secondes : il manque alors plus du quart du débit.
  static const _melt = 6;

  /// Au-dessus, on laisse passer : la réserve absorbe les coupures courtes.
  static const _low = 20;

  static const _maxRetry = 3600;

  /// Une rechute avant ce délai veut dire qu'on est remonté trop tôt.
  static const _relapse = 600;

  /// Réserve à garder pour penser à remonter, en secondes.
  final int comfortable;

  /// Secondes de calme avant le premier essai de remontée.
  final int firstRetry;

  late int _retryAfter = firstRetry;
  final _reserves = Queue<double>();
  int _calm = 0;
  int? _sinceUp;

  /// À appeler chaque seconde.
  QualityMove tick({required double reserve, required bool froze}) {
    if (_sinceUp case final seconds?) _sinceUp = seconds + 1;
    _reserves.add(reserve);
    if (_reserves.length > _window) _reserves.removeFirst();
    final melting =
        _reserves.length >= _minSamples && _reserves.first - reserve >= _melt;
    if (froze || (melting && reserve < _low)) return QualityMove.down;
    _calm = reserve >= comfortable && !melting ? _calm + 1 : 0;
    return _calm >= _retryAfter ? QualityMove.up : QualityMove.stay;
  }

  /// La version vient de changer.
  void moved(QualityMove move) {
    _reserves.clear();
    _calm = 0;
    if (move == QualityMove.up) {
      _sinceUp = 0;
    } else {
      final sinceUp = _sinceUp;
      _sinceUp = null;
      if (sinceUp != null && sinceUp < _relapse) upFailed();
    }
  }

  /// Remonter n'a pas marché : on attend deux fois plus longtemps.
  void upFailed() {
    _calm = 0;
    _retryAfter = (_retryAfter * 2).clamp(firstRetry, _maxRetry);
  }
}
