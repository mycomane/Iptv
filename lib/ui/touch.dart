import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Appareil sans manette ni bouton « Retour » : l'iPhone.
bool get touchOnly => defaultTargetPlatform == TargetPlatform.iOS;

/// Sens permis sur l'iPhone.
enum ScreenTurn {
  /// Les menus.
  upright([DeviceOrientation.portraitUp]),

  /// L'image couchée, même si la rotation est verrouillée.
  wide([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]),

  /// L'image suit le téléphone.
  free([
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  const ScreenTurn(this.allowed);

  final List<DeviceOrientation> allowed;
}

void turnScreen(ScreenTurn turn) {
  if (touchOnly) {
    unawaited(SystemChrome.setPreferredOrientations(turn.allowed));
  }
}

extension Highlighted on Set<WidgetState> {
  /// L'élément où se trouve la manette. Au doigt, il n'y a rien à montrer.
  bool get highlighted => contains(WidgetState.focused) && !touchOnly;
}

/// Flèche pour quitter l'écran; rien sur la télé, qui a son bouton « Retour ».
class ScreenBack extends StatelessWidget {
  const ScreenBack({super.key});

  @override
  Widget build(BuildContext context) => touchOnly
      ? BackButton(onPressed: () => Navigator.of(context).pop())
      : const SizedBox.shrink();
}
