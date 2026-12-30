import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

typedef ScreenMode = ({int id, double rate});

/// Accorde l'écran de la télé au film. À 60 Hz, une image sur deux d'un film à
/// 24 images par seconde reste plus longtemps que l'autre : le mouvement
/// saccade, sans qu'aucune image soit perdue.
class ScreenRate {
  ScreenRate({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('iptv/device');

  final MethodChannel _channel;

  /// 24 et 23,976 images par seconde vont sur le même écran.
  static const _tolerance = 0.002;

  double _matched = 0;
  bool _changed = false;

  /// Pour les détails : « 24 Hz (offre 24, 50, 60) ». Vide sans choix possible.
  String summary = '';

  /// Le mode qui montre chaque image aussi longtemps que les autres. Nul s'il
  /// n'y en a pas, ou si [current] convient déjà.
  @visibleForTesting
  static ScreenMode? best(double fps, int current, List<ScreenMode> modes) {
    if (fps < 10) return null;
    // Au dix-millième près, le reste n'est que de l'arrondi.
    int gap(ScreenMode mode) {
      final times = (mode.rate / fps).round();
      if (times == 0) return 10000;
      return ((mode.rate / times - fps).abs() / fps * 10000).round();
    }

    bool fits(ScreenMode mode) => gap(mode) <= _tolerance * 10000;
    if (modes.any((m) => m.id == current && fits(m))) return null;
    final fitting = modes.where(fits).toList()
      ..sort((a, b) {
        final nearest = gap(a).compareTo(gap(b));
        // Plus rapide, l'écran pardonne mieux une image un peu en retard.
        return nearest != 0 ? nearest : b.rate.compareTo(a.rate);
      });
    return fitting.firstOrNull;
  }

  Future<void> match(double fps) async {
    if (fps <= 0 || (fps - _matched).abs() < 0.01) return;
    if (defaultTargetPlatform != TargetPlatform.android) return;
    _matched = fps;
    try {
      final screen = await _channel.invokeMapMethod<String, Object?>('screen');
      if (screen == null || _matched != fps) return;
      final current = screen['current']! as int;
      final modes = [
        for (final mode in screen['modes']! as List)
          (id: (mode as Map)['id'] as int, rate: mode['rate'] as double),
      ];
      final chosen = best(fps, current, modes);
      if (chosen != null) {
        _changed = true;
        await _channel.invokeMethod<void>('screenMode', chosen.id);
      }
      final now = chosen ?? modes.where((m) => m.id == current).firstOrNull;
      final rates = {for (final mode in modes) mode.rate.round()}.toList()
        ..sort();
      summary = '${now?.rate.round() ?? '?'} Hz (${rates.join(', ')})';
    } on PlatformException {
      // L'écran reste comme il est.
    } on MissingPluginException {
      // Dans les tests.
    }
  }

  /// Rend à la télé son rythme habituel.
  Future<void> release() async {
    _matched = 0;
    if (!_changed) return;
    _changed = false;
    try {
      await _channel.invokeMethod<void>('screenMode', 0);
    } on PlatformException {
      // La télé le reprendra en quittant l'appli.
    }
  }
}
