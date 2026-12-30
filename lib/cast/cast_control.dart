import 'package:flutter/foundation.dart';

import 'cast_target.dart';

/// Ce que l'écran d'envoi montre et commande, pour une chaîne ou un film.
abstract class CastControl extends ChangeNotifier {
  CastState get state;
  String? get error;
  String get message;
  String get diagnosis;
  bool get active;

  /// Zéro pour une chaîne : on ne s'y déplace pas.
  Duration get duration => Duration.zero;
  Duration get position => Duration.zero;

  void togglePause();
  void seekTo(Duration to) {}
  Future<void> stop();
}
